extends SceneTree
## Daecher und Abgrund (headless): auf einem Dach stehen bleiben, hinter den Haeusern abstuerzen, Grenze in der Luft
var m
var s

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
	await warte(1.0)
	s = m.get_node("Spielerin")
	var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
	print("T: Grenze-Vieleck ", (K.k().grenze_rand as PackedVector2Array).size(), " Punkte")
	# 1) Daecher: von oben auf das Dach setzen, sie muss dort bleiben
	for xz: Vector2 in [Vector2(0, 10), Vector2(30, 10), Vector2(-2, 30), Vector2(25, -30), Vector2(30, 60)]:
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xz.x, 40, xz.y), Vector3(xz.x, -10, xz.y), 1))
		if h.is_empty():
			print("T: Dach %s: nichts getroffen, auf Hochebene %s" % [xz, Geometry2D.is_point_in_polygon(xz, K.k().plateau)])
			continue
		s._versetzen(h.position + Vector3.UP * 0.2)
		s.velocity = Vector3.ZERO
		for i in 60:
			await physics_frame
		print("T: Dach %s Treffer y %.2f -> pos %s boden %s weg %.2f lebt %s" % [xz, h.position.y, s.global_position, s.boden, Vector2(s.global_position.x, s.global_position.z).distance_to(xz), s.lebt()])
	# 2) In der Luft nach draussen: an der unsichtbaren Wand 5 m hinter den Haeusern ist Schluss
	s._versetzen(Vector3(-6, 9, 0))
	for i in 30:
		s.velocity = Vector3(-9, 0, 0)
		await physics_frame
	print("T: Luft nach Westen: pos %s (Grenze bei etwa x = -8.8)" % s.global_position)
	# 2b) E-Attacke ueber dem Abgrund: Rettungssturz auf Dach oder Strasse
	for p: Vector3 in [Vector3(-7, 4, 0), Vector3(-8, 10, 20), Vector3(-7, 1, 10), Vector3(-7, 12, 0), Vector3(-8, 13, 20), Vector3(-6, -3, 0)]:
		s._versetzen(p)
		s.velocity = Vector3.ZERO
		await physics_frame
		if s.spezial_zeit > 0.0:
			s._spezial_ende()
		s.spezial_pause = 0.0
		s.besondere_attacke()
		print("T: E bei %s -> sturz %s ziel %s" % [p, s.sturz, s.sturz_ziel])
		for i in 150:
			await physics_frame
		print("T:   danach pos %s boden %s" % [s.global_position, s.boden])
	# 3) Absturz: knapp hinter den Haeusern loslassen
	s.leben = 1000
	s.abgestuerzt = false
	s._versetzen(Vector3(-7, 2, 0))
	s.velocity = Vector3.ZERO
	for i in 400:
		await physics_frame
		if i % 60 == 0:
			print("T: Sturz bild %d pos %s leben %d abgestuerzt %s" % [i, s.global_position, s.leben, s.abgestuerzt])
		if s.abgestuerzt:
			print("T: ABGESTUERZT nach %d Bildern bei %s" % [i, s.global_position])
			break
	# 4) Klippe: die Kollision haelt (seitlich gegen die Mauer unter der Strasse)
	var hk := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-9, -3, 0), Vector3(5, -3, 0), 1))
	print("T: Strahl gegen Klippe ", hk.get("position", "nichts"), " ", hk.get("collider", null))
	quit()