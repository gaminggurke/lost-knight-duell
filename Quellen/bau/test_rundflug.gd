extends SceneTree
## Rundflug-Video durch eine Karte (GPU, --write-movie): Kamera gleitet auf einer weichen Bahn durch die Strassen.
## Aufruf: bash Quellen/bau/rundflug.sh [karte] [name]
var m
var cam: Camera3D
const BAHN := {
	"whitechapel": [
		[Vector3(8, 1.7, 73), Vector3(8, 1.8, 60)], [Vector3(8, 1.8, 62), Vector3(8.5, 2.0, 50)],
		[Vector3(8.2, 1.9, 51), Vector3(11, 2.0, 47.3)], [Vector3(9.5, 2.0, 47.2), Vector3(20, 2.0, 47)],
		[Vector3(14, 2.0, 47), Vector3(24, 2.0, 47)], [Vector3(19.5, 2.1, 47), Vector3(26, 2.2, 47)],
		[Vector3(24, 2.4, 46), Vector3(26, 2.6, 56)], [Vector3(25.5, 6.0, 44), Vector3(25, 3.0, 33)],
		[Vector3(24, 15, 40), Vector3(12, 4, 15)], [Vector3(14, 18, 24), Vector3(20, 5, -5)],
		[Vector3(18, 19, 8), Vector3(40, 4, -20)], [Vector3(12, 20, 30), Vector3(60, 2, -40)],
	],
}
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var k: String = args[0] if args.size() > 0 else "whitechapel"
	load("res://karten.gd").fest = k
	change_scene_to_file("res://main.tscn")
	await warte(2.5)
	m = root.get_node("Main")
	m.menue._los()
	await warte(0.5)
	m.hud.visible = false
	if m.puppe:
		m.puppe.global_position += Vector3(0, -50, 0)
		m.puppe.set_physics_process(false)
		m.puppe.visible = false
	m.get_node("Spielerin").visible = false
	for c in m.get_children():
		if c is CanvasLayer:
			c.visible = false # Hinweiszeile, HUD und Menue
	cam = Camera3D.new()
	cam.fov = 62
	cam.far = 1500
	m.add_child(cam)
	cam.make_current()
	var b: Array = BAHN[k]
	var n := b.size()
	var dauer := 24.0
	var t := 0.0
	print("T: Vorlauf %d" % Engine.get_frames_drawn())
	while t < dauer:
		var u := t / dauer * (n - 1)
		var i := mini(int(u), n - 2)
		var f := u - i
		var p0: Vector3 = b[maxi(i - 1, 0)][0]
		var p1: Vector3 = b[i][0]
		var p2: Vector3 = b[i + 1][0]
		var p3: Vector3 = b[mini(i + 2, n - 1)][0]
		var z0: Vector3 = b[maxi(i - 1, 0)][1]
		var z1: Vector3 = b[i][1]
		var z2: Vector3 = b[i + 1][1]
		var z3: Vector3 = b[mini(i + 2, n - 1)][1]
		var pos := p1.cubic_interpolate(p2, p0, p3, f)
		var ziel := z1.cubic_interpolate(z2, z0, z3, f)
		cam.global_position = pos
		cam.look_at(ziel, Vector3.UP)
		await process_frame
		t += 1.0 / 30.0
	print("T: Rundflug fertig")
	quit()