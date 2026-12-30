extends SceneTree
## Startpunkte fuer vier auf beiden Karten (sync.startpunkte) ausgeben. Aufruf in Spiel/: godot --headless -s ../Quellen/bau/test_startpunkte.gd
func _initialize() -> void:
	run()
func run() -> void:
	var K = load("res://karten.gd")
	for k in ["ruinen", "whitechapel"]:
		K.fest = k
		change_scene_to_file("res://main.tscn")
		await create_timer(2.5, true, false, true).timeout
		var m = root.get_node("Main")
		await physics_frame
		await physics_frame
		print("T: %s 3: %s 4: %s" % [k, m.sync.startpunkte(3), m.sync.startpunkte(4)])
	quit()
