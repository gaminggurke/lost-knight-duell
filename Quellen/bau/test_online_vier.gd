extends SceneTree
## Online-Test mit vier (headless, Host + 3 Gaeste ueber 127.0.0.1): alle in einer Lobby, Host startet.
## Runde 1: Host besiegt a (Pfeil), b besiegt c, b besiegt den Host -> b gewinnt die Runde.
## a schaut danach zu. Geprueft: Figuren, Startpunkte, Kills, Rundensiege, Zuschauen, Rangliste, bei allen gleich.
## Aufruf: bash Quellen/bau/online4.sh
var m
var netz
var rolle := "host"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func kopie(name_: String):
	for p in m.gegnerinnen:
		if m.sync.name_von(p) == name_:
			return m.gegnerinnen[p]
	return null

func stand(t: String) -> void:
	var s = m.get_node("Spielerin")
	var y = m.sync
	var k := {}
	var w := {}
	for p in y.spieler:
		k[y.name_von(p)] = y.kills.get(p, 0)
		w[y.name_von(p)] = y.siege.get(p, 0)
	var leb := []
	for p in m.gegnerinnen:
		leb.append("%s:%d" % [y.name_von(p), m.gegnerinnen[p].leben])
	print("T: %s %s Runde %d laeuft %s ich %s Leben %d Kopien %s Kills %s Siege %s zuschauen %s (%s) hud '%s'" % [rolle, t, y.runde, y.runde_laeuft, s.global_position.snapped(Vector3.ONE * 0.1), s.leben, leb, k, w, m.zuschauen,
		y.name_von(y.peer_von(m.zuschau_ziel)) if m.zuschau_ziel else "-", m.hud.zuschauen_text])

func schiessen(auf: String) -> void:
	var s = m.get_node("Spielerin")
	var g = kopie(auf)
	if g == null:
		print("T: %s FEHLER keine Kopie von %s" % [rolle, auf])
		return
	g.schutz = 0.0
	print("T: %s schiesst auf %s: %s" % [rolle, auf, g.treffer(s.global_position, 1000, 0.0, false, "eis", g.global_position + Vector3.UP * 1.2)])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	rolle = args[0] if args.size() > 0 else "host"
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(2.0)
	m = root.get_node("Main")
	netz = root.get_node("Netz")
	netz.mein_name = rolle
	if rolle == "host":
		netz.direkt_hosten()
		var t0 := Time.get_ticks_msec()
		while netz.mitspieler.size() < 3 or netz.mitspieler.values().any(func(e): return e.name == ""):
			await process_frame
			if Time.get_ticks_msec() - t0 > 40000:
				print("T: host FEHLER nur %d Gaeste" % netz.mitspieler.size())
				quit()
				return
		print("T: host Lobby: %s kann_starten %s status '%s'" % [netz.mitspieler.values().map(func(e): return e.name + "/" + e.figur), netz.kann_starten(), netz.status])
		await warte(2.0)
		netz.starten()
	else:
		await warte(1.0 + {"a": 0.0, "b": 0.4, "c": 0.8}[rolle])
		netz.figur_waehlen({"a": "frost", "b": "daemon", "c": "flamme"}[rolle])
		netz.direkt_beitreten("127.0.0.1")
	var t1 := Time.get_ticks_msec()
	while not (m.online and m.sync.runde >= 1):
		await process_frame
		if Time.get_ticks_msec() - t1 > 60000:
			print("T: %s FEHLER kein Spiel" % rolle)
			quit()
			return
	await warte(3.0)
	stand("start")
	if rolle == "host":
		schiessen("a")
	await warte(3.0)
	stand("nach a")
	if rolle == "b":
		schiessen("c")
	await warte(3.0)
	stand("nach c")
	if rolle == "b":
		schiessen("host")
	await warte(2.0)
	stand("rundenende")
	await warte(5.0)
	stand("runde 2")
	print("T: %s Rangliste %s" % [rolle, m.sync.rangliste().map(func(e): return "%s k%d s%d" % [m.sync.name_von(e.peer), e.kills, e.siege])])
	if rolle == "c":
		netz.trennen() # c verlaesst das Spiel mitten in Runde 2
	await warte(3.0)
	if rolle != "c":
		stand("ohne c")
	quit()
