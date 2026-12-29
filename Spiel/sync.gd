extends Node
## Online-Duell: Abgleich zwischen den beiden Spielerinnen (liegt immer als "Sync" unter Main, aktiv nur im Duell).
## Jede ist fuer ihre eigene Figur zustaendig und schickt ihren Zustand 60 mal pro Sekunde (unzuverlaessig; der
## Zeitstempel dient als Laufnummer, alte und doppelte Pakete werden verworfen, vertauschte einsortiert).
## Die Figur der anderen (Netz-Gegnerin, spielerin.gd mit netz = true) wird mit kleinem Puffer weich interpoliert.
## Aktionen (Hieb, E, Q, X, Treffer, Tod ...) kommen zusaetzlich als zuverlaessige Ereignisse mit Zeitstempel und
## werden zum passenden Zeitpunkt der Interpolation nachgespielt.
## Treffer: Die Angreiferin prueft gegen die Gegnerkopie und schickt den Treffer an das Opfer. Dessen echte Figur
## entscheidet (Block, Schutz) und antwortet, damit die X-Ladung stimmt.
## Der Host (Peer 1) entscheidet Gemeinsames: Orbs, Adler, Runden (Best of 5: wer zuerst 3 gewinnt).
## Finisher (finisher.gd): Das Opfer meldet "tod" mit finisher = true, beide Seiten spielen die Szene; der Host
## zeigt Rundenmeldung und naechste Runde erst FINISHER_DAUER spaeter.

const SIEGE := 3 # so viele Runden muss man gewinnen
const PAUSE := 3.5 # Sekunden zwischen Rundenende und naechster Runde
const FINISHER_DAUER: float = preload("res://finisher.gd").DAUER # so viel spaeter nach einem Finisher
const SENDE_TAKT := 2 # bei 120 Physik-Takten pro Sekunde: jeder zweite = 60 Pakete pro Sekunde
# Zwei feste Startpunkte je Karte (karten.gd), weit auseinander, sie schauen sich an (Hoehe per Strahl)
const KARTEN := preload("res://karten.gd") # Startpunkte je Karte: KARTEN.k().startpunkte
# Zustand als PackedFloat32Array (120 Byte): Stellen im Paket. Bogen: Spannung und Zielpunkt (Arme der Kopie)
enum {Z_T, Z_X, Z_Y, Z_Z, Z_VX, Z_VY, Z_VZ, Z_DREH, Z_NEIG, Z_HUB, Z_FLAGS, Z_LAGE, Z_BLOCK, Z_LEBEN,
	Z_FLUG_RUHE, Z_FLUG_REST, Z_E, Z_Q, Z_HIEB, Z_HIEB_NR, Z_HSTURZ, Z_POWER, Z_TARN, Z_FUESSE, Z_ULT_LADUNG, Z_X_LADUNG,
	Z_SPANN, Z_ZIEL_X, Z_ZIEL_Y, Z_ZIEL_Z, Z_ANZAHL}
enum {F_BODEN = 1, F_FLIEGT = 2, F_BLOCKT = 4, F_STURZ = 8, F_HAND = 16, F_AB = 32, F_SPANNT = 64, F_ZIELT = 128}

var aktiv := false
var main: Node3D
var gegnerin: CharacterBody3D = null # Netz-Gegnerin (Kopie der anderen)
var gegner_id := 0
var host := false
var runde := 0
var punkte := [0, 0] # [Host, Gast]
var runde_laeuft := false
var gast_bereit := false
var vorbei := false # Duell entschieden
var _lauf := 0 # zaehlt die Duelle: alte Wartezeiten (Rundenpause) gelten nach einem neuen Start nicht mehr

var _start_us := 0
var _takt := 0
var _puffer: Array = [] # empfangene Zustaende, nach Zeit geordnet
var _ereignisse: Array = [] # [zeit, name, werte] der anderen, warten auf ihren Zeitpunkt
var _versatz := 0.0 # eigene Uhr minus Uhr der anderen (ms), aus der kuerzesten Laufzeit geschaetzt
var _versatz_da := false
var _zittern := 4.0 # wie sehr die Laufzeit schwankt (ms, geglaettet)
var verzoegerung := 70.0 # Interpolationspuffer (ms), passt sich dem Zittern an
var _rt := 0.0 # Darstellungszeitpunkt (Uhr der anderen, ms): laeuft je Physik-Takt gleichmaessig weiter
var _rt_da := false
var _treffer_nr := 0
var ping := -1 # selbst gemessen (falls es keinen Netz-Autoload gibt)
var _ping_ab := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_disconnected.connect(_peer_weg)
	multiplayer.server_disconnected.connect(func(): _peer_weg(1))

## Netz-Autoload, nur wenn dort gerade eine Sitzung laeuft (bei Tests mit eigener ENet-Verbindung nicht)
func _netz() -> Node:
	var n := get_node_or_null("/root/Netz")
	return n if n and n.get("aktiv") else null

func _uhr() -> float:
	return (Time.get_ticks_usec() - _start_us) / 1000.0

func _spielerin() -> Node:
	return main.get_node_or_null("Spielerin")

# ---------------------------------------------------------------- Beginn und Ende
func beginnen(g: CharacterBody3D) -> void:
	gegnerin = g
	aktiv = true
	vorbei = false
	_lauf += 1
	_start_us = Time.get_ticks_usec()
	_puffer.clear()
	_ereignisse.clear()
	_versatz_da = false
	_rt_da = false
	verzoegerung = 70.0
	runde = 0
	punkte = [0, 0]
	runde_laeuft = false
	host = multiplayer.is_server()
	var n := _netz()
	var peers := multiplayer.get_peers()
	gegner_id = n.gegner_id if n and n.gegner_id != 0 else (peers[0] if not peers.is_empty() else 0)
	if host:
		if gast_bereit:
			_runde_starten(1)
	elif _verbunden():
		_bereit.rpc_id(1)

func beenden() -> void:
	aktiv = false
	runde_laeuft = false
	gast_bereit = false
	gegnerin = null
	_puffer.clear()
	_ereignisse.clear()

func _peer_weg(id: int) -> void:
	if not aktiv or (id != gegner_id and gegner_id != 0):
		return
	# Gibt es den Netz-Autoload, meldet der die Trennung selbst an Main
	if _netz() == null:
		main.duell_abbrechen("Die Verbindung zur Gegnerin ist abgebrochen.")

## Nur senden, solange die Gegnerin wirklich verbunden ist (nach einer Trennung nie an eine alte Peer-ID)
func _verbunden() -> bool:
	if not aktiv or not multiplayer.has_multiplayer_peer():
		return false
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	var n := _netz()
	if n:
		gegner_id = n.gegner_id
	return gegner_id != 0 and multiplayer.get_peers().has(gegner_id)

# ---------------------------------------------------------------- Laufend
func _physics_process(_delta: float) -> void:
	if not _verbunden():
		return
	_takt += 1
	if _takt % SENDE_TAKT == 0:
		var s := _spielerin()
		if s:
			_zustand.rpc_id(gegner_id, _packen(s))

func _process(delta: float) -> void:
	if not aktiv:
		return
	# Im Online-Duell bleibt die Welt nie stehen: das Menue liegt hoechstens darueber
	if get_tree().paused:
		get_tree().paused = false
	var s := _spielerin()
	if s and runde_laeuft:
		s.steuerbar = main.menue.zustand == main.menue.SPIEL
	_ping_ab -= delta
	if _ping_ab <= 0.0 and _verbunden():
		_ping_ab = 1.0
		_ping.rpc_id(gegner_id, _uhr())
	var n := _netz()
	main.hud.ping = n.ping_ms if n and n.ping_ms > 0 else ping

@rpc("any_peer", "call_remote", "unreliable")
func _ping(t: float) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), t)

@rpc("any_peer", "call_remote", "unreliable")
func _pong(t: float) -> void:
	var rtt := _uhr() - t
	ping = int(rtt) if ping < 0 else int(lerpf(ping, rtt, 0.3))

# ---------------------------------------------------------------- Zustand der eigenen Figur
func _packen(s: Node) -> PackedFloat32Array:
	var z := PackedFloat32Array()
	z.resize(Z_ANZAHL)
	z[Z_T] = _uhr()
	var p: Vector3 = s.global_position
	z[Z_X] = p.x
	z[Z_Y] = p.y
	z[Z_Z] = p.z
	var v: Vector3 = s.velocity
	z[Z_VX] = v.x
	z[Z_VY] = v.y
	z[Z_VZ] = v.z
	z[Z_DREH] = wrapf(s.modell.rotation.y, -PI, PI)
	z[Z_NEIG] = s.modell.rotation.x
	z[Z_HUB] = s.modell.position.y
	var f := 0
	if s.boden: f |= F_BODEN
	if s.fliegt: f |= F_FLIEGT
	if s.blockt: f |= F_BLOCKT
	if s.sturz: f |= F_STURZ
	if s.hand_neu and s.hand_neu.visible: f |= F_HAND
	if s.abgestuerzt: f |= F_AB
	var bg: Node = s.bogen
	if bg:
		if bg.spannt(): f |= F_SPANNT
		if bg.zielt: f |= F_ZIELT
		z[Z_SPANN] = bg.spann
		z[Z_ZIEL_X] = bg.ziel.x
		z[Z_ZIEL_Y] = bg.ziel.y
		z[Z_ZIEL_Z] = bg.ziel.z
	z[Z_FLAGS] = f
	z[Z_LAGE] = maxi(0, s.LAGEN.find(s.zustand))
	z[Z_BLOCK] = s.block_kraft
	z[Z_LEBEN] = s.leben
	z[Z_FLUG_RUHE] = s.flug_ruhe
	z[Z_FLUG_REST] = s.flug_rest
	z[Z_E] = s.spezial_zeit
	z[Z_Q] = s.ult_zeit
	z[Z_HIEB] = s.angriff_zeit
	z[Z_HIEB_NR] = s.hieb_nr
	z[Z_HSTURZ] = s.hieb_sturz
	z[Z_POWER] = s.power_zeit
	z[Z_TARN] = s.unsichtbar_zeit
	z[Z_FUESSE] = s.fuesse.soll
	z[Z_ULT_LADUNG] = s.ult_ladung
	z[Z_X_LADUNG] = s.x_ladung
	return z

@rpc("any_peer", "call_remote", "unreliable")
func _zustand(z: PackedFloat32Array) -> void:
	if not aktiv or z.size() != Z_ANZAHL or multiplayer.get_remote_sender_id() != gegner_id:
		return
	var probe: float = _uhr() - z[Z_T]
	# Kuerzeste Laufzeit sofort uebernehmen, laengere nur ganz langsam (Uhren driften, Wege aendern sich)
	if not _versatz_da:
		_versatz = probe
		_versatz_da = true
	elif probe < _versatz:
		_versatz = probe
	else:
		_versatz += (probe - _versatz) * 0.002
	_zittern = lerpf(_zittern, probe - _versatz, 0.05)
	verzoegerung = lerpf(verzoegerung, clampf(28.0 + _zittern * 2.5, 55.0, 160.0), 0.02)
	# Nach Zeit einsortieren: vertauschte Pakete an ihren Platz, zu alte und doppelte weg
	var i := _puffer.size()
	while i > 0 and _puffer[i - 1][Z_T] > z[Z_T]:
		i -= 1
	if i == 0 and not _puffer.is_empty():
		return
	if i > 0 and _puffer[i - 1][Z_T] == z[Z_T]:
		return
	_puffer.insert(i, z)
	if _puffer.size() > 90:
		_puffer = _puffer.slice(_puffer.size() - 60)

## Zustand der Gegnerin zum aktuellen Darstellungszeitpunkt (jetzt minus Puffer), weich interpoliert.
## Faellige Ereignisse werden vorher an der Kopie ausgeloest. Leer, solange noch nichts angekommen ist.
func abtasten() -> Dictionary:
	if not aktiv or _puffer.is_empty():
		return {}
	# Je Physik-Takt genau einen Takt weiter und nur sanft zur Echtzeit hingezogen: bei niedriger Bildrate
	# laufen mehrere Takte in einem Bild, sie sollen trotzdem gleichmaessig weiterkommen
	var soll := _uhr() - _versatz - verzoegerung
	var schritt := 1000.0 / Engine.physics_ticks_per_second
	if not _rt_da or absf(_rt + schritt - soll) > 150.0:
		_rt = soll
		_rt_da = true
	else:
		_rt = lerpf(_rt + schritt, soll, 0.06)
	var rt := _rt
	while not _ereignisse.is_empty() and _ereignisse[0][0] <= rt:
		var e: Array = _ereignisse.pop_front()
		if is_instance_valid(gegnerin):
			gegnerin.netz_ereignis(e[1], e[2])
	var i := _puffer.size() - 1
	while i > 0 and _puffer[i][Z_T] > rt:
		i -= 1
	var a: PackedFloat32Array = _puffer[i]
	var b: PackedFloat32Array = _puffer[i + 1] if i + 1 < _puffer.size() else a
	var k := 0.0
	var extra := 0.0 # Sekunden ueber den letzten Zustand hinaus (Luecke: kurz weiterrechnen)
	if a != b:
		k = clampf((rt - a[Z_T]) / maxf(b[Z_T] - a[Z_T], 0.001), 0.0, 1.0)
	elif rt > a[Z_T]:
		extra = minf(rt - a[Z_T], 150.0) / 1000.0
	if i > 3:
		_puffer = _puffer.slice(i - 2)
	var pa := Vector3(a[Z_X], a[Z_Y], a[Z_Z])
	var pb := Vector3(b[Z_X], b[Z_Y], b[Z_Z])
	var va := Vector3(a[Z_VX], a[Z_VY], a[Z_VZ])
	var vb := Vector3(b[Z_VX], b[Z_VY], b[Z_VZ])
	var n: PackedFloat32Array = b if k >= 0.5 else a # fuer alles, was sich nicht mischen laesst
	var s := {}
	# Neue Runde, Startpunkt: nicht durch die Karte gleiten
	if pa.distance_to(pb) > 3.0:
		s.pos = pb if k >= 0.5 else pa
	else:
		s.pos = pa.lerp(pb, k) + va * extra
	s.v = va.lerp(vb, k)
	s.dreh = lerp_angle(a[Z_DREH], b[Z_DREH], k)
	s.neig = lerpf(a[Z_NEIG], b[Z_NEIG], k)
	s.hub = lerpf(a[Z_HUB], b[Z_HUB], k)
	var f := int(n[Z_FLAGS])
	s.boden = f & F_BODEN != 0
	s.fliegt = f & F_FLIEGT != 0
	s.blockt = f & F_BLOCKT != 0
	s.sturz = f & F_STURZ != 0
	s.hand = f & F_HAND != 0
	s.ab = f & F_AB != 0
	s.lage = int(n[Z_LAGE])
	s.block = lerpf(a[Z_BLOCK], b[Z_BLOCK], k)
	s.leben = int(n[Z_LEBEN])
	s.flug_ruhe = lerpf(a[Z_FLUG_RUHE], b[Z_FLUG_RUHE], k)
	s.flug_rest = lerpf(a[Z_FLUG_REST], b[Z_FLUG_REST], k)
	s.e = _zeit(a, b, Z_E, rt, extra)
	s.q = _zeit(a, b, Z_Q, rt, extra)
	s.hieb = _zeit(a, b, Z_HIEB, rt, extra)
	s.hieb_nr = int(n[Z_HIEB_NR])
	s.hsturz = _zeit(a, b, Z_HSTURZ, rt, extra)
	s.power = _rest(a, b, Z_POWER, k)
	s.tarn = _rest(a, b, Z_TARN, k)
	s.fuesse = lerpf(a[Z_FUESSE], b[Z_FUESSE], k)
	s.ult_ladung = int(n[Z_ULT_LADUNG])
	s.x_ladung = int(n[Z_X_LADUNG])
	s.spannt = f & F_SPANNT != 0
	s.zielt = f & F_ZIELT != 0
	s.spann = lerpf(a[Z_SPANN], b[Z_SPANN], k)
	s.ziel = Vector3(a[Z_ZIEL_X], a[Z_ZIEL_Y], a[Z_ZIEL_Z]).lerp(Vector3(b[Z_ZIEL_X], b[Z_ZIEL_Y], b[Z_ZIEL_Z]), k)
	return s

## Ablaufzeit, die hochzaehlt (E, Q, Hieb, Sturzhieb): mischen, solange sie gleichmaessig weiterlaeuft.
## Beginnt sie zwischen zwei Zustaenden neu, ist der Startzeitpunkt bekannt (b.t minus Wert in b).
func _zeit(a: PackedFloat32Array, b: PackedFloat32Array, i: int, rt: float, extra: float) -> float:
	var x := a[i]
	var y := b[i]
	if a == b:
		return x + extra if x > 0.0 else x
	var bis_b := (b[Z_T] - rt) / 1000.0
	var seit_a := (rt - a[Z_T]) / 1000.0
	if x > 0.0 and y >= x:
		return lerpf(x, y, seit_a / maxf(seit_a + bis_b, 0.0001))
	if y > 0.0 and y - bis_b > 0.0:
		return y - bis_b
	if x > 0.0 and (y > 0.0 or bis_b > seit_a):
		return x + seit_a
	return 0.0

## Restzeit, die herunterzaehlt (Power-up, Unsichtbarkeit): mischen, sonst den naeheren Wert
func _rest(a: PackedFloat32Array, b: PackedFloat32Array, i: int, k: float) -> float:
	var x := a[i]
	var y := b[i]
	if x > 0.0 and y > 0.0:
		return lerpf(x, y, k)
	return y if k >= 0.5 else x

# ---------------------------------------------------------------- Ereignisse
## Eigene Figur meldet eine Aktion (spielerin.gd _melde)
func melden(n: String, werte: Array) -> void:
	if _verbunden():
		_ereignis.rpc_id(gegner_id, _uhr(), n, werte)

@rpc("any_peer", "call_remote", "reliable")
func _ereignis(t: float, n: String, werte: Array) -> void:
	if not aktiv:
		return
	# Vor dem ersten Zustand gibt es noch keine Uhr: sofort ausloesen
	if not _versatz_da:
		if is_instance_valid(gegnerin):
			gegnerin.netz_ereignis(n, werte)
		return
	_ereignisse.append([t, n, werte])

# ---------------------------------------------------------------- Treffer
## Die eigene Figur hat die Gegnerkopie getroffen: an die andere Seite schicken.
## art/punkt: Pfeile der Bogenschuetzinnen (spielerin.gd treffer), sonst leer
func treffer_senden(aus: Vector3, schaden: int, schutzzeit: float, hieb: bool, art := "", punkt := Vector3.INF) -> void:
	if not _verbunden() or not runde_laeuft:
		return
	_treffer_nr += 1
	_treffer_an.rpc_id(gegner_id, _treffer_nr, aus, schaden, schutzzeit, hieb, art, punkt)

@rpc("any_peer", "call_remote", "reliable")
func _treffer_an(nr: int, aus: Vector3, schaden: int, schutzzeit: float, hieb: bool, art: String, punkt: Vector3) -> void:
	var s := _spielerin()
	var r := "nichts"
	if aktiv and runde_laeuft and s:
		r = s.treffer(aus, schaden, schutzzeit, hieb, art, punkt)
	# Pfeile laden X mit ihrem Schaden (Schwerthiebe mit HIEB_SCHADEN), erst mit dieser Antwort
	_treffer_antwort.rpc_id(multiplayer.get_remote_sender_id(), nr, r, hieb, schaden if art != "" else 0)

@rpc("any_peer", "call_remote", "reliable")
func _treffer_antwort(_nr: int, r: String, hieb: bool, pfeil_schaden: int) -> void:
	var s := _spielerin()
	if not aktiv or r != "getroffen":
		return
	if is_instance_valid(gegnerin):
		gegnerin.treffer_bestaetigt()
	if s and hieb:
		s._x_laden(s.HIEB_SCHADEN)
	elif s and pfeil_schaden > 0 and s.get("bogen") != null:
		s._x_laden(pfeil_schaden)

# ---------------------------------------------------------------- Orbs (Host entscheidet)
func orb_neu(id: int, farbe: String, p: Vector3) -> void:
	if _verbunden():
		_orb_neu.rpc_id(gegner_id, id, farbe, p)

func orb_weg(id: int) -> void:
	if _verbunden():
		_orb_weg.rpc_id(gegner_id, id)

func orbs_leeren() -> void:
	if _verbunden():
		_orbs_leeren.rpc_id(gegner_id)

func orb_anfragen(id: int) -> void:
	if _verbunden():
		_orb_will.rpc_id(1, id)

@rpc("authority", "call_remote", "reliable")
func _orb_neu(id: int, farbe: String, p: Vector3) -> void:
	if aktiv:
		main.orbs.netz_neu(id, farbe, p)

@rpc("authority", "call_remote", "reliable")
func _orb_weg(id: int) -> void:
	if aktiv:
		main.orbs.netz_weg(id)

@rpc("authority", "call_remote", "reliable")
func _orbs_leeren() -> void:
	if aktiv:
		main.orbs.netz_leeren()

@rpc("any_peer", "call_remote", "reliable")
func _orb_will(id: int) -> void:
	if aktiv and host and runde_laeuft and main.orbs.netz_vergeben(id):
		_orb_ok.rpc_id(multiplayer.get_remote_sender_id(), id)

@rpc("authority", "call_remote", "reliable")
func _orb_ok(id: int) -> void:
	if aktiv:
		main.orbs.netz_bekommen(id)

# ---------------------------------------------------------------- Adler (Host entscheidet Platz und Besitzerin)
func adler_platz(p: Vector3, w: float) -> void:
	if _verbunden():
		_adler_platz.rpc_id(gegner_id, p, w)

## Host meldet, wem der Adler jetzt gehoert (meiner = dem Host)
func adler_besitzerin(meiner: bool) -> void:
	if _verbunden():
		_adler_besitz.rpc_id(gegner_id, not meiner)

func adler_anfragen() -> void:
	if _verbunden():
		_adler_will.rpc_id(1)

func adler_angriff(hinten: Vector3, seite: Vector3) -> void:
	if _verbunden():
		_adler_angriff.rpc_id(gegner_id, hinten, seite)

func adler_urteil(r: String) -> void:
	if _verbunden():
		_adler_urteil.rpc_id(gegner_id, r)

@rpc("authority", "call_remote", "reliable")
func _adler_platz(p: Vector3, w: float) -> void:
	if aktiv:
		main.adler.netz_platz(p, w)

## meiner: der Adler gehoert jetzt der Empfaengerin selbst
@rpc("authority", "call_remote", "reliable")
func _adler_besitz(meiner: bool) -> void:
	if aktiv:
		main.adler.netz_besitz(_spielerin() if meiner else gegnerin)

@rpc("any_peer", "call_remote", "reliable")
func _adler_will() -> void:
	if aktiv and host and runde_laeuft and is_instance_valid(gegnerin) and main.adler.rekrutieren(gegnerin):
		adler_besitzerin(false)

@rpc("any_peer", "call_remote", "reliable")
func _adler_angriff(hinten: Vector3, seite: Vector3) -> void:
	if aktiv:
		main.adler.netz_angriff(hinten, seite)

@rpc("any_peer", "call_remote", "reliable")
func _adler_urteil(r: String) -> void:
	if aktiv:
		main.adler.netz_urteil(r)

# ---------------------------------------------------------------- Runden (Host entscheidet)
@rpc("any_peer", "call_remote", "reliable")
func _bereit() -> void:
	gast_bereit = true
	if aktiv and host and runde == 0:
		_runde_starten(1)

func _runde_starten(nr: int) -> void:
	_runde_neu.rpc(nr, punkte[0], punkte[1])

@rpc("authority", "call_local", "reliable")
func _runde_neu(nr: int, ph: int, pg: int) -> void:
	if not aktiv:
		return
	runde = nr
	punkte = [ph, pg]
	runde_laeuft = true
	var sp: Array = KARTEN.k().startpunkte
	main.runde_aufbauen(sp[0 if host else 1], sp[1 if host else 0])
	var p := meine_punkte()
	main.hud.melden("Runde %d" % nr, "Kampf!" if nr == 1 else "%d : %d" % p)

## Eigene Figur ist besiegt (main.gd _verloren)
func ich_tot() -> void:
	if not aktiv:
		return
	var s := _spielerin()
	var fin: bool = s != null and s.finisher_tod # Finisher laeuft: der Host wartet laenger
	if host:
		_runde_ende(false, fin)
	elif _verbunden():
		_tot.rpc_id(1, fin)

@rpc("any_peer", "call_remote", "reliable")
func _tot(fin: bool) -> void:
	if aktiv and host:
		_runde_ende(true, fin)

func _runde_ende(host_siegt: bool, fin := false) -> void:
	if not runde_laeuft or vorbei:
		return
	runde_laeuft = false
	var lauf := _lauf
	if fin:
		# Erst den Finisher zu Ende spielen lassen (finisher.gd), dann Rundenmeldung und Pause
		await get_tree().create_timer(FINISHER_DAUER, true).timeout
		if not aktiv or lauf != _lauf:
			return
	punkte[0 if host_siegt else 1] += 1
	var schluss: bool = punkte[0] >= SIEGE or punkte[1] >= SIEGE
	_runde_vorbei.rpc(host_siegt, punkte[0], punkte[1], schluss)
	await get_tree().create_timer(PAUSE + (0.8 if schluss else 0.0), true).timeout
	if not aktiv or lauf != _lauf:
		return
	if schluss:
		_duell_vorbei.rpc(host_siegt, punkte[0], punkte[1])
	else:
		_runde_starten(runde + 1)

@rpc("authority", "call_local", "reliable")
func _runde_vorbei(host_siegt: bool, ph: int, pg: int, schluss: bool) -> void:
	if not aktiv:
		return
	runde_laeuft = false
	punkte = [ph, pg]
	vorbei = schluss
	var ich_siege := host_siegt == host
	var s := _spielerin()
	if s:
		s.steuerbar = false
	var p := meine_punkte()
	if schluss:
		main.hud.melden("Sieg!" if ich_siege else "Niederlage", "%d : %d" % p, true)
	else:
		main.hud.melden("Runde gewonnen" if ich_siege else "Runde verloren", "%d : %d" % p, true)

@rpc("authority", "call_local", "reliable")
func _duell_vorbei(host_siegt: bool, ph: int, pg: int) -> void:
	if not aktiv:
		return
	punkte = [ph, pg]
	var ich_siege := host_siegt == host
	var p := meine_punkte()
	main.duell_ende("Sieg!" if ich_siege else "Niederlage", ("Du hast das Duell %d : %d gewonnen." if ich_siege else "Du hast das Duell %d : %d verloren.") % p)

## Punkte aus eigener Sicht: [meine, ihre]
func meine_punkte() -> Array:
	return [punkte[0], punkte[1]] if host else [punkte[1], punkte[0]]