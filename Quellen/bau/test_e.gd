extends SceneTree
## E-Attacke (headless): Gegner (Puppe, steht still, blockt nicht) an verschiedenen Stellen, Schaden zaehlen
var m
var s
var p

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	p.set_physics_process(false) # steht still, keine KI
	var start := Vector3(8, 0.05, 40)
	# Spielerin schaut nach -z (kamera_yaw 0). Gegner: [seitlich x, voraus (nach -z)]
	var faelle := [[0.0, 3.0, "genau voraus"], [1.2, 3.0, "1,2 m daneben"], [2.0, 4.0, "2 m daneben"], [1.5, 0.0, "direkt neben ihr"],
		[0.6, 7.0, "weit voraus, knapp daneben"], [0.0, -2.0, "hinter ihr"], [3.5, 3.0, "3,5 m daneben"]]
	for f in faelle:
		s.neu_anfangen()
		s._versetzen(start)
		s.kamera_yaw = 0.0
		s.velocity = Vector3.ZERO
		p.leben = 1000
		p.schutz = 0.0
		p.treffer_schutz = 0.0
		p.block_pause = 99.0
		p.global_position = start + Vector3(f[0], 0, -f[1])
		for i in 20:
			await physics_frame
		s.spezial_pause = 0.0
		s.besondere_attacke()
		var gezeigt := false
		for i in 320:
			await physics_frame
			if not gezeigt and s.spezial_zeit > 1.3:
				gezeigt = true
				var d: Vector3 = p.global_position - s.global_position
				print("T:   bei t %.2f: d %s im Liste %s schutz %.2f tschutz %.2f blockt %s lebt %s gebremst %s" % [s.spezial_zeit, d, p in s.aufgespiesst, p.schutz, p.treffer_schutz, p.blockt, p.lebt(), s.gebremst])
		print("T: E %s: Schaden %d, Spielerin endet bei %s" % [f[2], 1000 - p.leben, s.global_position - start])
	# Sturz-E aus der Luft, Gegner 3 m seitlich unten
	s.neu_anfangen()
	p.leben = 1000
	p.global_position = start + Vector3(3, 0, 0)
	s._versetzen(start + Vector3(0, 4, 0))
	for i in 5:
		await physics_frame
	s.spezial_pause = 0.0
	s.besondere_attacke()
	for i in 360:
		await physics_frame
	print("T: Sturz-E, Gegner 3 m seitlich: Schaden %d, Spielerin landet %s" % [1000 - p.leben, s.global_position - start])
	quit()