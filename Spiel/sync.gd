extends Node
## Online-Spiel mit 2 bis 4 Spielerinnen: Abgleich (liegt immer als "Sync" unter Main, aktiv nur im Spiel).
## Jede ist fuer ihre eigene Figur zustaendig und schickt ihren Zustand 60 mal pro Sekunde (unzuverlaessig; der
## Zeitstempel dient als Laufnummer, alte und doppelte Pakete werden verworfen, vertauschte einsortiert).
## Die Figuren der anderen (Netz-Kopien, spielerin.gd mit netz = true, netz_peer = ihre Peer-ID) werden je mit
## eigenem kleinem Puffer weich interpoliert (Kanal).
## Aktionen (Hieb, E, Q, X, Treffer, Tod ...) kommen zusaetzlich als zuverlaessige Ereignisse mit Zeitstempel und
## werden zum passenden Zeitpunkt der Interpolation an der Kopie nachgespielt.
## Verbindungen gibt es nur zwischen Host und Gaesten. Alles laeuft ueber den Host: ein Gast schickt an den Host,
## der fuehrt es selbst aus und/oder leitet es mit der Absender-ID weiter (_an, _an_alle). So geht es mit Steam und ENet gleich.
## Treffer: Die Angreiferin prueft gegen die Kopie und schickt den Treffer an das Opfer. Dessen echte Figur
## entscheidet (Block, Schutz) und antwortet, damit die X-Ladung stimmt. Das Opfer merkt sich, wer zuletzt traf (Kill).
## Der Host (Peer 1) entscheidet Gemeinsames: Orbs, Adler, Runden. Jede gegen jede: Wer stirbt, schaut zu (main.gd),
## die Runde endet, wenn hoechstens eine noch lebt. Wer zuerst SIEGE Runden gewinnt, beendet das Spiel; danach
## Rangliste nach Kills (dann Rundensiege).
## Finisher (finisher.gd): Das Opfer meldet "tod" mit finisher = true; der Host zeigt Rundenmeldung und naechste
## Runde erst FINISHER_DAUER spaeter.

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

const SPIELERIN := preload("res://spielerin.gd")
const KILL_FENSTER := 15000.0 # ms: so lange nach dem letzten Treffer zaehlt ein Tod (Brand, Sturz) als Kill der Angreiferin

class Kanal:
	var puffer: Array = [] # empfangene Zustaende, nach Zeit geordnet
	var ereignisse: Array = [] # [zeit, name, werte], warten auf ihren Zeitpunkt
	var versatz := 0.0 # eigene Uhr minus Uhr der anderen (ms), aus der kuerzesten Laufzeit geschaetzt
	var versatz_da := false
	var zittern := 4.0
	var verzoegerung := 70.0 # Interpolationspuffer (ms), passt sich dem Zittern an
	var rt := 0.0 # Darstellungszeitpunkt (Uhr der anderen, ms)
	var rt_da := false

var aktiv := false
var main: Node3D
var figuren := {} # Peer-ID -> Netz-Kopie
var kanaele := {} # Peer-ID -> Kanal
var namen := {} # Peer-ID -> Name (auch die eigene)
var arten := {} # Peer-ID -> Figur (auch die eigene)
var spieler: Array = [] # alle Peer-IDs dieses Spiels (aufsteigend, auch die eigene); Reihenfolge = Startpunkte
var ich := 1
var host := false
var gegnerin: CharacterBody3D = null # erste Netz-Kopie (fuer Zwei-Spielerinnen-Anzeigen)
var gegner_id := 0 # ihre Peer-ID
var runde := 0
var siege := {} # Peer-ID -> gewonnene Runden
var kills := {} # Peer-ID -> besiegte Gegnerinnen
var tode := {} # Peer-ID -> wie oft besiegt
var lebend := {} # Host: wer in dieser Runde noch lebt
var runde_laeuft := false
var bereit := {} # Host: wer sein Spiel aufgebaut hat
var vorbei := false # Spiel entschieden
var _lauf := 0 # zaehlt die Spiele: alte Wartezeiten (Rundenpause) gelten nach einem neuen Start nicht mehr

var _start_us := 0
var _takt := 0
var verzoegerung := 70.0 # nur Anzeige: groesster Puffer der Kanaele
var _treffer_nr := 0
var _angreifer := 0 # wer die eigene Figur zuletzt getroffen hat (Peer-ID)
var _angreifer_t := -1.0e9
var ping := -1 # selbst gemessen (zum Host), falls es keinen Netz-Autoload gibt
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

## Figur zu einer Peer-ID: die eigene oder ihre Netz-Kopie
func figur_von(peer: int) -> Node:
	if peer == ich:
		return _spielerin()
	var f = figuren.get(peer)
	return f if is_instance_valid(f) else null

## Peer-ID zu einer Figur (0 = keine Online-Figur)
func peer_von(f: Node) -> int:
	if f == null:
		return 0
	if f == _spielerin():
		return ich
	var p = f.get("netz_peer")
	return int(p) if p != null else 0

func anzahl() -> int:
	return spieler.size()

func name_von(peer: int) -> String:
	var n := String(namen.get(peer, ""))
	return n if n != "" else ("Spielerin %d" % (spieler.find(peer) + 1))

# ---------------------------------------------------------------- Beginn und Ende
## figs: Peer-ID -> Netz-Kopie. arten_/namen_: Peer-ID -> Figur bzw. Name (alle, auch die eigene)
func beginnen(figs: Dictionary, arten_ := {}, namen_ := {}) -> void:
	figuren = figs.duplicate()
	aktiv = true
	vorbei = false
	_lauf += 1
	_start_us = Time.get_ticks_usec()
	ich = multiplayer.get_unique_id()
	host = multiplayer.is_server()
	kanaele.clear()
	for p in figuren:
		kanaele[p] = Kanal.new()
	spieler = figuren.keys()
	spieler.append(ich)
	spieler.sort()
	arten = arten_.duplicate()
	namen = namen_.duplicate()
	gegner_id = 0
	gegnerin = null
	for p in spieler:
		if p != ich:
			gegner_id = p
			gegnerin = figuren[p]
			break
	verzoegerung = 70.0
	runde = 0
	siege.clear()
	kills.clear()
	tode.clear()
	for p in spieler:
		siege[p] = 0
		kills[p] = 0
		tode[p] = 0
	lebend.clear()
	runde_laeuft = false
	_angreifer = 0
	if host:
		bereit[ich] = true
		_alle_bereit_pruefen()
	elif _verbunden():
		_an(1, "bereit", [])

func beenden() -> void:
	aktiv = false
	runde_laeuft = false
	bereit.clear()
	figuren.clear()
	kanaele.clear()
	gegnerin = null

func _peer_weg(id: int) -> void:
	if not aktiv:
		return
	# Gibt es den Netz-Autoload, meldet der die Trennung selbst an Main
	if _netz() != null:
		return
	if id == 1 and not host:
		main.duell_abbrechen("Die Verbindung zum Gastgeber ist abgebrochen.")
	elif spieler.has(id) and main.has_method("spieler_weg"):
		main.spieler_weg(id)

## Eine Mitspielerin hat das Spiel verlassen (main.gd spieler_weg): ihre Figur ist weg, das Spiel geht weiter
func spieler_weg(id: int) -> void:
	if not aktiv or id == ich:
		return
	figuren.erase(id)
	kanaele.erase(id)
	var war_lebend: bool = lebend.get(id, false)
	lebend.erase(id)
	bereit.erase(id)
	if gegner_id == id:
		gegner_id = 0
		gegnerin = null
		for p in spieler:
			if p != ich and p != id and figuren.has(p):
				gegner_id = p
				gegnerin = figuren[p]
				break
	if main.hud.has_method("kill_melden"):
		main.hud.kill_melden("%s hat das Spiel verlassen" % name_von(id))
	if not host:
		return
	_an_alle("spieler_weg", [id]) # die Gaeste haben keine Verbindung zu ihr: der Host sagt es ihnen
	if figuren.is_empty():
		# allein uebrig: das Spiel ist entschieden
		if not vorbei:
			vorbei = true
			runde_laeuft = false
			_an_alle("duell_vorbei", [siege, kills, tode, true])
			_n_duell_vorbei(ich, siege, kills, tode, true)
		return
	if runde == 0:
		_alle_bereit_pruefen()
	elif runde_laeuft and war_lebend:
		_lebende_pruefen(false)

func _n_spieler_weg(von: int, id: int) -> void:
	if aktiv and von == 1 and not host and main.has_method("spieler_weg"):
		main.spieler_weg(id)

## Nur senden, solange eine Verbindung besteht
func _verbunden() -> bool:
	if not aktiv or not multiplayer.has_multiplayer_peer():
		return false
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	return not multiplayer.get_peers().is_empty()

func _peer_offen(p: int) -> bool:
	return multiplayer.get_peers().has(p)

# ---------------------------------------------------------------- Weiterleiten ueber den Host
## Nachricht m (Handler _n_<m>(von, ...)) an alle anderen
func _an_alle(m: String, args: Array, zuverl := true) -> void:
	if not _verbunden():
		return
	if host:
		for p in spieler:
			if p != ich and _peer_offen(p):
				_sende(p, ich, m, args, zuverl)
	else:
		_hoch(0, m, args, zuverl)

## Nachricht m an eine bestimmte Spielerin (an sich selbst: gleich ausfuehren)
func _an(p: int, m: String, args: Array, zuverl := true) -> void:
	if p == ich:
		_ausfuehren(ich, m, args)
		return
	if not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty():
		return
	if host:
		if _peer_offen(p):
			_sende(p, ich, m, args, zuverl)
	else:
		_hoch(p, m, args, zuverl)

func _sende(p: int, von: int, m: String, args: Array, zuverl: bool) -> void:
	if zuverl:
		_von_z.rpc_id(p, von, m, args)
	else:
		_von_u.rpc_id(p, von, m, args)

func _hoch(ziel: int, m: String, args: Array, zuverl: bool) -> void:
	if zuverl:
		_hoch_z.rpc_id(1, ziel, m, args)
	else:
		_hoch_u.rpc_id(1, ziel, m, args)

@rpc("any_peer", "call_remote", "reliable")
func _hoch_z(ziel: int, m: String, args: Array) -> void:
	_weiterleiten(ziel, m, args, true)

@rpc("any_peer", "call_remote", "unreliable")
func _hoch_u(ziel: int, m: String, args: Array) -> void:
	_weiterleiten(ziel, m, args, false)

## Host: Nachricht eines Gasts ausfuehren (ziel 0 oder Host) und/oder weiterleiten
func _weiterleiten(ziel: int, m: String, args: Array, zuverl: bool) -> void:
	if not multiplayer.is_server():
		return
	var von := multiplayer.get_remote_sender_id()
	if ziel == 0:
		for p in spieler:
			if p != ich and p != von and _peer_offen(p):
				_sende(p, von, m, args, zuverl)
		_ausfuehren(von, m, args)
	elif ziel == multiplayer.get_unique_id():
		_ausfuehren(von, m, args)
	elif _peer_offen(ziel):
		_sende(ziel, von, m, args, zuverl)

@rpc("authority", "call_remote", "reliable")
func _von_z(von: int, m: String, args: Array) -> void:
	_ausfuehren(von, m, args)

@rpc("authority", "call_remote", "unreliable")
func _von_u(von: int, m: String, args: Array) -> void:
	_ausfuehren(von, m, args)

func _ausfuehren(von: int, m: String, args: Array) -> void:
	var f := "_n_" + m
	if not has_method(f):
		return
	var a: Array = [von]
	a.append_array(args)
	callv(f, a)

# ---------------------------------------------------------------- Laufend
func _physics_process(_delta: float) -> void:
	if not _verbunden():
		return
	_takt += 1
	if _takt % SENDE_TAKT == 0:
		var s := _spielerin()
		if s:
			_an_alle("zustand", [_packen(s)], false)

func _process(delta: float) -> void:
	if not aktiv:
		return
	# Online bleibt die Welt nie stehen: das Menue liegt hoechstens darueber
	if get_tree().paused:
		get_tree().paused = false
	var s := _spielerin()
	if s and runde_laeuft:
		s.steuerbar = main.menue.zustand == main.menue.SPIEL
	_ping_ab -= delta
	if _ping_ab <= 0.0 and _verbunden() and not host:
		_ping_ab = 1.0
		_ping.rpc_id(1, _uhr())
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

func _n_zustand(von: int, z: PackedFloat32Array) -> void:
	if not aktiv or z.size() != Z_ANZAHL:
		return
	var k: Kanal = kanaele.get(von)
	if k == null:
		return
	var probe: float = _uhr() - z[Z_T]
	# Kuerzeste Laufzeit sofort uebernehmen, laengere nur ganz langsam (Uhren driften, Wege aendern sich)
	if not k.versatz_da:
		k.versatz = probe
		k.versatz_da = true
	elif probe < k.versatz:
		k.versatz = probe
	else:
		k.versatz += (probe - k.versatz) * 0.002
	k.zittern = lerpf(k.zittern, probe - k.versatz, 0.05)
	k.verzoegerung = lerpf(k.verzoegerung, clampf(28.0 + k.zittern * 2.5, 55.0, 160.0), 0.02)
	verzoegerung = k.verzoegerung
	# Nach Zeit einsortieren: vertauschte Pakete an ihren Platz, zu alte und doppelte weg
	var pu: Array = k.puffer
	var i := pu.size()
	while i > 0 and pu[i - 1][Z_T] > z[Z_T]:
		i -= 1
	if i == 0 and not pu.is_empty():
		return
	if i > 0 and pu[i - 1][Z_T] == z[Z_T]:
		return
	pu.insert(i, z)
	if pu.size() > 90:
		k.puffer = pu.slice(pu.size() - 60)

## Zustand der Kopie f zum aktuellen Darstellungszeitpunkt (jetzt minus Puffer), weich interpoliert.
## Faellige Ereignisse werden vorher an der Kopie ausgeloest. Leer, solange noch nichts angekommen ist.
func abtasten(f: Node = null) -> Dictionary:
	if not aktiv:
		return {}
	if f == null:
		f = gegnerin
	var kp := peer_von(f)
	var k: Kanal = kanaele.get(kp)
	if k == null or k.puffer.is_empty():
		return {}
	# Je Physik-Takt genau einen Takt weiter und nur sanft zur Echtzeit hingezogen: bei niedriger Bildrate
	# laufen mehrere Takte in einem Bild, sie sollen trotzdem gleichmaessig weiterkommen
	var soll := _uhr() - k.versatz - k.verzoegerung
	var schritt := 1000.0 / Engine.physics_ticks_per_second
	if not k.rt_da or absf(k.rt + schritt - soll) > 150.0:
		k.rt = soll
		k.rt_da = true
	else:
		k.rt = lerpf(k.rt + schritt, soll, 0.06)
	var rt := k.rt
	while not k.ereignisse.is_empty() and k.ereignisse[0][0] <= rt:
		var e: Array = k.ereignisse.pop_front()
		if is_instance_valid(f):
			f.netz_ereignis(e[1], e[2])
	var pu: Array = k.puffer
	var i := pu.size() - 1
	while i > 0 and pu[i][Z_T] > rt:
		i -= 1
	var a: PackedFloat32Array = pu[i]
	var b: PackedFloat32Array = pu[i + 1] if i + 1 < pu.size() else a
	var kk := 0.0
	var extra := 0.0 # Sekunden ueber den letzten Zustand hinaus (Luecke: kurz weiterrechnen)
	if a != b:
		kk = clampf((rt - a[Z_T]) / maxf(b[Z_T] - a[Z_T], 0.001), 0.0, 1.0)
	elif rt > a[Z_T]:
		extra = minf(rt - a[Z_T], 150.0) / 1000.0
	if i > 3:
		k.puffer = pu.slice(i - 2)
	return _mischen(a, b, kk, rt, extra)

func _mischen(a: PackedFloat32Array, b: PackedFloat32Array, k: float, rt: float, extra: float) -> Dictionary:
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
	_an_alle("ereignis", [_uhr(), n, werte])

func _n_ereignis(von: int, t: float, n: String, werte: Array) -> void:
	if not aktiv:
		return
	var k: Kanal = kanaele.get(von)
	var f := figur_von(von)
	if k == null or f == null:
		return
	# Vor dem ersten Zustand gibt es noch keine Uhr: sofort ausloesen
	if not k.versatz_da:
		f.netz_ereignis(n, werte)
		return
	k.ereignisse.append([t, n, werte])

# ---------------------------------------------------------------- Treffer
## Die eigene Figur hat die Kopie ziel getroffen: an deren Spielerin schicken.
## art/punkt: Pfeile der Bogenschuetzinnen (spielerin.gd treffer), sonst leer
func treffer_senden(aus: Vector3, schaden: int, schutzzeit: float, hieb: bool, art := "", punkt := Vector3.INF, ziel: Node = null) -> void:
	if not runde_laeuft:
		return
	var p := peer_von(ziel) if ziel else gegner_id
	if p == 0 or p == ich:
		return
	_treffer_nr += 1
	_an(p, "treffer_an", [_treffer_nr, aus, schaden, schutzzeit, hieb, art, punkt])

func _n_treffer_an(von: int, nr: int, aus: Vector3, schaden: int, schutzzeit: float, hieb: bool, art: String, punkt: Vector3) -> void:
	var s := _spielerin()
	var r := "nichts"
	if aktiv and runde_laeuft and s:
		angreifer_merken_peer(von) # vor dem Treffer: stirbt sie daran, zaehlt der Kill schon
		r = s.treffer(aus, schaden, schutzzeit, hieb, art, punkt)
	# Pfeile laden X mit ihrem Schaden (Schwerthiebe mit HIEB_SCHADEN), erst mit dieser Antwort
	_an(von, "treffer_antwort", [nr, r, hieb, schaden if art != "" else 0])

func _n_treffer_antwort(von: int, _nr: int, r: String, hieb: bool, pfeil_schaden: int) -> void:
	var s := _spielerin()
	if not aktiv or r != "getroffen":
		return
	var f := figur_von(von)
	if is_instance_valid(f) and f != s:
		f.treffer_bestaetigt()
	if s and hieb:
		s._x_laden(s.HIEB_SCHADEN)
	elif s and pfeil_schaden > 0 and s.get("bogen") != null:
		s._x_laden(pfeil_schaden)

## Wer die eigene Figur zuletzt angegriffen hat (fuer den Kill): Figur bzw. Peer-ID
func angreifer_merken(f: Node) -> void:
	angreifer_merken_peer(peer_von(f))

func angreifer_merken_peer(p: int) -> void:
	if p != 0 and p != ich:
		_angreifer = p
		_angreifer_t = _uhr()

# ---------------------------------------------------------------- Orbs (Host entscheidet)
func orb_neu(id: int, farbe: String, p: Vector3) -> void:
	_an_alle("orb_neu", [id, farbe, p])

func orb_weg(id: int) -> void:
	_an_alle("orb_weg", [id])

func orbs_leeren() -> void:
	_an_alle("orbs_leeren", [])

func orb_anfragen(id: int) -> void:
	_an(1, "orb_will", [id])

func _n_orb_neu(von: int, id: int, farbe: String, p: Vector3) -> void:
	if aktiv and von == 1:
		main.orbs.netz_neu(id, farbe, p)

func _n_orb_weg(von: int, id: int) -> void:
	if aktiv and von == 1:
		main.orbs.netz_weg(id)

func _n_orbs_leeren(von: int) -> void:
	if aktiv and von == 1:
		main.orbs.netz_leeren()

func _n_orb_will(von: int, id: int) -> void:
	if aktiv and host and runde_laeuft and main.orbs.netz_vergeben(id):
		_an(von, "orb_ok", [id])
		for p in spieler: # bei den anderen verschwindet er einfach
			if p != ich and p != von:
				_an(p, "orb_weg", [id])

func _n_orb_ok(von: int, id: int) -> void:
	if aktiv and von == 1:
		main.orbs.netz_bekommen(id)

# ---------------------------------------------------------------- Adler (Host entscheidet Platz und Besitzerin)
func adler_platz(p: Vector3, w: float) -> void:
	_an_alle("adler_platz", [p, w])

## Host meldet, wem der Adler jetzt gehoert (meiner = dem Host selbst)
func adler_besitzerin(meiner: bool) -> void:
	if meiner:
		_an_alle("adler_besitz", [ich])

func adler_anfragen() -> void:
	_an(1, "adler_will", [])

## Eigener Adler greift an: an alle, mit dem Ziel (dort fliegt er dieselbe Bahn)
func adler_angriff(hinten: Vector3, seite: Vector3) -> void:
	_an_alle("adler_angriff", [hinten, seite, peer_von(main.adler.ziel)])

func adler_urteil(r: String) -> void:
	_an_alle("adler_urteil", [r])

func _n_adler_platz(von: int, p: Vector3, w: float) -> void:
	if aktiv and von == 1:
		main.adler.netz_platz(p, w)

func _n_adler_besitz(von: int, wer: int) -> void:
	if aktiv and von == 1:
		main.adler.netz_besitz(figur_von(wer))

func _n_adler_will(von: int) -> void:
	if not (aktiv and host and runde_laeuft):
		return
	var f := figur_von(von)
	if f and main.adler.rekrutieren(f):
		_an_alle("adler_besitz", [von])

func _n_adler_angriff(_von: int, hinten: Vector3, seite: Vector3, ziel: int) -> void:
	if aktiv:
		main.adler.netz_angriff(hinten, seite, figur_von(ziel))

func _n_adler_urteil(_von: int, r: String) -> void:
	if aktiv:
		main.adler.netz_urteil(r)

# ---------------------------------------------------------------- Runden (Host entscheidet)
func _n_bereit(von: int) -> void:
	bereit[von] = true
	_alle_bereit_pruefen()

func _alle_bereit_pruefen() -> void:
	if not (aktiv and host and runde == 0):
		return
	for p in spieler:
		if p != ich and not bereit.get(p, false):
			return
	_runde_starten(1)

## Startpunkte fuer n Spielerinnen: die zwei festen der Karte, weitere seitlich in der Mitte dazwischen (freier Boden)
func startpunkte(n: int) -> Array:
	var sp: Array = KARTEN.k().startpunkte.duplicate()
	if n <= sp.size():
		return sp.slice(0, maxi(n, 2))
	var a: Vector3 = sp[0]
	var b: Vector3 = sp[1]
	var mitte := (a + b) * 0.5
	var quer := (b - a).cross(Vector3.UP)
	quer = quer.normalized() if quer.length() > 0.01 else Vector3.RIGHT
	var raum := main.get_world_3d().direct_space_state
	var gefunden: Array = []
	# Kandidaten: seitlich der Linie zwischen den beiden festen Punkten (Mitte, dann Viertel), nah zuerst bei ~9 m
	for t in [0.5, 0.38, 0.62, 0.28, 0.72]:
		var m: Vector3 = a.lerp(b, t)
		for d in [9.0, 7.0, 11.0, 5.0, 13.0, 15.0, 4.0]:
			for sg in [1.0, -1.0]:
				var p: Vector3 = m + quer * d * sg
				var alle: Array = sp + gefunden
				if alle.any(func(q: Vector3) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < 8.0):
					continue
				var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 4.0, 1))
				if h.is_empty() or h.normal.y < 0.8 or absf(h.position.y - m.y) > 1.5:
					continue
				# frei zur Linie hin (keine Wand direkt davor)
				var oben: Vector3 = h.position + Vector3.UP * 1.0
				var w := raum.intersect_ray(PhysicsRayQueryParameters3D.create(oben, m + Vector3.UP * 1.0, 1))
				if not w.is_empty() and w.position.distance_to(oben) < 3.0:
					continue
				gefunden.append(Vector3(h.position.x, h.position.y, h.position.z))
				if sp.size() + gefunden.size() >= n:
					sp.append_array(gefunden)
					return sp
	while sp.size() + gefunden.size() < n: # Notfall: neben den festen Punkten
		gefunden.append(sp[gefunden.size() % 2] + quer * 2.5 * (1.0 if gefunden.size() < 2 else -1.0))
	sp.append_array(gefunden)
	return sp

func _runde_starten(nr: int) -> void:
	lebend.clear()
	for p in spieler:
		lebend[p] = true
	var sp := startpunkte(spieler.size())
	_an_alle("runde_neu", [nr, siege, kills, tode, spieler, sp])
	_n_runde_neu(ich, nr, siege, kills, tode, spieler, sp)

func _n_runde_neu(von: int, nr: int, sg: Dictionary, kl: Dictionary, td: Dictionary, reihe: Array, sp: Array) -> void:
	if not aktiv or von != 1:
		return
	runde = nr
	siege = sg.duplicate()
	kills = kl.duplicate()
	tode = td.duplicate()
	runde_laeuft = true
	_angreifer = 0
	var i := reihe.find(ich)
	var mein: Vector3 = sp[i] if i >= 0 and i < sp.size() else sp[0]
	# Blick: zur anderen (zwei) bzw. zur Mitte der anderen
	var blick := Vector3.ZERO
	var n := 0
	for j in sp.size():
		if j != i and j < reihe.size():
			blick += sp[j]
			n += 1
	blick = blick / maxf(n, 1) if n > 0 else mein + Vector3.FORWARD
	main.runde_aufbauen(mein, blick)
	if spieler.size() <= 2:
		var p := meine_punkte()
		main.hud.melden("Runde %d" % nr, "Kampf!" if nr == 1 else "%d : %d" % p)
	else:
		main.hud.melden("Runde %d" % nr, "Jede gegen jede – Kampf!" if nr == 1 else "Du: %d Runden, %d Kills" % [siege.get(ich, 0), kills.get(ich, 0)])

## Eigene Figur ist besiegt (main.gd _verloren)
func ich_tot() -> void:
	if not aktiv:
		return
	var s := _spielerin()
	var fin: bool = s != null and s.finisher_tod # Finisher laeuft: der Host wartet laenger
	var taeter := _angreifer if _uhr() - _angreifer_t < KILL_FENSTER else 0
	_an(1, "tot", [fin, taeter])

func _n_tot(von: int, fin: bool, taeter: int) -> void:
	if not (aktiv and host and runde_laeuft) or not lebend.get(von, false):
		return
	lebend[von] = false
	tode[von] = int(tode.get(von, 0)) + 1
	if taeter != 0 and taeter != von and spieler.has(taeter):
		kills[taeter] = int(kills.get(taeter, 0)) + 1
	else:
		taeter = 0
	_an_alle("kill", [von, taeter, kills, tode])
	_n_kill(ich, von, taeter, kills, tode)
	_lebende_pruefen(fin)

## Host: hoechstens eine lebt noch? Dann ist die Runde vorbei
func _lebende_pruefen(fin: bool) -> void:
	var uebrig: Array = []
	for p in lebend:
		if lebend[p]:
			uebrig.append(p)
	if uebrig.size() <= 1:
		_runde_ende(uebrig[0] if uebrig.size() == 1 else 0, fin)

## Meldung, wer wen besiegt hat (alle), dazu der neue Stand der Kills
func _n_kill(von: int, opfer: int, taeter: int, kl: Dictionary, td: Dictionary) -> void:
	if not aktiv or von != 1:
		return
	kills = kl.duplicate()
	tode = td.duplicate()
	if not main.hud.has_method("kill_melden"):
		return
	var t := ""
	if taeter == 0:
		t = "Du bist ausgeschieden" if opfer == ich else "%s ist ausgeschieden" % name_von(opfer)
	elif taeter == ich:
		t = "Du hast %s besiegt" % name_von(opfer)
	elif opfer == ich:
		t = "%s hat dich besiegt" % name_von(taeter)
	else:
		t = "%s hat %s besiegt" % [name_von(taeter), name_von(opfer)]
	main.hud.kill_melden(t, taeter == ich)

func _runde_ende(sieger: int, fin := false) -> void:
	if not runde_laeuft or vorbei:
		return
	runde_laeuft = false
	var lauf := _lauf
	if fin:
		# Erst den Finisher zu Ende spielen lassen (finisher.gd), dann Rundenmeldung und Pause
		await get_tree().create_timer(FINISHER_DAUER, true).timeout
		if not aktiv or lauf != _lauf:
			return
	if sieger != 0:
		siege[sieger] = int(siege.get(sieger, 0)) + 1
	var schluss := false
	for p in siege:
		if int(siege[p]) >= SIEGE:
			schluss = true
	_an_alle("runde_vorbei", [sieger, siege, kills, schluss])
	_n_runde_vorbei(ich, sieger, siege, kills, schluss)
	await get_tree().create_timer(PAUSE + (0.8 if schluss else 0.0), true).timeout
	if not aktiv or lauf != _lauf:
		return
	if schluss:
		_an_alle("duell_vorbei", [siege, kills, tode, false])
		_n_duell_vorbei(ich, siege, kills, tode, false)
	else:
		_runde_starten(runde + 1)

func _n_runde_vorbei(von: int, sieger: int, sg: Dictionary, kl: Dictionary, schluss: bool) -> void:
	if not aktiv or von != 1:
		return
	runde_laeuft = false
	siege = sg.duplicate()
	kills = kl.duplicate()
	vorbei = schluss
	var s := _spielerin()
	if s:
		s.steuerbar = false
	if spieler.size() <= 2:
		var ich_siege := sieger == ich
		var p := meine_punkte()
		if schluss:
			main.hud.melden("Sieg!" if ich_siege else "Niederlage", "%d : %d" % p, true)
		else:
			main.hud.melden("Runde gewonnen" if ich_siege else ("Runde verloren" if sieger != 0 else "Unentschieden"), "%d : %d" % p, true)
		return
	var unten := "Du: %d Runden, %d Kills" % [siege.get(ich, 0), kills.get(ich, 0)]
	if sieger == ich:
		main.hud.melden("Spiel gewonnen!" if schluss else "Runde gewonnen", unten, true)
	elif sieger != 0:
		main.hud.melden(("%s gewinnt das Spiel" if schluss else "%s gewinnt die Runde") % name_von(sieger), unten, true)
	else:
		main.hud.melden("Keine überlebt", unten, true)

## Spiel entschieden: Rangliste (Kills, dann Rundensiege), dann zurueck ins Menue
func _n_duell_vorbei(von: int, sg: Dictionary, kl: Dictionary, td: Dictionary, alle_weg: bool) -> void:
	if not aktiv or von != 1:
		return
	siege = sg.duplicate()
	kills = kl.duplicate()
	tode = td.duplicate()
	var r := rangliste()
	var platz := 1
	var zeilen: Array = []
	for i in r.size():
		var e: Dictionary = r[i]
		if i > 0 and (e.kills != r[i - 1].kills or e.siege != r[i - 1].siege):
			platz = i + 1
		e.platz = platz
		var wer: String = "Du" if e.peer == ich else name_von(e.peer)
		var fig: String = ""
		var a := String(arten.get(e.peer, ""))
		if SPIELERIN.FIGUREN.has(a):
			fig = " (%s)" % SPIELERIN.FIGUREN[a].name
		zeilen.append("Platz %d:  %s%s – %d %s, %d %s" % [platz, wer, fig, e.kills, "Kill" if e.kills == 1 else "Kills", e.siege, "Runde" if e.siege == 1 else "Runden"])
	var mein := 1
	for e in r:
		if e.peer == ich:
			mein = e.platz
	var titel := "Sieg!" if mein == 1 else "Platz %d" % mein
	var text := "\n".join(zeilen)
	if alle_weg:
		text = "Alle anderen haben das Spiel verlassen.\n" + text
	main.duell_ende(titel, text)

## [{peer, kills, siege, tode}] sortiert: mehr Kills vorn, bei Gleichstand mehr Rundensiege, dann weniger Tode
func rangliste() -> Array:
	var l: Array = []
	for p in spieler:
		l.append({"peer": p, "kills": int(kills.get(p, 0)), "siege": int(siege.get(p, 0)), "tode": int(tode.get(p, 0))})
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.kills != b.kills:
			return a.kills > b.kills
		if a.siege != b.siege:
			return a.siege > b.siege
		return a.tode < b.tode)
	return l

## Rundensiege aus eigener Sicht: [meine, die der (ersten) anderen]
func meine_punkte() -> Array:
	return [int(siege.get(ich, 0)), int(siege.get(gegner_id, 0))]
