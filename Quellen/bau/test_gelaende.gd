extends SceneTree
func _initialize() -> void:
	run()
func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await create_timer(2.5).timeout
	var m = root.get_node("Main")
	await physics_frame
	var raum: PhysicsDirectSpaceState3D = m.get_node("Spielerin").get_world_3d().direct_space_state
	for y: float in [0.0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.2]:
		var hh := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0.2, y, -4.0), Vector3(0.2, y, 0.5), 3))
		print("T: Strahl y %.1f: %s %s" % [y, hh.get("position"), hh.get("collider")])
	for z in range(-8, 3):
		var zeile := "T: z %3d:" % z
		for xi in range(-6, 7):
			var x := xi * 0.75
			var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z), Vector3(x, -10, z), 1))
			var o := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z), Vector3(x, 6, z), 1))
			zeile += " %5s%s" % ["%.1f" % h.position.y if h else "--", "^" if o else " "]
		print(zeile)
	quit()