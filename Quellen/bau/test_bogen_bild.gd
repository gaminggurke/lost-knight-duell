extends SceneTree
## Bilder der Bogenschuetzinnen (GPU): Stand, Spannen (seitlich, vorn, hinten), Zielen mit Fadenkreuz (Spielkamera),
## Pfeil im Flug, Dash mit Nachbildern. Aufruf ueber bogen_bild.sh -> /tmp/opencode/bogen_bild/
var m
var s
var cam: Camera3D
var ordner := ""

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func knochen(n: String) -> Vector3:
	var b: int = s.skelett.find_bone(n)
	return (s.skelett.global_transform * s.skelett.get_bone_global_pose(b)).origin

func bild(name: String) -> void:
	await warte(0.1)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [ordner, name], 0.88)
	print("T: bild ", name)

func seite(winkel: float, r: float, hoehe: float, name: String, ziel := Vector3.INF) -> void:
	cam.make_current()
	m.hud.visible = false
	var z: Vector3 = knochen("chest") if ziel == Vector3.INF else ziel
	var vor: Vector3 = -s.kamera.global_basis.z
	vor.y = 0
	vor = vor.normalized().rotated(Vector3.UP, deg_to_rad(winkel))
	cam.global_position = z + vor * r + Vector3.UP * hoehe
	cam.look_at(z, Vector3.UP)
	await bild(name)

func spiel(name: String) -> void:
	s.kamera.make_current()
	m.hud.visible = true
	await bild(name)

func figur(f: String) -> void:
	var K = load("res://karten.gd")
	s = m.get_node("Spielerin")
	if s.art != f:
		m._figur_wechseln(f)
		await warte(1.5)
	m.menue._los()
	await warte(1.2)
	s = m.get_node("Spielerin")
	var p = m.puppe
	p.set_physics_process(false)
	p.schutz = 0.0 # Startschutz liefe ohne Physik nie ab
	var start: Vector3 = K.k().start
	s._versetzen(start)
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.12
	p.global_position = start + Vector3(0, 0, -9)
	p.modell.rotation.y = 0.0
	s.bogen.maus_pruefen = false
	s.bogen.ziel_von_aussen = true
	s.bogen.ziel = p.global_position + Vector3.UP * 1.2 # Brust des Gegners
	await warte(1.0)
	await seite(90.0, 2.6, 0.0, f + "_1_stand_seite")
	await seite(180.0, 2.8, 0.2, f + "_2_stand_vorn")
	s.bogen.spannen(true)
	await warte(0.9)
	var ms: Dictionary = s.bogen.mess
	print("T: %s voll gespannt: spann %.2f halt %.2f, Zughand %.3f m vom Anker, Bogenhand %.3f m vom Griff" % [f, s.bogen.spann, s.bogen.halt, ms.hr.distance_to(ms.anker), ms.hl.distance_to(ms.griff)])
	await seite(90.0, 2.4, 0.1, f + "_3_spannen_rechts")
	await seite(-90.0, 2.4, 0.1, f + "_4_spannen_links")
	await seite(180.0, 2.6, 0.2, f + "_5_spannen_vorn")
	await seite(25.0, 2.2, 0.35, f + "_6_spannen_hinten")
	s.bogen.zielt = true
	await warte(0.6)
	await spiel(f + "_7_zielen_spiel")
	s.bogen.spannen(false)
	await warte(0.06)
	await spiel(f + "_8_schuss_spiel")
	s.bogen.zielt = false
	await warte(0.8)
	await spiel(f + "_9_treffer_spiel")
	print("T: %s Schuss auf den Gegner: Leben %d" % [f, p.leben])
	# Dash nach rechts (seitlich), Bild mitten im Dash
	s.spezial_pause = 0.0
	s.dash_nr = 0
	s.kamera_yaw = 0.0
	s._dash_start(Vector3.RIGHT)
	await warte(0.12)
	cam.make_current()
	m.hud.visible = false
	cam.global_position = s.global_position + Vector3(0, 1.4, 5.5)
	cam.look_at(s.global_position + Vector3(-1.5, 1.0, 0), Vector3.UP)
	await bild(f + "_10_dash")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	var S = load("res://spielerin.gd")
	S.figur = "frost"
	S.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.fov = 45.0
	root.add_child(cam)
	await figur("frost")
	await figur("flamme")
	print("T: bilder fertig")
	quit()