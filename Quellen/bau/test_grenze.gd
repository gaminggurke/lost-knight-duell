extends SceneTree
## Grenz-Test (headless): Spielerin nach draussen setzen und Bild fuer Bild verfolgen
var m
var s

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.0)
	s = m.get_node("Spielerin")
	for ziel in [Vector3(-20, 5, 40), Vector3(-3, 1, 40), Vector3(40, 3, 60), Vector3(8, 1, 90), Vector3(60, 2, -20)]:
		s._versetzen(ziel)
		for i in 40:
			await physics_frame
			if i < 4 or i % 10 == 9:
				print("T: ziel %s bild %d pos %s im_feld %s rand %.2f v %s" % [ziel, i, s.global_position, K.im_feld(s.global_position), K.zum_rand(s.global_position), s.velocity])
	# Laufen gegen die Wand: Eingabe simulieren geht nicht einfach, darum Geschwindigkeit nach Westen setzen
	quit()