extends Node
## Netz (Autoload): Verbindung fuer das Online-Duell.
## Ueber Steam (Lobby mit kurzem Code, Einladungen, Freundesliste) oder direkt per IP (ENet) als Notloesung.
## Steam gibt es nur in der exportierten Fassung mit GodotSteam-Vorlage. Darum wird Steam nur dynamisch
## angesprochen (Engine.get_singleton, ClassDB.instantiate), sonst gaebe es im Editor Parse-Fehler.

signal verbunden(peer_id: int)
signal getrennt(grund: String)
signal geaendert            # Status, Figuren, Namen oder Code haben sich geaendert (fuer das Menue)
signal fehler(text: String) # verstaendliche Fehlermeldung fuer das Menue
signal beitritt             # Beitritt ueber Steam-Einladung oder Freundesliste hat begonnen

const SPIELERIN := preload("res://spielerin.gd")
const KARTEN := preload("res://karten.gd")
const VERSION := 5                        # alle muessen dieselbe Fassung haben (2: Kartenwahl, 3: Daecher und Abgrund, 4: Bogenschuetzinnen, 5: bis zu vier)
const MAX_SPIELER := 4                    # so viele duerfen in eine Lobby (Host mitgezaehlt)
const KENNZEICHEN := "lost_knight_duell"  # damit fremde Spacewar-Lobbys nicht passen
const APP_ID := 480                       # Spacewar, kostenlose Test-App von Valve
const PORT := 24680
const ZEICHEN := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" # ohne 0/O und 1/I, gut abzutippen
const CODE_LAENGE := 6
# Werte aus GodotSteam (die Konstanten selbst sind ohne Steam nicht ansprechbar)
const LOBBY_OEFFENTLICH := 2       # Steam.LOBBY_TYPE_PUBLIC (nur oeffentliche Lobbys findet die Suche)
const VERGLEICH_GLEICH := 0        # Steam.LOBBY_COMPARISON_EQUAL
const DISTANZ_WELTWEIT := 3        # Steam.LOBBY_DISTANCE_FILTER_WORLDWIDE
const ERGEBNIS_OK := 1             # Steam.RESULT_OK
const BETRETEN_OK := 1             # Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS

# ---- Schnittstelle fuer das Spiel (main.gd)
var aktiv := false        # eine Online-Sitzung laeuft (Lobby oder Duell)
var ist_host := false
var gegner_id := 0        # Peer-ID der (ersten) anderen, 0 = niemand verbunden; beim Gast immer der Host
var mitspieler := {}      # Peer-ID -> {name, figur, version, revanche}: alle anderen in der Lobby (beim Gast vom Host gemeldet)
var _pings := {}          # Host: Peer-ID -> Ping in ms
var ping_ms := 0          # Hin und zurueck, geglaettet
var meine_figur := "ritterin"
var gegner_figur := ""
var gegner_name := ""
var karte := ""           # Karte des Duells: beim Host die eigene Wahl, beim Gast die vom Host gemeldete
var im_duell := false     # Host hat Start gedrueckt, das Duell laeuft
# ---- fuer das Menue
var mein_name := "Spielerin"
var art := ""             # "steam" oder "direkt"
var code := ""            # Lobby-Code (nur Steam)
var status := ""          # kurzer Text, was gerade passiert
var letzter_fehler := ""
var lobby_id := 0
var gegner_version := 0
var ich_revanche := false     # nach dem Duell: ich will nochmal
var gegner_revanche := false  # die andere will nochmal
var steam = null          # das Steam-Singleton, null ohne Steam
var steam_fehler := ""    # warum Steam nicht geht
var steam_hinweis := ""   # Warnung, wenn Steam eine andere App-ID meldet

var _ping_ab := 0.0
var _ping_roh := -1.0
var _warte_bis := 0.0     # Zeitlimit fuer Suche/Verbindungsaufbau (Sekunden seit Start), 0 = keins
var _suche_code := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	meine_figur = SPIELERIN.figur
	var n := OS.get_environment("USER")
	if n != "":
		mein_name = n.capitalize()
	multiplayer.peer_connected.connect(_peer_da)
	multiplayer.peer_disconnected.connect(_peer_weg)
	multiplayer.connection_failed.connect(_verbindung_fehlgeschlagen)
	multiplayer.server_disconnected.connect(_host_weg)
	if _netsock_neustart():
		return
	_steam_starten()

## SLSsteam (Linux) laesst Steam-P2P-Verbindungen scheitern: Steam meldet dem Spiel eine andere App-ID
## als die im Zertifikat (480), und Steams Netzwerkcode lehnt die Gegenseite dann ab ("Cert is not authorized").
## SLSsteam bringt dafuer den Patch netsock.so mit (steamnetsock-patch). Liegt er da, startet sich das Spiel
## einmal neu mit LD_AUDIT=netsock.so. Nur Linux, nur exportiert, nur einmal (LKD_NETSOCK verhindert Schleifen).
func _netsock_neustart() -> bool:
	if OS.get_name() != "Linux" or OS.has_feature("editor") or not Engine.has_singleton("Steam"):
		return false
	var so := OS.get_environment("HOME") + "/.config/SLSsteam/tools/netsock/netsock.so"
	var audit := OS.get_environment("LD_AUDIT")
	if not FileAccess.file_exists(so) or audit.contains("netsock") or OS.get_environment("LKD_NETSOCK") == "1":
		if audit.contains("netsock"):
			print("Netz: netsock-Patch geladen")
		return false
	OS.set_environment("LD_AUDIT", so if audit == "" else audit + ":" + so)
	OS.set_environment("LKD_NETSOCK", "1")
	var args := OS.get_cmdline_args()
	if DisplayServer.get_name() == "headless" and not args.has("--headless"):
		args.insert(0, "--headless")
	var nutzer := OS.get_cmdline_user_args()
	if not nutzer.is_empty():
		args.append("--")
		args.append_array(nutzer)
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		print("Netz: Neustart mit netsock-Patch fehlgeschlagen")
		return false
	print("Netz: SLSsteam gefunden, Neustart mit netsock-Patch (pid %d)" % pid)
	get_tree().quit()
	return true

## Steam starten, falls die GodotSteam-Vorlage verwendet wurde und Steam laeuft
func _steam_starten() -> void:
	if not Engine.has_singleton("Steam"):
		steam_fehler = "Steam nicht gefunden – Spiel über die Steam-Version starten"
		print("Netz: kein Steam in dieser Fassung (Editor oder normale Vorlage)")
		return
	var s = Engine.get_singleton("Steam")
	var r: Dictionary = s.steamInitEx(APP_ID, false)
	print("Netz: steamInitEx ", r)
	match int(r.get("status", 1)):
		0:
			pass
		2:
			steam_fehler = "Steam läuft nicht – bitte Steam starten und das Spiel neu öffnen"
			return
		3:
			steam_fehler = "Steam ist veraltet – bitte Steam aktualisieren"
			return
		_:
			steam_fehler = "Steam konnte nicht gestartet werden (%s)" % str(r.get("verbal", "?"))
			return
	steam = s
	mein_name = str(steam.getPersonaName())
	print("Netz: Steam bereit, angemeldet als ", mein_name)
	# Steam-Relaisnetz schon jetzt vorbereiten, sonst dauert der erste Verbindungsaufbau lange
	if steam.has_method("initRelayNetworkAccess"):
		steam.initRelayNetworkAccess()
	var app: int = int(steam.getAppID())
	print("Netz: App-ID ", app)
	if app != APP_ID:
		steam_hinweis = "Achtung: Steam meldet App %d statt %d – dann findet ihr euch eventuell nicht." % [app, APP_ID]
	steam.connect("lobby_created", _lobby_erstellt)
	steam.connect("lobby_joined", _lobby_betreten)
	steam.connect("lobby_match_list", _lobby_liste)
	steam.connect("join_requested", _einladung_angenommen)
	# Gestartet ueber eine Einladung, waehrend das Spiel noch nicht lief: +connect_lobby <id>
	var a := OS.get_cmdline_args()
	var i := a.find("+connect_lobby")
	if i >= 0 and i + 1 < a.size() and a[i + 1].to_int() > 0:
		var id := a[i + 1].to_int()
		# erst wenn Main und Menue stehen
		await get_tree().process_frame
		await get_tree().process_frame
		_lobby_beitreten(id)

func steam_da() -> bool:
	return steam != null

func _process(_d: float) -> void:
	if steam:
		steam.run_callbacks()
	var jetzt := Time.get_ticks_msec() * 0.001
	if _warte_bis > 0.0 and jetzt > _warte_bis:
		_warte_bis = 0.0
		if _suche_code != "":
			_suche_code = ""
			_fehler("Steam antwortet nicht. Bitte nochmal versuchen.")
		elif gegner_id == 0 and not ist_host:
			var beim_beitreten := lobby_id == 0
			var war_art := art
			var mp := multiplayer.multiplayer_peer
			print("Netz: Zeitueberschreitung, beim_beitreten=%s art=%s peer=%s status=%s" % [beim_beitreten, art,
				mp.get_class() if mp else "-", str(mp.get_connection_status()) if mp else "-"])
			trennen()
			if war_art == "direkt" or not beim_beitreten:
				_fehler("Keine Verbindung zum Gegner möglich (Zeitüberschreitung). Beide Spiele neu starten und nochmal versuchen.")
			else:
				_fehler("Steam hat beim Beitreten nicht geantwortet (Zeitüberschreitung). Nochmal versuchen.")
	# Ping: alle 0,25 s eine kleine Nachricht mit Zeitstempel, die Gegenseite schickt sie zurueck
	if gegner_id != 0 and jetzt > _ping_ab:
		_ping_ab = jetzt + 0.25
		if ist_host:
			for p in mitspieler:
				if multiplayer.get_peers().has(p):
					_ping.rpc_id(p, Time.get_ticks_usec())
		elif multiplayer.get_peers().has(1):
			_ping.rpc_id(1, Time.get_ticks_usec())

# ---------------------------------------------------------------- Steam-Lobby
## Neue Lobby fuer bis zu vier: oeffentlich (damit die Code-Suche sie findet), Freunde koennen ueber Steam beitreten
func lobby_erstellen() -> void:
	if not steam:
		_fehler(steam_fehler)
		return
	trennen()
	art = "steam"
	ist_host = true
	letzter_fehler = ""
	status = "Duell wird erstellt…"
	_warte_bis = Time.get_ticks_msec() * 0.001 + 20.0
	steam.createLobby(LOBBY_OEFFENTLICH, MAX_SPIELER)
	geaendert.emit()

func _lobby_erstellt(ergebnis: int, id: int) -> void:
	if art != "steam" or not ist_host or lobby_id != 0:
		return
	_warte_bis = 0.0
	if ergebnis != ERGEBNIS_OK:
		trennen()
		_fehler("Steam konnte kein Duell erstellen (Fehler %d). Bitte nochmal versuchen." % ergebnis)
		return
	lobby_id = id
	code = code_neu()
	steam.setLobbyData(id, "spiel", KENNZEICHEN)
	steam.setLobbyData(id, "code", code)
	steam.setLobbyData(id, "name", mein_name)
	steam.setLobbyData(id, "version", str(VERSION))
	steam.setLobbyJoinable(id, true)
	# "Beitreten" in der Steam-Freundesliste
	steam.setRichPresence("connect", "+connect_lobby %d" % id)
	var p = ClassDB.instantiate("SteamMultiplayerPeer")
	_peer_einstellen(p)
	# Einfacher Weg aus der GodotSteam-Anleitung: Host wartet, Gast verbindet sich mit dem Lobby-Besitzer.
	# (host_with_lobby verbindet zusaetzlich von sich aus zu jedem Mitglied, dann bauen beide Seiten
	# gleichzeitig Verbindungen auf und es kann haengen bleiben.)
	var e: int = p.call("create_host", 0)
	if e != OK:
		trennen()
		_fehler("Steam-Verbindung konnte nicht geöffnet werden (Fehler %d)." % e)
		return
	multiplayer.multiplayer_peer = p
	aktiv = true
	status = "Warte auf Gegner…"
	print("Netz: Lobby %d erstellt, Code %s" % [id, code])
	geaendert.emit()

## Geringe Latenz: Nachrichten sofort senden statt sammeln (Nagle aus).
## NoDelay nicht: das wuerde bei Engpaessen Nachrichten verwerfen und gilt nicht fuer zuverlaessige.
func _peer_einstellen(p: Object) -> void:
	p.call("set_no_nagle", true)

## Zufaelliger Code aus 6 gut tippbaren Zeichen
func code_neu() -> String:
	var c := ""
	for i in CODE_LAENGE:
		c += ZEICHEN[randi() % ZEICHEN.length()]
	return c

## Eingabe aufraeumen: Grossbuchstaben, ohne Leerzeichen und Striche
static func code_saeubern(c: String) -> String:
	return c.strip_edges().to_upper().replace(" ", "").replace("-", "")

## Mit Code beitreten: Lobby mit passendem Code und Kennzeichen weltweit suchen. Gibt false bei falscher Eingabe.
func beitreten_code(c: String) -> bool:
	if not steam:
		_fehler(steam_fehler)
		return false
	c = code_saeubern(c)
	if c.length() != CODE_LAENGE:
		_fehler("Der Code hat %d Zeichen." % CODE_LAENGE)
		return false
	for z in c:
		if not (z in ZEICHEN):
			_fehler("Im Code kommen nur Buchstaben und die Ziffern 2–9 vor (kein 0, O, 1 oder I).")
			return false
	trennen()
	art = "steam"
	ist_host = false
	letzter_fehler = ""
	_suche_code = c
	status = "Suche Duell %s…" % c
	_warte_bis = Time.get_ticks_msec() * 0.001 + 15.0
	steam.addRequestLobbyListStringFilter("spiel", KENNZEICHEN, VERGLEICH_GLEICH)
	steam.addRequestLobbyListStringFilter("code", c, VERGLEICH_GLEICH)
	steam.addRequestLobbyListDistanceFilter(DISTANZ_WELTWEIT)
	steam.addRequestLobbyListResultCountFilter(5)
	steam.requestLobbyList()
	geaendert.emit()
	return true

func _lobby_liste(lobbys: Array) -> void:
	if _suche_code == "":
		return
	var c := _suche_code
	_suche_code = ""
	_warte_bis = 0.0
	if lobbys.is_empty():
		trennen()
		_fehler("Kein Duell mit dem Code %s gefunden. Stimmt der Code, und wartet der Gastgeber noch in der Lobby?" % c)
		return
	_lobby_beitreten(int(lobbys[0]))

## Einer bestimmten Lobby beitreten (nach Code-Suche, Einladung oder Startargument)
func _lobby_beitreten(id: int) -> void:
	if not steam or im_duell:
		return
	if lobby_id != id:
		trennen()
	art = "steam"
	ist_host = false
	status = "Trete dem Duell bei…"
	_warte_bis = Time.get_ticks_msec() * 0.001 + 20.0
	steam.joinLobby(id)
	geaendert.emit()

func _lobby_betreten(id: int, _rechte: int, _gesperrt: bool, antwort: int) -> void:
	if art != "steam" or ist_host:
		return # eigene Lobby, dafuer sorgt _lobby_erstellt
	if antwort != BETRETEN_OK:
		trennen()
		_fehler({2: "Dieses Duell gibt es nicht mehr.", 3: "Du darfst diesem Duell nicht beitreten.",
			4: "Das Duell ist schon voll.", 6: "Du bist aus diesem Duell gesperrt.",
			10: "Ein Mitglied hat dich blockiert.", 11: "Du hast ein Mitglied blockiert."}.get(antwort,
			"Beitreten fehlgeschlagen (Steam-Fehler %d)." % antwort))
		return
	var besitzer: int = steam.getLobbyOwner(id)
	if str(steam.getLobbyData(id, "spiel")) != KENNZEICHEN:
		steam.leaveLobby(id)
		trennen()
		_fehler("Das ist keine Lost-Knight-Lobby.")
		return
	lobby_id = id
	code = str(steam.getLobbyData(id, "code"))
	gegner_name = str(steam.getFriendPersonaName(besitzer))
	var p = ClassDB.instantiate("SteamMultiplayerPeer")
	_peer_einstellen(p)
	if besitzer == 0 or besitzer == int(steam.getSteamID()):
		trennen()
		_fehler("Der Gastgeber dieses Duells ist nicht mehr da.")
		return
	print("Netz: Lobby %d betreten, verbinde mit Gastgeber %d" % [id, besitzer])
	var e: int = p.call("create_client", besitzer, 0)
	if e != OK:
		trennen()
		_fehler("Verbindung zum Gastgeber konnte nicht aufgebaut werden (Fehler %d)." % e)
		return
	multiplayer.multiplayer_peer = p
	aktiv = true
	status = "Verbinde mit %s…" % gegner_name
	_warte_bis = Time.get_ticks_msec() * 0.001 + 40.0
	geaendert.emit()

## Steam-Einladung angenommen oder "Beitreten" in der Freundesliste, waehrend das Spiel laeuft
func _einladung_angenommen(id: int, freund: int) -> void:
	if im_duell:
		print("Netz: Einladung ignoriert, Duell laeuft")
		return
	print("Netz: Einladung von ", steam.getFriendPersonaName(freund))
	_lobby_beitreten(id)
	beitritt.emit()

## Steam-Overlay mit der Freundesliste zum Einladen
func einladen() -> void:
	if not steam or lobby_id == 0:
		return
	if not steam.isOverlayEnabled():
		_fehler("Das Steam-Overlay ist nicht aktiv (Spiel nicht über Steam gestartet). Schick deinem Freund einfach den Code.")
	steam.activateGameOverlayInviteDialog(lobby_id)

# ---------------------------------------------------------------- Direktverbindung (ENet)
## Notloesung ohne Steam: auf einem Port warten (Portfreigabe im Router noetig, oder gleiches Netzwerk)
func direkt_hosten(port := PORT) -> void:
	trennen()
	var p := ENetMultiplayerPeer.new()
	var e := p.create_server(port, MAX_SPIELER - 1)
	if e != OK:
		_fehler("Port %d ist schon belegt. Läuft das Spiel ein zweites Mal?" % port)
		return
	multiplayer.multiplayer_peer = p
	art = "direkt"
	ist_host = true
	aktiv = true
	letzter_fehler = ""
	status = "Warte auf Gegner (Port %d)…" % port
	geaendert.emit()

func direkt_beitreten(ip: String, port := PORT) -> void:
	trennen()
	ip = ip.strip_edges()
	if ip == "":
		_fehler("Bitte die IP-Adresse des Gastgebers eingeben.")
		return
	var p := ENetMultiplayerPeer.new()
	var e := p.create_client(ip, port)
	if e != OK:
		_fehler("Ungültige Adresse: %s" % ip)
		return
	multiplayer.multiplayer_peer = p
	art = "direkt"
	ist_host = false
	aktiv = true
	letzter_fehler = ""
	status = "Verbinde mit %s:%d…" % [ip, port]
	_warte_bis = Time.get_ticks_msec() * 0.001 + 12.0
	geaendert.emit()

## Eigene IPv4-Adressen im lokalen Netz (zum Weitersagen beim Direkt-Hosten)
func eigene_ips() -> PackedStringArray:
	var l := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			l.append(a)
	return l

# ---------------------------------------------------------------- Verbindung auf und ab
func _peer_da(id: int) -> void:
	if ist_host:
		if im_duell or mitspieler.size() >= MAX_SPIELER - 1:
			multiplayer.multiplayer_peer.disconnect_peer(id) # voll oder das Spiel laeuft schon
			return
	elif id != 1:
		return # Gaeste reden nur mit dem Host (er leitet alles weiter)
	mitspieler[id] = {"name": "", "figur": "", "version": 0, "revanche": false}
	_kompat()
	_warte_bis = 0.0
	_ping_roh = -1.0
	ping_ms = 0
	status = "Verbunden"
	print("Netz: verbunden mit Peer %d" % id)
	_hallo.rpc_id(id, mein_name, meine_figur, VERSION)
	if ist_host:
		_karte.rpc_id(id, host_karte())
		_liste_senden()
	verbunden.emit(id)
	geaendert.emit()

func _peer_weg(id: int) -> void:
	if mitspieler.has(id):
		_gegner_weg.call_deferred("%s hat das Spiel verlassen." % _name_von(id) if id != 1 else "Der Gastgeber hat das Spiel verlassen.", id)

func _host_weg() -> void:
	_gegner_weg.call_deferred("Die Verbindung zum Gastgeber ist abgebrochen.", 1)

func _verbindung_fehlgeschlagen() -> void:
	_warte_bis = 0.0
	trennen.call_deferred()
	_fehler("Verbindung fehlgeschlagen. Stimmen IP und Port, und wartet der Gastgeber schon?")

func _name_von(id: int) -> String:
	var n := String(mitspieler.get(id, {}).get("name", ""))
	return n if n != "" else "Eine Mitspielerin"

## Alte Felder fuer zwei Spielerinnen (Menue, Tests): die erste andere (beim Gast der Host)
func _kompat() -> void:
	var ids: Array = mitspieler.keys()
	ids.sort()
	if ids.is_empty():
		gegner_id = 0
		gegner_figur = ""
		gegner_name = ""
		gegner_version = 0
		gegner_revanche = false
		return
	var e: Dictionary = mitspieler[ids[0]]
	gegner_id = ids[0]
	gegner_figur = e.figur
	gegner_name = e.name
	gegner_version = e.version
	# Revanche: alle anderen wollen
	gegner_revanche = mitspieler.values().all(func(x: Dictionary) -> bool: return x.revanche)
	var w := 0
	for p in _pings:
		w = maxi(w, int(_pings[p]))
	if ist_host and w > 0:
		ping_ms = w

## Host: allen die Liste der Lobby schicken (mit dem Host selbst)
func _liste_senden() -> void:
	if not ist_host:
		return
	var l := {1: {"name": mein_name, "figur": meine_figur, "version": VERSION, "revanche": ich_revanche}}
	for p in mitspieler:
		l[p] = mitspieler[p].duplicate()
	for p in mitspieler:
		if multiplayer.get_peers().has(p):
			_liste.rpc_id(p, l)

@rpc("authority", "call_remote", "reliable")
func _liste(l: Dictionary) -> void:
	var ich := multiplayer.get_unique_id()
	var neu := {}
	for p in l:
		if int(p) == ich:
			continue
		var e: Dictionary = l[p]
		neu[int(p)] = {"name": String(e.get("name", "")).substr(0, 32), "figur": String(e.get("figur", "")) if SPIELERIN.FIGUREN.has(String(e.get("figur", ""))) else "ritterin",
			"version": int(e.get("version", 0)), "revanche": bool(e.get("revanche", false))}
	mitspieler = neu
	_kompat()
	_status_lobby()
	geaendert.emit()

func _status_lobby() -> void:
	if im_duell:
		return
	var n := mitspieler.size() + 1
	if mitspieler.values().any(func(x: Dictionary) -> bool: return x.version != 0 and x.version != VERSION):
		status = "Jemand hat eine andere Spielfassung – bitte alle die neueste Version nehmen."
	elif ist_host:
		status = "%d von %d in der Lobby" % [n, MAX_SPIELER] if n > 1 else "Warte auf Mitspielerinnen…"
	else:
		status = "Verbunden mit %s – %d von %d in der Lobby" % [String(mitspieler.get(1, {}).get("name", "Gastgeber")), n, MAX_SPIELER]

## Eine andere ist weg. Gast: der Host ist weg, alles beenden. Host: in der Lobby weiter warten,
## im Spiel geht es mit den uebrigen weiter (main.gd spieler_weg); ist keine mehr da, ist das Spiel entschieden.
func _gegner_weg(grund: String, id := 0) -> void:
	if id == 0:
		id = gegner_id
	if not mitspieler.has(id) and not aktiv:
		return
	if not ist_host and id != 1:
		return # eine andere Mitspielerin: das meldet der Host mit der neuen Liste
	mitspieler.erase(id)
	_pings.erase(id)
	_kompat()
	print("Netz: getrennt – ", grund)
	if ist_host and aktiv:
		var m := get_tree().root.get_node_or_null("Main")
		if im_duell and m and m.has_method("spieler_weg"):
			m.spieler_weg(id)
		if mitspieler.is_empty():
			im_duell = false
		_status_lobby()
		if not im_duell and mitspieler.is_empty():
			status = "%s – warte auf Mitspielerinnen…" % grund.trim_suffix(".")
		_liste_senden()
		getrennt.emit(grund)
		geaendert.emit()
		return
	var war_duell := im_duell
	ich_revanche = false
	ping_ms = 0
	im_duell = false
	trennen()
	letzter_fehler = grund
	getrennt.emit(grund)
	var m := get_tree().root.get_node_or_null("Main")
	if war_duell and m and m.has_method("duell_abbrechen"):
		m.duell_abbrechen(grund)
	else:
		fehler.emit(grund)
	geaendert.emit()

## Alles schliessen (Lobby verlassen, Verbindung zu), ohne Fehlermeldung.
## Lief gerade ein Duell, raeumt Main auf (duell_abbrechen).
func trennen() -> void:
	var war_duell := im_duell
	im_duell = false
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if steam:
		if lobby_id != 0:
			steam.leaveLobby(lobby_id)
		steam.clearRichPresence()
	aktiv = false
	ist_host = false
	im_duell = false
	gegner_id = 0
	gegner_figur = ""
	gegner_name = ""
	gegner_version = 0
	ich_revanche = false
	gegner_revanche = false
	mitspieler.clear()
	_pings.clear()
	ping_ms = 0
	lobby_id = 0
	code = ""
	art = ""
	status = ""
	_suche_code = ""
	_warte_bis = 0.0
	geaendert.emit()
	if war_duell:
		var m := get_tree().root.get_node_or_null("Main")
		if m and m.has_method("duell_abbrechen"):
			m.duell_abbrechen("Du hast das Duell verlassen.")

## Duell selbst verlassen (Pausenmenue): wie trennen()
func verlassen() -> void:
	trennen()

func _fehler(text: String) -> void:
	letzter_fehler = text
	status = text
	print("Netz: Fehler – ", text)
	fehler.emit(text)
	geaendert.emit()

# ---------------------------------------------------------------- Lobby: Namen, Figuren, Start
@rpc("any_peer", "call_remote", "reliable")
func _hallo(name_: String, figur: String, version: int) -> void:
	var von := multiplayer.get_remote_sender_id()
	if not mitspieler.has(von):
		return
	var e: Dictionary = mitspieler[von]
	e.name = name_.substr(0, 32)
	e.figur = figur if SPIELERIN.FIGUREN.has(figur) else "ritterin"
	e.version = version
	_kompat()
	_status_lobby()
	if ist_host:
		_liste_senden()
	geaendert.emit()

## Eigene Figur waehlen und den anderen mitteilen (Gast: ueber den Host)
func figur_waehlen(f: String) -> void:
	if not SPIELERIN.FIGUREN.has(f) or im_duell:
		return
	meine_figur = f
	if ist_host:
		_liste_senden()
	elif gegner_id != 0:
		_figur.rpc_id(1, f)
	geaendert.emit()

@rpc("any_peer", "call_remote", "reliable")
func _figur(f: String) -> void:
	var von := multiplayer.get_remote_sender_id()
	if not ist_host or not mitspieler.has(von) or not SPIELERIN.FIGUREN.has(f):
		return
	mitspieler[von].figur = f
	_kompat()
	_liste_senden()
	geaendert.emit()

## Karte waehlen (nur der Host): wird gleich geladen und den Gaesten gemeldet, die sie ebenfalls schon laden
func karte_waehlen(k: String) -> void:
	if not ist_host or im_duell or not KARTEN.daten().has(k):
		return
	karte = k
	var m := _main()
	if m:
		m.karte_waehlen(k)
	for p in mitspieler:
		if multiplayer.get_peers().has(p):
			_karte.rpc_id(p, k)
	geaendert.emit()

## Welche Karte der Host gerade hat (auch wenn sie noch laedt)
func host_karte() -> String:
	var m := _main()
	if m and m.karte_laedt() != "":
		return m.karte_laedt()
	return KARTEN.aktiv

func _main() -> Node:
	return get_tree().root.get_node_or_null("Main")

@rpc("any_peer", "call_remote", "reliable")
func _karte(k: String) -> void:
	if multiplayer.get_remote_sender_id() != 1 or not KARTEN.daten().has(k):
		return
	karte = k
	var m := _main()
	if m:
		m.karte_waehlen(k, false)
	geaendert.emit()

## Revanche nach dem Spiel: alle druecken den Knopf, dann startet der Host sofort ein neues Spiel
func revanche() -> void:
	if gegner_id == 0 or im_duell or ich_revanche:
		return
	ich_revanche = true
	if ist_host:
		_liste_senden()
	else:
		_revanche.rpc_id(1)
	geaendert.emit()
	_revanche_pruefen()

@rpc("any_peer", "call_remote", "reliable")
func _revanche() -> void:
	var von := multiplayer.get_remote_sender_id()
	if not ist_host or not mitspieler.has(von):
		return
	mitspieler[von].revanche = true
	_kompat()
	_liste_senden()
	geaendert.emit()
	_revanche_pruefen()

## Wie viele wollen gerade eine Revanche (mit mir) und wie viele sind es insgesamt
func revanche_stand() -> Vector2i:
	var n := 1 if ich_revanche else 0
	for e in mitspieler.values():
		if e.revanche:
			n += 1
	return Vector2i(n, mitspieler.size() + 1)

func _revanche_pruefen() -> void:
	if ist_host and ich_revanche and gegner_revanche and kann_starten():
		starten()

## Darf der Host jetzt starten? (mindestens eine andere, alle mit Figur und gleicher Fassung)
func kann_starten() -> bool:
	if not ist_host or mitspieler.is_empty() or im_duell:
		return false
	for e in mitspieler.values():
		if e.figur == "" or e.version != VERSION:
			return false
	return true

## Host drueckt Start: bei allen beginnt das Spiel
func starten() -> void:
	if not kann_starten():
		return
	var figuren := {1: meine_figur}
	var namen := {1: mein_name}
	for p in mitspieler:
		figuren[p] = mitspieler[p].figur
		namen[p] = mitspieler[p].name
	_starten.rpc(figuren, namen, host_karte())

@rpc("authority", "call_local", "reliable")
func _starten(figuren: Dictionary, namen: Dictionary, karte_name: String) -> void:
	karte = karte_name
	var ich := multiplayer.get_unique_id()
	meine_figur = String(figuren.get(ich, meine_figur))
	im_duell = true
	ich_revanche = false
	for e in mitspieler.values():
		e.revanche = false
	_kompat()
	status = "Spiel läuft"
	geaendert.emit()
	var m := get_tree().root.get_node_or_null("Main")
	if m and m.has_method("duell_beginnen"):
		m.duell_beginnen(figuren, namen, karte_name)

# ---------------------------------------------------------------- Ping
@rpc("any_peer", "call_remote", "unreliable", 2)
func _ping(t: int) -> void:
	var von := multiplayer.get_remote_sender_id()
	if mitspieler.has(von):
		_pong.rpc_id(von, t)

@rpc("any_peer", "call_remote", "unreliable", 2)
func _pong(t: int) -> void:
	var von := multiplayer.get_remote_sender_id()
	if not mitspieler.has(von):
		return
	var ms := (Time.get_ticks_usec() - t) * 0.001
	if ist_host:
		_pings[von] = ms if not _pings.has(von) else lerpf(_pings[von], ms, 0.15)
		var w := 0.0
		for p in _pings:
			w = maxf(w, _pings[p])
		ping_ms = int(w)
		return
	_ping_roh = ms if _ping_roh < 0.0 else lerpf(_ping_roh, ms, 0.15)
	ping_ms = roundi(_ping_roh)