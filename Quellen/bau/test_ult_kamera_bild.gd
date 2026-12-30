extends SceneTree
## Goldpfeil durch die Spielkamera: Bilder zu festen Zeitpunkten der Ult (Kameraschwenk beim Aufladen).
## Aufruf ueber ult_kamera_bild.sh <figur> -> /tmp/opencode/ult_kamera/<figur>/
var m
var s
var ordner := ""
var f := "frost"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	f = args[1] if args.size() > 1 else "frost"
	var S = load("res://spielerin.gd")
	S.figur = f
	S.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	m.menue._los()
	await warte(0.2)
	s = m.get_node("Spielerin")
	var p = m.puppe
	p.set_physics_process(false)
	p._versetzen(Vector3(8, -0.09, 41))
	s._versetzen(Vector3(8, 0.05, 55))
	var d: Vector3 = Vector3(8, 0, 41) - Vector3(8, 0, 55)
	s.kamera_yaw = atan2(-d.x, -d.z)
	s.kamera_pitch = -0.06
	await warte(1.5)
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	if args.size() > 2 and args[2] == "winkel":
		# Probe: bei 2,0 s anhalten und freie Kamera um sie herum (0 = vor ihr, 90 = ihre linke Seite, 180 = hinter ihr)
		while s.ult_zeit < 2.0:
			await process_frame
		Engine.time_scale = 0.0
		var cam := Camera3D.new()
		cam.fov = 50.0
		root.add_child(cam)
		cam.make_current()
		for w in [40, 60, 75, 90, 110, 135]:
			var vor: Vector3 = s.modell.global_basis.z.normalized()
			var z: Vector3 = s.modell.global_position + Vector3.UP * 1.25
			cam.global_position = z + vor.rotated(Vector3.UP, deg_to_rad(w)) * 2.4 + Vector3.UP * 0.2
			cam.look_at(z, Vector3.UP)
			await process_frame
			await process_frame
			root.get_texture().get_image().save_jpg("%s/%s_w%d.jpg" % [ordner, f, w], 0.88)
			print("T: winkel ", w)
		quit()
		return
	var zeiten := [0.4, 0.9, 1.2, 1.4, 1.7, 2.0, 2.3, 2.5, 2.7, 3.0]
	var i := 0
	var n := 0
	while i < zeiten.size() and n < 2000:
		await process_frame
		n += 1
		if s.ult_zeit >= zeiten[i]:
			root.get_texture().get_image().save_jpg("%s/%s_%d_t%.1f.jpg" % [ordner, f, i, zeiten[i]], 0.88)
			print("T: bild %d bei %.2f s, Schwenk %.2f, zielt %s" % [i, s.ult_zeit, s.ult_seite, s.bogen_ult.zielt_jetzt()])
			i += 1
	print("T: bilder fertig")
	quit()