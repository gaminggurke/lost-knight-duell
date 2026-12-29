extends SceneTree
## Adler-Plaetze (headless): 40 mal einen Platz suchen lassen und Abstand zum Rand ausgeben
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func run() -> void:
	var K = load("res://karten.gd")
	K.fest = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	var m = root.get_node("Main")
	m.menue._los()
	await warte(1.0)
	var r := []
	var leer := 0
	for i in 40:
		var p = m.adler._platz()
		if p == null:
			leer += 1
			continue
		r.append(snappedf(K.zum_rand(p), 0.1))
	r.sort()
	print("T: %s Adler-Plaetze Rand-Abstand %s, ohne Platz %d" % [K.aktiv, r, leer])
	quit()