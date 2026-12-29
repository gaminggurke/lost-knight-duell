extends SceneTree
## Fotos einer Figur von allen Seiten (Ganzkoerper, Huefte/Beine nah, Oberkoerper nah), auch in der Ult.
## Aufruf: ... -s ../Quellen/bau/test_fotos.gd -- <figur> <ordner> [ult]
var s
var cam: Camera3D
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func knochen(n: String) -> Vector3:
	var b: int = s.skelett.find_bone(n)
	return (s.skelett.global_transform * s.skelett.get_bone_global_pose(b)).origin
func foto(ziel: Vector3, winkel: float, r: float, hoehe: float, name: String, ordner: String) -> void:
	var vor: Vector3 = s.modell.global_basis.z
	vor.y = 0
	vor = vor.normalized().rotated(Vector3.UP, deg_to_rad(winkel))
	cam.global_position = ziel + vor * r + Vector3.UP * hoehe
	cam.look_at(ziel, Vector3.UP)
	await warte(0.12)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [ordner, name], 0.9)
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var S = load("res://spielerin.gd")
	S.figur = args[0]
	var ordner: String = args[1]
	load("res://karten.gd").fest = "ruinen" # Tests laufen auf der ersten Karte
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	var m := root.get_node("Main")
	m.menue._los()
	await warte(1.0)
	s = m.get_node("Spielerin")
	if m.puppe:
		m.puppe.global_position += Vector3(40, 0, 40)
		m.puppe.set_physics_process(false)
	m.hud.visible = false
	var boden := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	form.shape = box
	boden.add_child(form)
	root.add_child(boden)
	boden.global_position = Vector3(0, 79.5, 0)
	s._versetzen(Vector3(0, 80.2, 0))
	await warte(1.5)
	for n in s.modell.find_children("*", "MeshInstance3D", true, false):
		if n.name.begins_with("Umhang") or n.name.begins_with("Schild"):
			n.visible = false
	if "ult" in args:
		s.ult_ladung = s.ULT_ORBS
		s.steuerbar = true
		s.ulti()
		await warte(3.0)
	cam = Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	cam.make_current()
	s.set_physics_process(false)
	await warte(0.3)
	var hu := knochen("hips")
	var br := knochen("chest")
	var kn := (knochen("shinL") + knochen("shinR")) * 0.5
	var i := 0
	for w in range(0, 360, 30):
		await foto(hu + Vector3.UP * 0.05, w, 2.6, 0.1, "g%02d" % i, ordner)
		await foto(hu + Vector3.DOWN * 0.12, w, 1.05, 0.0, "h%02d" % i, ordner)
		await foto(br, w, 1.0, 0.05, "o%02d" % i, ordner)
		await foto(kn + Vector3.UP * 0.1, w, 1.0, 0.0, "k%02d" % i, ordner)
		i += 1
	await foto(hu + Vector3.DOWN * 0.15, 180.0, 0.9, -0.5, "unten_h", ordner)
	await foto(hu + Vector3.DOWN * 0.15, 0.0, 0.9, -0.5, "unten_v", ordner)
	print("T: fotos fertig ", s.art)
	quit()