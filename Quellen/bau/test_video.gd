extends SceneTree
## Video-Test: Figur steht, sprintet im Kreis, geht, bleibt stehen. Kamera folgt seitlich/hinten/vorn.
## Aufruf mit --write-movie ... -- <figur>
var s
var m
var cam: Camera3D
var t := 0.0
var blick := 0.0
var bereit := false
var tasten := {}
var abstand := 3.0
var tief := 0.0 # Option "tief": Kamera auf Knie und Stiefel
var ablauf := "lauf"
var schritte := {}
func einmal(n: String, wann: float) -> bool:
	if t >= wann and not schritte.has(n):
		schritte[n] = true
		return true
	return false
## Ablauf "fall": stehen, 6 m hoch versetzen und fallen, drei Hiebe, Spezialangriff, stehen
func _fall(delta: float) -> bool:
	if einmal("hoch", 1.0):
		s._versetzen(s.global_position + Vector3.UP * 6.0)
	if einmal("h1", 3.2): s.angreifen()
	if einmal("h2", 3.9): s.angreifen()
	if einmal("h3", 4.6): s.angreifen()
	if einmal("e", 6.2): s.besondere_attacke()
	var vor: Vector3 = s.modell.global_basis.z
	vor.y = 0
	blick = lerp_angle(blick, atan2(vor.x, vor.z), 1.0 - exp(-3.0 * delta))
	var r := Vector3(sin(blick), 0, cos(blick)).rotated(Vector3.UP, deg_to_rad(-60.0))
	var h := hueften()
	cam.global_position = h + r * abstand + Vector3.UP * (0.1 - tief)
	cam.look_at(h + Vector3.DOWN * (0.15 + tief), Vector3.UP)
	if t > 9.0:
		print("T: fertig fall ", s.global_position)
		return true
	return false
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func taste(k: Key, an: bool) -> void:
	if tasten.get(k, false) == an:
		return
	tasten[k] = an
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)
func hueften() -> Vector3:
	var b: int = s.skelett.find_bone("hips")
	return (s.skelett.global_transform * s.skelett.get_bone_global_pose(b)).origin
func _process(delta: float) -> bool:
	if not bereit:
		return false
	t += delta
	if ablauf == "fall":
		return _fall(delta)
	# Ablauf: 0-1.2 stehen, 1.2-6.2 sprinten (Kreis), 6.2-7.6 gehen, 7.6-9.5 stehen
	var sprint := t > 1.2 and t < 6.2
	var geh := t > 1.2 and t < 7.6
	taste(KEY_W, geh)
	taste(KEY_SHIFT, sprint)
	if geh:
		s.kamera_yaw += delta * 0.9
	var v := Vector3(s.velocity.x, 0, s.velocity.z)
	var vor: Vector3 = s.modell.global_basis.z
	vor.y = 0
	var ziel := atan2(vor.x, vor.z)
	blick = lerp_angle(blick, ziel, 1.0 - exp(-6.0 * delta))
	# Kamerawinkel relativ zur Blickrichtung: seitlich -> hinten-seitlich -> vorn-seitlich
	var w := -90.0
	if t > 3.0: w = 180.0
	if t > 4.6: w = -30.0
	if t > 7.6: w = -90.0
	var r := Vector3(sin(blick), 0, cos(blick)).rotated(Vector3.UP, deg_to_rad(w))
	var h := hueften()
	cam.global_position = h + r * abstand + Vector3.UP * (0.1 - tief)
	cam.look_at(h + Vector3.DOWN * (0.15 + tief), Vector3.UP)
	if t > 9.5:
		print("T: fertig ", s.global_position, " v ", v.length())
		return true
	return false
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var S = load("res://spielerin.gd")
	S.figur = args[0] if args.size() > 0 else "daemon"
	if "fall" in args:
		ablauf = "fall"
	if "tief" in args:
		tief = 0.5
	load("res://karten.gd").fest = "ruinen" # Tests laufen auf der ersten Karte
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	m.menue._los()
	await warte(1.0)
	s = m.get_node("Spielerin")
	if m.puppe:
		m.puppe.global_position += Vector3(40, 0, 40)
		m.puppe.set_physics_process(false)
	m.hud.visible = false
	if "klar" in args:
		# fuer die Rock-Pruefung: Umhang, Schild und Schwert ausblenden, Kamera naeher
		abstand = 1.8 if tief == 0.0 else 1.4
		for n in s.modell.find_children("*", "MeshInstance3D", true, false):
			if n.name.begins_with("Umhang") or n.name.begins_with("Schild") or n.name.begins_with("Schwert") or n.name.begins_with("Mantel"):
				n.visible = false
		print("T: Netze ", s.modell.find_children("*", "MeshInstance3D", true, false).map(func(x): return x.name))
	# freie Flaeche hoch ueber der Karte, damit sie beim Sprinten nirgends herunterfaellt
	var boden := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300, 1, 300)
	form.shape = box
	boden.add_child(form)
	var sicht := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.40, 0.37)
	mat.uv1_triplanar = true
	pm.material = mat
	sicht.mesh = pm
	sicht.position.y = 0.5
	boden.add_child(sicht)
	root.add_child(boden)
	boden.global_position = Vector3(0, 79.5, 0)
	s._versetzen(Vector3(0, 80.2, 0))
	await warte(1.0)
	cam = Camera3D.new()
	cam.fov = 34.0
	root.add_child(cam)
	cam.make_current()
	var vor: Vector3 = s.modell.global_basis.z
	blick = atan2(vor.x, vor.z)
	print("T: start ", s.art, " pos ", s.global_position)
	bereit = true