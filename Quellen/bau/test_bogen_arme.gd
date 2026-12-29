extends SceneTree
## Arme beim Spannen (headless): Zughand am Anker, Bogenhand am Griff, geradeaus/oben/unten
var m
var s

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func pruefen(f: String) -> void:
	if s.art != f:
		m._figur_wechseln(f)
		await warte(1.0)
	m.menue._los()
	await warte(1.0)
	s = m.get_node("Spielerin")
	var p = m.puppe
	p.set_physics_process(false)
	s.bogen.maus_pruefen = false
	s.bogen.ziel_von_aussen = true
	var start: Vector3 = s.global_position
	for z in [["gerade", Vector3(0, 1.4, -12)], ["oben 30", Vector3(0, 1.4 + 12.0 * tan(deg_to_rad(30)), -12)], ["unten 20", Vector3(0, 1.4 - 12.0 * tan(deg_to_rad(20)), -12)]]:
		s.bogen.ziel = start + z[1]
		s.bogen.spannen(true)
		await warte(0.9)
		var b = s.bogen
		var anker: Vector3 = b.mess.anker
		var griff: Vector3 = b.mess.griff
		print("T: %s %s: Zughand %.3f m vom Anker, Bogenhand %.3f m vom Griff, Auszug %.2f m, Arm %.2f m, Kopf-Blick %.0f Grad neben dem Ziel" % [f, z[0],
			b.mess.hr.distance_to(anker), b.mess.hl.distance_to(griff), griff.distance_to(anker), b.arm_l, _kopf_fehler()])
		s.bogen.abbrechen()
		await warte(0.6)

func _kopf_fehler() -> float:
	var vor: Vector3 = s.bogen.mess.kopf_z # Kopf nach allen Aenderungen (Modell schaut nach +Z)
	vor.y = 0
	var zr: Vector3 = s.bogen.richtung
	zr.y = 0
	return rad_to_deg(vor.angle_to(zr))

func run() -> void:
	var S = load("res://spielerin.gd")
	S.figur = "frost"
	S.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(2.5)
	m = root.get_node("Main")
	s = m.get_node("Spielerin")
	await pruefen("frost")
	await pruefen("flamme")
	quit()