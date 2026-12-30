extends SceneTree
## Bogenschuetzinnen (headless, kurz): Pfeilschaden Koerper/Kopf/kurz, Schild blockt, X-Pfeil, Dash 3x + 25 s,
## Orbs (Farben, abschiessen, verblassen, nicht beruehren), Uebungsgegner mit Bogen trifft
var m
var s
var p

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func takte(n: int) -> void:
	for i in n:
		await physics_frame

func schuss(ziel: Vector3, halten: float) -> void:
	s.bogen.ziel_von_aussen = true
	s.bogen.ziel = ziel
	s.bogen.spannen(true)
	await warte(halten)
	s.bogen.spannen(false)
	await warte(0.7)

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	var fa := OS.get_cmdline_user_args()
	SP.figur = fa[0] if fa.size() > 0 else "frost" # z. B. -- flamme
	SP.gegner_figur = "ritterin"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	print("T: Figur %s (Bogen %s), Gegner %s, Orb-Farben %s" % [s.art, s.bogen != null, p.art, str(m.orbs._farben())])
	p.set_physics_process(false) # steht still, keine KI
	s.bogen.maus_pruefen = false
	var start := Vector3(8, 0.05, 46)
	s._versetzen(start)
	s.kamera_yaw = 0.0
	s.schutz = 0.0
	p.global_position = start + Vector3(0, 0, -12)
	p.modell.rotation.y = 0.0 # schaut nach +z, zur Schuetzin
	await takte(40)
	print("T: Kopfmitte ueber den Fuessen: Gegner %.2f m, Schuetzin %.2f m" % [p.kopf_mitte().y - p.global_position.y, s.kopf_mitte().y - s.global_position.y])
	var brust: Vector3 = p.global_position + Vector3.UP * 1.15
	for f in [["voll, Koerper", 0.7, false], ["kurz, Koerper", 0.02, false], ["voll, Kopf", 0.7, true], ["kurz, Kopf", 0.02, true]]:
		p.leben = 1000
		p.schutz = 0.0
		var z: Vector3 = p.kopf_mitte() if f[2] else brust
		if f[1] < 0.1:
			z += Vector3.UP * 0.5 * 2.6 * pow(12.0 / 30.0, 2.0) # schwacher Pfeil faellt auf 12 m etwa 20 cm
		await schuss(z, f[1])
		print("T: Pfeil %s: Schaden %d, X-Ladung %d, Kopfzeichen %s" % [f[0], 1000 - p.leben, s.x_ladung, s.bogen.treffer_kopf])
	# Geschuetzt (Startschutz): kein Schaden, der Pfeil fliegt durch und bleibt nicht stecken
	p.leben = 1000
	p.schutz = 5.0
	var stecken_vorher := 0
	for x in p.skelett.get_children():
		if x is BoneAttachment3D and x.get_child_count() > 0:
			stecken_vorher += 1
	await schuss(brust, 0.7)
	var stecken_nachher := 0
	for x in p.skelett.get_children():
		if x is BoneAttachment3D and x.get_child_count() > 0:
			stecken_nachher += 1
	print("T: Pfeil gegen geschuetzten Gegner: Schaden %d, neu steckende Pfeile %d" % [1000 - p.leben, stecken_nachher - stecken_vorher])
	p.schutz = 0.0
	# Schild von vorn
	p.leben = 1000
	p.blockt = true
	p.block_kraft = 1.0
	await schuss(brust, 0.7)
	print("T: Pfeil gegen Schild von vorn: Schaden %d" % (1000 - p.leben))
	p.blockt = false
	p.block_kraft = 0.0
	p.block_pause = 0.0
	# X: Eispfeil
	s.x_ladung = s.X_LADUNG
	s.x_faehigkeit()
	print("T: X geladen: '%s', Ladung jetzt %d" % [s.bogen.x_pfeil, s.x_ladung])
	p.leben = 1000
	p.schutz = 0.0
	await schuss(brust, 0.7)
	print("T: Eispfeil: Schaden %d, danach x_pfeil '%s'" % [1000 - p.leben, s.bogen.x_pfeil])
	var steckt := 0
	for x in p.skelett.get_children():
		if x is BoneAttachment3D and x.get_child_count() > 0:
			steckt += 1
	print("T: Pfeile stecken an Knochen des Gegners: %d" % steckt)
	# Dash dreimal (ohne Taste: nach hinten)
	p.global_position = start + Vector3(0, 0, -40)
	s.neu_anfangen()
	s._versetzen(start + Vector3(0, 0, -6))
	await takte(30)
	s.schutz = 0.0
	s.spezial_pause = 0.0
	for i in 3:
		var a: Vector3 = s.global_position
		s.besondere_attacke()
		var schutz_mitte := 0.0
		for j in 40:
			await physics_frame
			if j == 12:
				schutz_mitte = s.schutz
		var w: Vector3 = s.global_position - a
		print("T: Dash %d (%s): Weg %.2f m, Schutz in der Mitte %.2f, noch %d" % [i + 1, s.dash_art, Vector2(w.x, w.z).length(), schutz_mitte, s.dash_rest()])
	await takte(5)
	print("T: nach 3 Dashes: E-Pause %.1f s, noch %d" % [s.spezial_pause, s.dash_rest()])
	s.besondere_attacke()
	await takte(2)
	print("T: vierter Dash geht nicht: %s" % (s.dash_zeit <= 0.0))
	# Dash-Fenster: nach einem Dash und 3 s laedt E
	s.spezial_pause = 0.0
	s.dash_nr = 0
	s.besondere_attacke()
	await warte(3.3)
	print("T: 1 Dash, 3 s gewartet: E-Pause %.1f s, noch %d" % [s.spezial_pause, s.dash_rest()])
	# Orbs
	await warte(1.0)
	print("T: Orbs auf der Karte: %s" % str(m.orbs.orbs.map(func(o): return o.farbe)))
	var o_eigen = null
	var o_fremd = null
	var eigen_farbe: String = s.FIGUREN[s.art].get("x", "eis") # Orb-Farbe der Schuetzin: eis bzw. feuer
	for o in m.orbs.orbs:
		if o.farbe == eigen_farbe and o_eigen == null:
			o_eigen = o
		elif o.farbe != eigen_farbe and o_fremd == null:
			o_fremd = o
	if o_fremd:
		s.neu_anfangen()
		s.schutz = 0.0
		s.treffer_schutz = 0.0
		s._versetzen(Vector3(o_fremd.knoten.global_position.x, o_fremd.boden + 0.05, o_fremd.knoten.global_position.z))
		await takte(30)
		print("T: Schuetzin steht im fremden Orb: Leben %d, Orb noch da %s, sichtbar %.2f" % [s.leben, o_fremd in m.orbs.orbs, float(o_fremd.get("sicht", 1.0))])
	if o_eigen:
		var op: Vector3 = o_eigen.knoten.global_position
		s.ult_ladung = 0
		var vorbei: bool = m.orbs.pfeil(op + Vector3(3, 0.0, 0), op + Vector3(0.6, 0.0, 0), s)
		var treffer: bool = m.orbs.pfeil(op + Vector3(3, 0.1, 0), op - Vector3(1, 0, 0), s)
		print("T: eigener Orb: knapp vorbei %s, getroffen %s, Ult-Ladung %d, Orb weg %s" % [vorbei, treffer, s.ult_ladung, not o_eigen in m.orbs.orbs])
	if o_fremd and o_fremd in m.orbs.orbs:
		var fp: Vector3 = o_fremd.knoten.global_position
		print("T: Pfeil durch fremden Orb: aufgehalten %s" % m.orbs.pfeil(fp + Vector3(3, 0, 0), fp - Vector3(1, 0, 0), s))
	# Uebungsgegner mit Bogen (Flammenschuetzin) gegen die Ritterin
	SP.gegner_figur = "flamme"
	m._figur_wechseln("ritterin")
	await warte(1.0)
	m.menue._los()
	await warte(1.0)
	s = m.get_node("Spielerin")
	p = m.puppe
	s._versetzen(start)
	s.kamera_yaw = PI
	p.global_position = start + Vector3(0, 0, -14)
	s.schutz = 0.0
	await takte(10)
	var vorher: int = s.leben
	var schuesse := 0
	var spannte := false
	for i in 720:
		await physics_frame
		s.schutz = 0.0
		if p.bogen.spannt() and not spannte:
			schuesse += 1
		spannte = p.bogen.spannt()
	print("T: Uebungsgegner %s, 6 s auf 14 m: %d mal gespannt, Schaden an der Ritterin %d, Abstand jetzt %.1f m" % [p.art, schuesse, vorher - s.leben, s.global_position.distance_to(p.global_position)])
	quit()