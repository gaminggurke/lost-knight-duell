extends SceneTree
## Nahaufnahmen bestimmter Stellen (Koordinaten wie in Blender: x, y, z mit z oben, Figur schaut nach -y).
## Aufruf: ... -s ../Quellen/bau/test_nah.gd -- <figur> <ordner> <liste.txt> [ult] [alles]  (alles: Umhang und Schild sichtbar lassen)
## liste.txt: je Zeile  name x y z rx ry rz abstand   (r = Blickrichtung von der Stelle zur Kamera)
var s
var cam: Camera3D
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func b2g(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)
func run() -> void:
	var args := OS.get_cmdline_user_args()
	load("res://spielerin.gd").figur = args[0]
	var ordner: String = args[1]
	var zeilen := FileAccess.get_file_as_string(args[2]).split("\n", false)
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
		if (n.name.begins_with("Umhang") or n.name.begins_with("Schild")) and not "alles" in args:
			n.visible = false
	if "ult" in args:
		s.ult_ladung = s.ULT_ORBS
		s.steuerbar = true
		s.ulti()
		await warte(3.0)
	s.set_physics_process(false)
	# Ruhelage, damit die Blender-Koordinaten passen
	var baum = s.get("baum")
	if baum: baum.active = false
	for b in s.skelett.get_bone_count():
		s.skelett.set_bone_pose(b, s.skelett.get_bone_rest(b))
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.02
	root.add_child(cam)
	cam.make_current()
	await warte(0.5)
	var gt: Transform3D = s.skelett.global_transform
	for z in zeilen:
		var t := z.split(" ", false)
		if t.size() < 8: continue
		var p := gt * b2g(Vector3(float(t[1]), float(t[2]), float(t[3])))
		var r := (gt.basis * b2g(Vector3(float(t[4]), float(t[5]), float(t[6])))).normalized()
		cam.global_position = p + r * float(t[7])
		cam.look_at(p, Vector3.UP if absf(r.y) < 0.95 else Vector3.FORWARD)
		await warte(0.15)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [ordner, t[0]], 0.92)
	print("T: nah fertig ", zeilen.size())
	quit()