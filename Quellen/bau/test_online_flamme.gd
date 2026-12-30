extends SceneTree
## Online-Test Flammenschuetzin mit echtem Modell (headless, zwei Instanzen ueber 127.0.0.1): Host spielt die
## Flammenschuetzin, Gast die Ritterin. Host: Dash (eigene Animation), ein normaler Pfeil auf den Gast, dann der
## Goldpfeil mit fruehem Klick (Schnitt in ult_schuss). Gast: sieht alles an der Netz-Kopie, die Leben sinken bei ihm.
## Aufruf: bash Quellen/bau/online.sh test_online_flamme.gd [frost]   (Host-Figur, Standard flamme)
var m
var netz
var rolle := "host"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var args := OS.get_cmdline_user_args()
	rolle = args[0] if args.size() > 0 else "host"
	var host_figur: String = args[1] if args.size() > 1 else "flamme"
	load("res://karten.gd").fest = "ruinen"
	load("res://spielerin.gd").figur = host_figur if rolle == "host" else "ritterin"
	change_scene_to_file("res://main.tscn")
	await warte(2.0)
	m = root.get_node("Main")
	netz = root.get_node("Netz")
	if rolle == "host":
		netz.direkt_hosten()
		await warte(0.5)
		netz.karte_waehlen("whitechapel")
		var t0 := Time.get_ticks_msec()
		while netz.gegner_id == 0 or netz.gegner_figur == "":
			await process_frame
			if Time.get_ticks_msec() - t0 > 40000:
				print("T: host FEHLER kein Gast")
				quit()
				return
		await warte(3.0)
		netz.starten()
		await warte(10.0)
		var s = m.get_node("Spielerin")
		var g = m.get_node_or_null("Gegnerin")
		if g == null:
			print("T: host FEHLER keine Gegnerin")
			quit()
			return
		var d: Vector3 = g.global_position - s.global_position
		s.kamera_yaw = atan2(-d.x, -d.z)
		s.kamera_pitch = -0.04
		# 1. Dash zur Seite
		s._dash_start(d.normalized().cross(Vector3.UP))
		await warte(1.0)
		# 2. normaler Pfeil, voll gespannt, auf die Brust der Netz-Kopie
		var b = s.bogen
		b.maus_pruefen = false
		b.ziel_von_aussen = true
		var zp: Vector3 = g.global_position + Vector3.UP * 1.15
		var flug: float = (s.global_position + Vector3.UP * 1.45).distance_to(zp) / 45.0
		b.ziel = zp + Vector3.UP * (0.5 * b.PFEIL.SCHWERE * flug * flug)
		d = g.global_position - s.global_position
		s.kamera_yaw = atan2(-d.x, -d.z)
		b.spannen(true)
		await warte(0.75)
		b.spannen(false)
		await warte(1.5)
		b.ziel_von_aussen = false
		# 3. Goldpfeil mit fruehem Klick
		s.ult_ladung = s.ULT_ORBS
		s.ulti()
		var n := 0
		while s.ult_zeit > 0.0 and s.ult_zeit < 2.9 and n < 2000:
			await physics_frame
			n += 1
		print("T: host Goldpfeil: eingerastet auf die Gegnerin %s, Klick bei %.1f s" % [s.bogen_ult.ziel == g, s.ult_zeit])
		s.bogen_ult.klick()
		await warte(0.15)
		print("T: host ult_schuss %s" % s.baum.get("parameters/ult_schuss/active"))
		await warte(2.5)
		print("T: host Ende: Gegnerin (Kopie) Leben %d" % g.leben)
		await warte(5.0) # der Gast schaut noch zu
	else:
		await warte(1.5)
		netz.direkt_beitreten("127.0.0.1")
		await warte(12.5)
		var s = m.get_node("Spielerin")
		var g = m.get_node_or_null("Gegnerin")
		if g == null:
			print("T: gast FEHLER keine Gegnerin")
			quit()
			return
		var leben0: int = s.leben
		var dash_anim := false
		var ult_anim := false
		var schnitt := false
		var pfeil_leben := -1
		var aermel_max := 0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 11000:
			await process_frame
			if not is_instance_valid(g):
				print("T: gast FEHLER Netz-Kopie weg")
				break
			for a in ["dash_zurueck", "dash_links", "dash_rechts", "dash_vor", "dash_salto"]:
				if g.baum.get("parameters/%s/active" % a):
					dash_anim = true
			if g.baum.get("parameters/ult/active"):
				ult_anim = true
			if g.baum.get("parameters/ult_schuss/active"):
				schnitt = true
			if pfeil_leben < 0 and s.leben < leben0 and g.ult_zeit <= 0.0:
				pfeil_leben = s.leben
			if g.umhang:
				aermel_max = maxi(aermel_max, int(g.umhang.kosten))
		print("T: gast sieht an der Bogenschuetzin (%s): eigene Dash-Animation %s, Ult-Haltung %s, Schnitt in ult_schuss %s, Aermel gerechnet %s (%d us)" % [g.art, dash_anim, ult_anim, schnitt, aermel_max > 0, aermel_max])
		print("T: gast Leben %d -> nach dem Pfeil %d -> nach dem Goldpfeil %d" % [leben0, pfeil_leben, s.leben])
	quit()