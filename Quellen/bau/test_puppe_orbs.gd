extends SceneTree
## Uebungsgegnerin (Bogen) laedt ihr Q, indem sie Orbs ihrer Farbe abschiesst. Headless.
## Aufruf: ... -s ../Quellen/bau/test_puppe_orbs.gd [-- flamme|frost]
func _initialize() -> void:
	run()

func warte(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var S = load("res://spielerin.gd")
	S.figur = "ritterin"
	S.gegner_figur = args[0] if args.size() > 0 else "flamme"
	load("res://karten.gd").fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	var m = root.get_node("Main")
	m.menue._los()
	await warte(1.5)
	var s = m.get_node("Spielerin")
	var p = m.puppe
	var ob = m.get_node("Orbs")
	s._versetzen(Vector3(8, -0.09, 58))
	p.global_position = Vector3(8, -0.09, 33)
	s.leben = 100000 # sie soll nicht umfallen
	await warte(0.5)
	var farbe: String = p.orb_farbe()
	var plaetze := [Vector3(6.5, -0.09, 41), Vector3(9.5, -0.09, 45), Vector3(7.0, -0.09, 38)]
	var nr := 0
	var t := 0.0
	var q_gesehen := false
	var verlauf := []
	var orbs_vorher := 0
	while t < 40.0:
		# alle 2 s einen Orb ihrer Farbe in freie Sicht legen (auf der Karte liegen sie sonst zufaellig verteilt)
		if int(t * 10) % 20 == 0:
			for o in ob.orbs:
				if o.farbe == farbe and o.knoten.global_position.distance_to(p.global_position) > 14.0:
					var z: Vector3 = plaetze[nr % plaetze.size()]
					nr += 1
					o.boden = z.y
					o.knoten.global_position = z + Vector3.UP * ob.HOEHE
					break
		s.leben = 100000
		s._versetzen(Vector3(8, -0.09, 58)) if s.global_position.distance_to(Vector3(8, -0.09, 58)) > 3.0 else null
		if p.ult_zeit > 0.0:
			q_gesehen = true
		if int(t * 10) % 50 == 0:
			verlauf.append("%ds:%d" % [int(t), p.ult_ladung])
		await warte(0.1)
		t += 0.1
		if q_gesehen and p.ult_zeit <= 0.0:
			break
	print("T: Uebungsgegnerin %s (Orbs %s): Q-Ladung im Verlauf %s, Q benutzt %s nach %.1f s, Orbs ihrer Farbe auf der Karte %d" % [S.gegner_figur, farbe, verlauf, q_gesehen, t, ob.orbs.filter(func(o): return o.farbe == farbe).size()])
	quit()