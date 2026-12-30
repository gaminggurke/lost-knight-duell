extends SceneTree
## Bilder vom Spiel mit vier (bash Quellen/bau/vier_bild.sh): "a" wird gerendert, host/b/c laufen headless.
## Lobby, Spielbeginn (Leisten), a wird besiegt und schaut zu, b gewinnt drei Runden, Rangliste am Ende.
var m
var netz
var rolle := "host"
var ordner := "/tmp/opencode/vier_bild"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(n: String) -> void:
	if rolle != "a":
		return
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [ordner, n], 0.88)
	print("T: bild ", n)

func kopie(name_: String):
	for p in m.gegnerinnen:
		if m.sync.name_von(p) == name_:
			return m.gegnerinnen[p]
	return null

func schiessen(auf: String) -> void:
	var s = m.get_node("Spielerin")
	var g = kopie(auf)
	if g == null or not g.lebt():
		return
	g.schutz = 0.0
	g.treffer(s.global_position, 1000, 0.0, false, "", g.global_position + Vector3.UP * 1.2)

func runde_abwarten(nr: int) -> void:
	while not (m.online and m.sync.runde >= nr and m.sync.runde_laeuft):
		await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	rolle = args[0] if args.size() > 0 else "host"
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	netz = root.get_node("Netz")
	netz.mein_name = {"host": "Lena", "a": "Du", "b": "Mira", "c": "Tom"}[rolle]
	if rolle == "host":
		netz.direkt_hosten()
		while netz.mitspieler.size() < 3 or netz.mitspieler.values().any(func(e): return e.name == ""):
			await process_frame
		await warte(5.0)
		netz.starten()
	else:
		await warte({"a": 0.5, "b": 1.0, "c": 1.5}[rolle])
		netz.figur_waehlen({"a": "frost", "b": "daemon", "c": "flamme"}[rolle])
		netz.direkt_beitreten("127.0.0.1")
		if rolle == "a":
			await warte(3.5)
			m.menue.lobby_zeigen()
			await warte(1.0)
			await bild("0_lobby")
	await runde_abwarten(1)
	await warte(3.5)
	await bild("1_start")
	if rolle == "host":
		schiessen("Du")
	await warte(4.0)
	await bild("2_zuschauen")
	if rolle == "a":
		Input.parse_input_event(_klick())
	await warte(1.5)
	await bild("3_zuschauen_naechste")
	if rolle == "b":
		schiessen("Tom")
		await warte(1.0)
		schiessen("Lena")
	await warte(1.5)
	await bild("4_runde_vorbei")
	for nr in [2, 3]:
		await runde_abwarten(nr)
		await warte(3.0)
		if rolle == "c":
			schiessen("Du")
		if rolle == "b":
			await warte(0.5)
			schiessen("Tom")
			await warte(0.5)
			schiessen("Lena")
	await warte(9.0)
	await bild("5_rangliste")
	await warte(1.0)
	quit()

func _klick() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(640, 360)
	return e
