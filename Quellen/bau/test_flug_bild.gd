extends SceneTree
## Bilder Flug und Laufen einer Figur (GPU): Ärmel/Umhang im Stand, beim Rennen, Abheben, Flug von der Seite, von hinten
## und von vorn, Gleiten, Spannen im Flug. Aufruf über flug_bild.sh -> /tmp/opencode/flug_bild/ (Argumente: Ordner, Figur)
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

func taste(k: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)

func bild(name: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [ordner, f, nr, name], 0.88)
	print("T: bild ", f, "_", nr, "_", name, " fliegt ", s.fliegt, " Hoehe ", snappedf(s.global_position.y, 0.1))
	nr += 1

## Kamera um sie herum: Winkel 0 = vor ihr, PI/2 = links von ihr (ihre linke Seite), PI = hinter ihr
func um(winkel: float, abstand: float, hoehe: float, ziel_hoehe := 1.1) -> void:
	cam.make_current()
	m.hud.visible = false
	var vor: Vector3 = s.modell.global_basis.z.normalized()
	var z: Vector3 = s.modell.global_position + Vector3.UP * ziel_hoehe
	var r := vor.rotated(Vector3.UP, winkel)
	cam.global_position = z + r * abstand + Vector3.UP * hoehe
	cam.look_at(z, Vector3.UP)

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
	cam.fov = 45.0
	root.add_child(cam)
	m.menue._los()
	await warte(1.2)
	s = m.get_node("Spielerin")
	m.puppe.set_physics_process(false)
	m.puppe.global_position = Vector3(30, -0.09, 20)
	s._versetzen(Vector3(8, 0.05, 58))
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.05
	await warte(1.5)
	um(0.5, 3.2, 0.2)
	await bild("stand_vorn")
	um(PI * 0.5, 3.0, 0.2)
	await bild("stand_seite")
	# Rennen (Shift + W): Aermel wehen nach hinten
	taste(KEY_SHIFT, true)
	taste(KEY_W, true)
	await warte(1.3)
	um(PI * 0.55, 3.6, 0.3)
	await bild("rennen_seite")
	taste(KEY_W, false)
	taste(KEY_SHIFT, false)
	await warte(0.6)
	# Abheben und fliegen (Leertaste halten), dabei vorwaerts
	taste(KEY_SPACE, true)
	await warte(0.6)
	um(0.6, 3.6, 0.4)
	await bild("abheben")
	taste(KEY_W, true)
	await warte(1.4)
	um(PI * 0.5, 4.0, 0.3)
	await bild("flug_seite")
	await warte(0.4)
	um(PI * 0.85, 4.2, 1.0)
	await bild("flug_hinten")
	await warte(0.4)
	um(0.25, 4.2, 0.5)
	await bild("flug_vorn")
	taste(KEY_W, false)
	await warte(0.9)
	um(PI * 0.6, 4.0, 0.6)
	await bild("schweben")
	# Spannen im Flug
	s.bogen.maus_pruefen = false
	s.bogen.spannen(true)
	await warte(0.8)
	um(PI * 0.35, 3.6, 0.3)
	await bild("flug_spannen")
	s.bogen.spannen(false)
	taste(KEY_SPACE, false)
	await warte(1.2)
	um(0.5, 3.6, 0.3)
	await bild("gelandet")
	print("T: bilder fertig")
	quit()