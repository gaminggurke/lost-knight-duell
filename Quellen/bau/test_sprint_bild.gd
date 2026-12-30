extends SceneTree
## Nahbilder beim Sprinten (Rock weht hoch, Po): Aufruf ueber sprint_bild.sh -> /tmp/opencode/sprint_bild/ (Argumente: Ordner, Figur)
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

func bild(name: String, winkel: float, abstand: float, hoehe: float, ziel_hoehe: float) -> void:
	cam.make_current()
	m.hud.visible = false
	var vor: Vector3 = s.modell.global_basis.z.normalized()
	var z: Vector3 = s.modell.global_position + Vector3.UP * ziel_hoehe
	cam.global_position = z + vor.rotated(Vector3.UP, winkel) * abstand + Vector3.UP * hoehe
	cam.look_at(z, Vector3.UP)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [ordner, f, nr, name], 0.9)
	print("T: bild %s_%d_%s rock_hoch %.2f" % [f, nr, name, s.rock_hoch])
	nr += 1

func lauf(start: Vector3) -> void:
	taste(KEY_W, false)
	taste(KEY_SHIFT, false)
	await warte(0.3)
	s._versetzen(start)
	s.kamera_yaw = 0.0
	await warte(0.8)
	taste(KEY_SHIFT, true)
	taste(KEY_W, true)
	await warte(1.0)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	f = args[1] if args.size() > 1 else "flamme"
	var S = load("res://spielerin.gd")
	S.figur = f
	S.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 40.0
	root.add_child(cam)
	m.menue._los()
	await warte(0.2)
	s = m.get_node("Spielerin")
	m.puppe.set_physics_process(false)
	m.puppe.global_position = Vector3(30, -0.09, 20)
	s.kamera_pitch = -0.05
	await lauf(Vector3(8, 0.05, 60))
	await bild("hinten", PI, 1.9, 0.0, 0.85)
	await warte(0.25)
	await bild("hinten_tief", PI, 1.7, -0.45, 0.85)
	await warte(0.25)
	await bild("schraeg_hinten", PI * 0.78, 1.9, 0.05, 0.85)
	await lauf(Vector3(8, 0.05, 60))
	await bild("seite", PI * 0.5, 2.0, 0.0, 0.85)
	await warte(0.2)
	await bild("hinten_oben", PI, 2.2, 0.9, 0.85)
	await warte(0.2)
	await bild("schraeg_andere", -PI * 0.75, 1.9, 0.0, 0.85)
	taste(KEY_W, false)
	taste(KEY_SHIFT, false)
	await warte(1.2)
	await bild("stand_hinten", PI, 1.9, 0.0, 0.85)
	print("T: bilder fertig")
	quit()