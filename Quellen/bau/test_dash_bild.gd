extends SceneTree
## Bilder der Dashes (alle fuenf Arten, je drei Zeitpunkte) und der Goldpfeil-Haltung (GPU).
## Aufruf über dash_bild.sh -> /tmp/opencode/dash_bild/ (Argumente: Ordner, Figur)
var m
var s
var cam: Camera3D
var ordner := ""
var f := "flamme"
var nr := 0

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(name: String) -> void:
	await process_frame
	root.get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [ordner, f, nr, name], 0.88)
	print("T: bild ", f, "_", nr, "_", name)
	nr += 1

## Feste Kamera seitlich der Strasse, schaut auf den Punkt z
func kamera(z: Vector3, von: Vector3) -> void:
	cam.make_current()
	m.hud.visible = false
	cam.global_position = von
	cam.look_at(z, Vector3.UP)

func bis_dash(t: float) -> void:
	var n := 0
	while s.dash_zeit > 0.0 and s.dash_zeit < t and n < 600:
		await process_frame
		n += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	f = args[1] if args.size() > 1 else "flamme"
	var S = load("res://spielerin.gd")
	S.figur = f
	S.gegner_figur = "ritterin"
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.fov = 50.0
	root.add_child(cam)
	m.menue._los()
	await warte(1.2)
	s = m.get_node("Spielerin")
	m.puppe.set_physics_process(false)
	m.puppe.global_position = Vector3(30, -0.09, 20)
	var start := Vector3(8, 0.05, 50)
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.05
	var vor := Vector3(0, 0, -1)
	var links := Vector3(-1, 0, 0)
	for art in [["zurueck", -vor], ["links", links], ["rechts", -links], ["vor", vor], ["salto", -vor]]:
		s._versetzen(start)
		s.modell.rotation.y = PI # schaut die Strasse hinunter (-z)
		s.dash_nr = 2 if art[0] == "salto" else 0
		s.dash_fenster = 3.0
		s.spezial_pause = 0.0
		await warte(0.8)
		var mitte: Vector3 = start + art[1] * 2.75 + Vector3.UP * 1.0
		var cx := 10.5 if art[0] == "links" else 5.5 # auf der Strasse bleiben (Haeuser bei etwa x = 3 und 13)
		kamera(mitte, Vector3(cx, mitte.y + 0.5, mitte.z + 6.0))
		s._dash_start(art[1])
		for t in [0.06, 0.12, 0.19]:
			await bis_dash(t)
			await bild("%s_%d" % [art[0], int(t * 100)])
		await warte(0.5)
	# Goldpfeil-Haltung (Schweben)
	s._versetzen(start)
	s.modell.rotation.y = PI
	await warte(0.5)
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	var z: Vector3 = start + Vector3.UP * 1.3
	kamera(z, Vector3(11.0, z.y + 0.3, z.z - 2.5))
	var n := 0
	while s.ult_zeit > 0.0 and s.ult_zeit < 1.2 and n < 2000:
		await process_frame
		n += 1
	await bild("q_schweben")
	while s.ult_zeit > 0.0 and s.ult_zeit < 2.9 and n < 4000:
		await process_frame
		n += 1
	await bild("q_zielen")
	print("T: bilder fertig")
	quit()