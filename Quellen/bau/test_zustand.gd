extends SceneTree
## Eis- und Feuerpfeil (headless, kurz, PLAN_BOGEN.md 9): Eis haelt 3 s fest (auch in der Luft), danach faellt sie ohne
## Fluegel, Kleidung waechst in 4 s nach, Feuer macht 95 Schaden in 10 s und sperrt den Flug, Schild blockt beides
var m
var s
var p
var raum := Vector3(8, 0.05, 46)

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func takte(n: int) -> void:
	for i in n:
		await physics_frame

func leertaste(an: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.keycode = KEY_SPACE
	ev.pressed = an
	Input.parse_input_event(ev)

func vorn(f: Node3D) -> Vector3:
	return f.global_position + f.modell.global_basis.z * 6.0 + Vector3.UP * 1.2

func frisch(f: Node3D, wo: Vector3) -> void:
	f.neu_anfangen()
	await takte(2)
	f._versetzen(wo)
	f.schutz = 0.0
	f.treffer_schutz = 0.0
	f.leben = 1000
	await takte(10)
	f.schutz = 0.0

func halter(f: Node3D, knochen: String) -> BoneAttachment3D:
	var h := BoneAttachment3D.new()
	f.skelett.add_child(h)
	h.bone_name = knochen
	return h

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	SP.figur = "ritterin"
	SP.gegner_figur = "daemon" # ohne Bogen: keine Pfeile, die zufaellig dazwischen treffen
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	p.set_physics_process(false)
	p.global_position = raum + Vector3(30, 0, 0)
	var z: Node = s.zustand_fx
	var hand := halter(s, "handR")
	var fluegel_spitze := halter(s, "wingL2")
	var huelle: MeshInstance3D = s.ult_effekt.huelle[0]

	# --- Eis am Boden
	await frisch(s, raum)
	s.ult_ladung = s.ULT_ORBS
	var r: String = s.treffer(vorn(s), 20, 0.0, false, "eis", s.global_position + Vector3.UP * 1.1)
	await takte(3)
	var t0 := Time.get_ticks_msec()
	s.angreifen()
	s.besondere_attacke()
	s.ulti()
	await warte(0.3)
	var h1: Transform3D = hand.global_transform
	var kleid: bool = huelle.get_surface_override_material(0) is ShaderMaterial and s.ult_effekt.koerper.visible
	print("T: Eis am Boden: %s, Leben %d, eingefroren %s, Hieb %s, E %s, Q %s, zweiter Skin sichtbar %s" % [r, s.leben, s.eingefroren(), s.angriff_zeit > 0.0, s.spezial_zeit > 0.0, s.ult_zeit > 0.0, kleid])
	await warte(2.0)
	var h2: Transform3D = hand.global_transform
	var frames := 0
	while s.eingefroren() and frames < 1200:
		await physics_frame
		frames += 1
	var dauer := 0.3 + 0.05 + 2.0 + frames / 120.0
	await warte(0.5)
	var h3: Transform3D = hand.global_transform
	print("T: Eis haelt %.2f s, Hand steht still %s (%.4f m), danach bewegt %s, Fluegel weg %s, Phase '%s'" % [dauer, h1.origin.distance_to(h2.origin) < 0.001, h1.origin.distance_to(h2.origin), h2.origin.distance_to(h3.origin) > 0.002 or not h2.basis.is_equal_approx(h3.basis), fluegel_spitze.global_basis.get_scale().x < 0.05, z.phase])
	await warte(2.0)
	var kante: float = z.nach_kante
	await warte(2.3)
	print("T: Nachwachsen: nach 2 s Kante %.2f m, Phase '%s', Kleidung zurueck %s, Ult-Koerper aus %s, Fluegel %.2f" % [kante, z.phase, huelle.get_surface_override_material(0) == null, not s.ult_effekt.koerper.visible, fluegel_spitze.global_basis.get_scale().x])

	# --- Eis in der Luft: haengt fest, faellt danach ohne Fluegel, fliegt erst nach dem Nachwachsen wieder
	await frisch(s, raum + Vector3(0, 0, 4))
	s._versetzen(raum + Vector3(0, 6.0, 4))
	s.fliegt = true
	s.velocity = Vector3.ZERO
	await takte(5)
	var y0: float = s.global_position.y
	s.treffer(vorn(s), 20, 0.0, false, "eis", s.global_position + Vector3.UP * 1.1)
	var t_treffer := Time.get_ticks_msec()
	leertaste(true)
	await warte(2.8)
	var y1: float = s.global_position.y
	await warte(0.9)
	var y2: float = s.global_position.y
	var flog_im_fall: bool = s.fliegt
	var frei := 0.0
	while s.flug_gesperrt() and (Time.get_ticks_msec() - t_treffer) < 12000:
		await physics_frame
	frei = (Time.get_ticks_msec() - t_treffer) / 1000.0
	s._versetzen(raum + Vector3(0, 5.0, 4))
	s.velocity = Vector3.ZERO
	await takte(20)
	print("T: Eis in der Luft: Hoehe %.2f -> nach 2,8 s %.2f, nach 3,7 s %.2f (faellt), fliegt im Fall %s, Flug wieder frei nach %.1f s, fliegt dann %s" % [y0, y1, y2, flog_im_fall, frei, s.fliegt])
	leertaste(false)

	# --- Feuer: 15 + 8 je Sekunde (10 s), sie faellt aus dem Flug, Hiebe gehen weiter
	await frisch(s, raum + Vector3(0, 0, 8))
	s._versetzen(raum + Vector3(0, 5.0, 8))
	s.fliegt = true
	s.velocity = Vector3.ZERO
	await takte(5)
	leertaste(true)
	s.treffer(vorn(s), 15, 0.0, false, "feuer", s.global_position + Vector3.UP * 1.2)
	await takte(30)
	var fliegt_noch: bool = s.fliegt
	var brennt: bool = z.brennt()
	leertaste(false)
	await warte(1.5)
	s.angreifen()
	await takte(4)
	var hieb: bool = s.angriff_zeit > 0.0
	await warte(4.0)
	var leben_5: int = s.leben
	await warte(5.4)
	print("T: Feuer: brennt %s, fliegt nach dem Treffer %s, Hieb beim Brennen %s, Schaden nach ~5 s %d, nach ~10,5 s %d, brennt noch %s, Phase '%s'" % [brennt, fliegt_noch, hieb, 1000 - leben_5, 1000 - s.leben, z.brennt(), z.phase])
	# neuer Feuerpfeil faengt die 10 s von vorn an
	await frisch(s, raum + Vector3(0, 0, 8))
	s.treffer(vorn(s), 15, 0.0, false, "feuer", s.global_position + Vector3.UP * 1.2)
	await warte(3.05)
	s.treffer(vorn(s), 15, 0.0, false, "feuer", s.global_position + Vector3.UP * 1.2)
	await takte(2)
	print("T: Zweiter Feuerpfeil nach 3 s: Schaden bis dahin %d, Feuer-Zeit wieder %.2f s" % [1000 - s.leben, z.feuer_zeit])

	# --- Schild von vorn blockt beides
	await frisch(s, raum + Vector3(0, 0, 8))
	for a in ["eis", "feuer"]:
		s.blockt = true
		s.block_kraft = 1.0
		s.block_pause = 0.0
		var rr: String = s.treffer(vorn(s), 20, 0.0, false, a, s.global_position + Vector3.UP * 1.2)
		print("T: Schild gegen %s: %s, Zustand '%s', Leben %d" % [a, rr, z.phase, s.leben])
		await takte(10)
	s.blockt = false

	# --- Tod durch Brand: kein Finisher, alles zurueck
	await frisch(s, raum + Vector3(0, 0, 8))
	s.leben = 30
	s.treffer(vorn(s), 15, 0.0, false, "feuer", s.global_position + Vector3.UP * 1.2)
	await warte(2.3)
	print("T: Tod durch Brand: lebt %s, Leben %d, Finisher %s, Zustand '%s', Kleidung zurueck %s" % [s.lebt(), s.leben, s.finisher_tod, z.phase, huelle.get_surface_override_material(0) == null])

	# --- Daemonin (Uebungsgegner): Umhang zerspringt mit dem Eis und kommt zuletzt wieder
	SP.gegner_figur = "daemon"
	m._puppe_neu()
	await warte(0.5)
	p = m.puppe
	p.set_physics_process(false)
	p.global_position = raum + Vector3(0, 0, -6)
	p.schutz = 0.0
	await takte(5)
	var umhang: MeshInstance3D = p.modell.find_child("UmhangL", true, false)
	p.treffer(vorn(p), 20, 0.0, false, "eis", p.global_position + Vector3.UP * 1.1)
	await warte(1.0)
	var u1: bool = umhang.visible
	await warte(2.5)
	var u2: bool = umhang.visible
	await warte(4.6)
	print("T: Daemonin: eingefroren Umhang %s, nach dem Zerspringen %s, nach dem Nachwachsen %s, Zustand '%s'" % [u1, u2, umhang.visible, p.zustand_fx.phase])
	quit()
