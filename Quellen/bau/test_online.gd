extends SceneTree
## Online-Test (headless, zwei Instanzen ueber 127.0.0.1): Host waehlt Whitechapel in der Lobby, Gast bekommt sie,
## Host startet, beide pruefen Karte, Startpunkte und Rundenbeginn.
## Aufruf: bash Quellen/bau/online.sh
var m
var netz
var rolle := "host"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func zeige(t: String) -> void:
	var K = load("res://karten.gd")
	var s = m.get_node("Spielerin")
	var g = m.get_node_or_null("Gegnerin")
	print("T: %s %s aktiv %s laedt '%s' netz.karte '%s' Spielerin %s Gegnerin %s Runde %s online %s" % [rolle, t, K.aktiv, m.karte_laedt(), netz.karte, s.global_position,
		g.global_position if g else Vector3.ZERO, m.sync.runde if m.sync else -1, m.online])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	rolle = args[0] if args.size() > 0 else "host"
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(2.0)
	m = root.get_node("Main")
	netz = root.get_node("Netz")
	if rolle == "host":
		netz.direkt_hosten()
		await warte(0.5)
		netz.karte_waehlen("whitechapel")
		var t0 := Time.get_ticks_msec()
		while netz.gegner_id == 0 or netz.gegner_figur == "":
			await process_frame
			if Time.get_ticks_msec() - t0 > 40000:
				print("T: host FEHLER kein Gast")
				quit()
				return
		zeige("gast da")
		await warte(3.0)
		zeige("vor start")
		netz.starten()
		await warte(10.0)
		zeige("im duell")
		await warte(4.0)
		zeige("ende")
	else:
		await warte(1.5)
		netz.direkt_beitreten("127.0.0.1")
		await warte(1.0)
		zeige("verbunden")
		await warte(1.5)
		zeige("lobby")
		await warte(10.0)
		zeige("im duell")
		await warte(4.0)
		zeige("ende")
	var c := ConfigFile.new()
	c.load("user://einstellungen.cfg")
	print("T: %s gespeicherte Karte %s" % [rolle, c.get_value("spiel", "karte", "-")])
	quit()