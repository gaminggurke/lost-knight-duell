extends SceneTree
## Uebungsgegner (headless): verfolgt, schlaegt, E-Attacke, blockt. Bewertet wird ueber Leben, Abstand und Zaehler.
var m
var s
var p

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var K = load("res://karten.gd")
	var args := OS.get_cmdline_user_args()
	K.fest = args[0] if args.size() > 0 else "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	print("T: Karte %s Spielerin %s Puppe %s Abstand %.1f" % [K.aktiv, s.global_position, p.global_position, s.global_position.distance_to(p.global_position)])
	var nur_dach := args.size() > 1 and args[1] == "dach"
	if not nur_dach:
		await _kampf(K)
	await _dach(K)
	quit()

func _kampf(K) -> void:
	# 1) Verfolgen: Spielerin 9 m weg stellen, steht still
	p._versetzen(Vector3(0, 0.5, -7) if K.aktiv == "ruinen" else s.global_position + Vector3(0, 0, -9))
	var hiebe := 0
	var es := 0
	var bloecke := 0
	var hieb_alt := 0.0
	var leben0: int = s.leben
	var e_alt := 0.0
	for i in 600: # 10 s
		await physics_frame
		if p.angriff_zeit > 0.0 and hieb_alt <= 0.0:
			hiebe += 1
		hieb_alt = p.angriff_zeit
		if p.spezial_zeit > 0.0 and e_alt <= 0.0:
			es += 1
		e_alt = p.spezial_zeit
		if i >= 120 and i <= 480 and i % 30 == 0:
			var kol := []
			for c in p.get_slide_collision_count():
				var sc: KinematicCollision3D = p.get_slide_collision(c)
				kol.append("%s@%s n%s" % [sc.get_collider().name if sc.get_collider() else "?", sc.get_position(), sc.get_normal()])
			print("T:   dbg %d pos %s v %s wand %s seite %.2f sprung %.2f spezial %.2f boden %s" % [i, p.global_position, p.velocity, p.is_on_wall(), p.puppe_seite, p.puppe_sprung, p.spezial_zeit, p.boden])
		if i % 120 == 0:
			print("T: t %.1f s Abstand %.2f Puppe %s rennt %.1f Spielerin Leben %d" % [i / 60.0, s.global_position.distance_to(p.global_position), p.global_position, p.puppe_rennt, s.leben])
			var dd: Vector3 = s.global_position - p.global_position
			var fl := Vector3(dd.x, 0, dd.z)
			print("T:    boden %s spezial %.2f angriff %.2f block %.2f v %s schritt %s gegnerin %s pause %.1f folge %d" % [p.boden, p.spezial_zeit, p.angriff_zeit, p.puppe_block, p.velocity, p._puppe_schritt(fl.normalized(), dd.y), p._puppe_gegnerin() != null, p.puppe_pause, p.puppe_folge])
	print("T: VERFOLGEN+ANGRIFF Hiebe %d E %d Schaden an Spielerin %d" % [hiebe, es, leben0 - s.leben])
	# 2) Blocken: Spielerin schlaegt 12 mal zu, zur Puppe gedreht
	var geblockt := 0
	var getroffen := 0
	for n in 12:
		var d: Vector3 = p.global_position - s.global_position
		s.kamera_yaw = atan2(-d.x, -d.z)
		var lp: int = p.leben
		var bp: float = p.block_pause
		while s.angriff_zeit > 0.0:
			await physics_frame
		var blockte := false
		var p_an: float = p.angriff_zeit
		var max_pb := 0.0
		var max_bk := 0.0
		var reak := -9.0
		s.angreifen()
		for i in 70:
			await physics_frame
			max_pb = maxf(max_pb, p.puppe_block)
			max_bk = maxf(max_bk, p.block_kraft)
			if i == 0:
				reak = p.puppe_reaktion
			if p.block_pause > bp + 0.5:
				blockte = true
			bp = p.block_pause
		print("T:   Hieb %d: Puppe holte aus %.2f, Reaktion %.2f, Schild-Zeit max %.2f, Kraft max %.2f, blockte %s, Leben %d, Pause %.2f, Abstand %.2f" % [n, p_an, reak, max_pb, max_bk, blockte, p.leben, p.block_pause, p.global_position.distance_to(s.global_position)])
		if blockte:
			geblockt += 1
		elif p.leben < lp:
			getroffen += 1
		if p.global_position.distance_to(s.global_position) > 2.5:
			p._versetzen(s.global_position + (p.global_position - s.global_position).normalized() * 1.5)
	print("T: BLOCK Hiebe der Spielerin 12: geblockt %d getroffen %d (Puppe Leben %d)" % [geblockt, getroffen, p.leben])
	# 2b) Die Puppe besiegt die Spielerin mit dem Schwert: Finisher der Puppe
	s.leben = 9
	for i in 600:
		await physics_frame
		if not s.lebt():
			print("T: FINISHER Spielerin besiegt nach %d Bildern, Finisher %s, Abgestuerzt %s" % [i, s.finisher_tod, s.abgestuerzt])
			break
	for i in 400:
		await physics_frame
	print("T: FINISHER danach Puppe lebt %s im_finisher %s / Spielerin im_finisher %s" % [p.lebt(), p.im_finisher, s.im_finisher])
	s.neu_anfangen()
	await physics_frame

func _dach(K) -> void:
	# 3) Dach (nur Whitechapel): Spielerin auf einem Dach, Puppe unten -> fliegt hoch
	if K.aktiv == "whitechapel":
		var raum: PhysicsDirectSpaceState3D = s.get_world_3d().direct_space_state
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 40, 10), Vector3(0, -10, 10), 1))
		s._versetzen(h.position + Vector3.UP * 0.1)
		p._versetzen(Vector3(6, 0.1, 10))
		p.flug_ruhe = 0.0
		p.flug_rest = 10.0
		for i in 600:
			await physics_frame
			if i % 60 == 0:
				print("T: Dach t %.2f s Puppe %s fliegt %s hoch %s boden %s rest %.1f ruhe %.1f v %s sprung %.2f gegnerin %s" % [i / 60.0, p.global_position, p.fliegt, p.puppe_hoch, p.boden, p.flug_rest, p.flug_ruhe, p.velocity, p.puppe_sprung, p._puppe_gegnerin() != null])
		print("T: DACH Puppe %s Abstand %.2f lebt %s" % [p.global_position, p.global_position.distance_to(s.global_position), p.lebt()])