extends SceneTree
## Ruckler beim ersten Einsatz grosser Attacken messen (mit Grafik, z. B. gamescope headless).
## Aufruf: ... -s ../Quellen/bau/test_ruckler.gd -- <figur> <aktionen> [menue=<s>]
##   figur: ritterin | daemon | frost | flamme, aktionen: z. B. q,e,x,y,eis,feuer (jede zweimal hintereinander),
##   menue: Sekunden im Hauptmenue
## Ausgabe je Einsatz: "T: <figur> <aktion><nr> max <ms> ms ..."
var _letzt := 0
var _bilder: Array = [] # [ms seit Start, Bildzeit in ms]
var _messen := false
var _anfang: Array = [] # Bildzeiten der ersten Bilder nach dem Szenenwechsel

func _initialize() -> void:
	run()

func _process(_delta: float) -> bool:
	var t := Time.get_ticks_usec()
	if _anfang.size() < 12 and _letzt > 0 and root.get_node_or_null("Main"):
		_anfang.append(snappedf((t - _letzt) / 1000.0, 0.1))
	if _messen and _letzt > 0:
		_bilder.append([t / 1000.0, (t - _letzt) / 1000.0])
	_letzt = t
	return false

func warte(s: float) -> void:
	await create_timer(s, true, false, true).timeout

func fenster(name: String, sekunden: float) -> void:
	_bilder.clear()
	_messen = true
	await warte(sekunden)
	_messen = false
	var hoechst := 0.0
	var ueber25 := 0
	var ueber50 := 0
	var wann := 0.0
	var t0: float = _bilder[0][0] if _bilder.size() > 0 else 0.0
	for b: Array in _bilder:
		var d: float = b[1]
		if d > hoechst:
			hoechst = d
			wann = b[0] - t0
		if d > 25.0:
			ueber25 += 1
		if d > 50.0:
			ueber50 += 1
	print("T: %s %s max %.1f ms (bei %.2f s), >25 ms: %d, >50 ms: %d, Bilder %d" % [load("res://spielerin.gd").figur, name, hoechst, wann / 1000.0, ueber25, ueber50, _bilder.size()])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var figur: String = args[0] if args.size() > 0 else "ritterin"
	var aktionen: PackedStringArray = (args[1] if args.size() > 1 else "q,e,x,y").split(",")
	var im_menue := 4.0
	for a in args:
		if a.begins_with("menue="):
			im_menue = float(a.substr(6))
	load("res://spielerin.gd").figur = figur
	load("res://vorwaermen.gd").aus = "ohne" in args
	load("res://karten.gd").fest = "ruinen"
	var t_start := Time.get_ticks_msec()
	change_scene_to_file("res://main.tscn")
	await process_frame
	await process_frame
	print("T: Szene da nach %d ms, Vorwaermen %s, Aufbau %.1f ms" % [Time.get_ticks_msec() - t_start, "aus" if "ohne" in args else "an", load("res://vorwaermen.gd").dauer_ms])
	print("T: Teile ", load("res://vorwaermen.gd").zeiten)
	await warte(1.0)
	print("T: erste Bilder (ms) ", _anfang)
	var vn = root.get_node("Main").get_node_or_null("Vorwaermen")
	if vn and is_instance_valid(vn.buehne):
		print("T: Kopien ", vn.buehne.find_children("*", "GeometryInstance3D", true, false).size())
	await fenster("menue", im_menue)
	var m := root.get_node("Main")
	m.menue._los()
	await warte(1.0)
	var s = m.get_node("Spielerin")
	var p = m.puppe
	# Uebungsgegner steht still vor ihr (kein eigener Angriff, der Effekte vorab zeigen wuerde)
	p.set_physics_process(false)
	p.global_position = s.global_position + Vector3(0, 0, -4.0)
	await fenster("ruhe", 2.0)
	for a in aktionen:
		if a == "neu":
			# Figur neu aufbauen (neue Materialien/Shader-Objekte mit gleichem Code)
			var t0 := Time.get_ticks_usec()
			m._figur_bauen()
			print("T: Figur neu gebaut in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
			await warte(0.5)
			m.menue._los()
			await warte(1.0)
			s = m.get_node("Spielerin")
			p = m.puppe
			p.set_physics_process(false)
			p.global_position = s.global_position + Vector3(0, 0, -4.0)
			await fenster("ruhe_neu", 1.0)
			continue
		for nr in [1, 2]:
			p.leben = 1000
			p.schutz = 0.0
			p.treffer_schutz = 0.0
			s.leben = 1000
			match a:
				"q":
					s.ult_ladung = s.ULT_ORBS
					s.ulti()
					await fenster("Q%d" % nr, 6.5)
				"e":
					s.spezial_pause = 0.0
					s.besondere_attacke()
					await fenster("E%d" % nr, 3.0)
				"x":
					s.x_ladung = s.X_LADUNG
					s.x_faehigkeit()
					await fenster("X%d" % nr, 7.5)
				"eis", "feuer":
					# Eis- bzw. Feuerpfeil trifft den Uebungsgegner (zustand.gd)
					p.zustand_fx.zuruecksetzen()
					await warte(0.3)
					var t_cpu := Time.get_ticks_usec()
					p.treffer(p.global_position + Vector3(0, 1.2, 4), 20, 0.0, false, a, p.global_position + Vector3.UP * 1.2)
					print("T: %s%d Treffer-Aufruf %.1f ms" % [a, nr, (Time.get_ticks_usec() - t_cpu) / 1000.0])
					await fenster("%s%d" % [a, nr], 4.0)
				"y":
					var ad = m.adler
					ad.zuruecksetzen()
					ad.warte = 0.0
					for i in 100:
						if ad.zustand == ad.WARTET:
							break
						await warte(0.05)
					ad.pos = s.global_position + Vector3.UP * 1.5
					ad.rekrutieren(s)
					await warte(1.0)
					p.global_position = s.global_position + Vector3(0, 0, -4.0)
					var ok: bool = ad.angreifen()
					await fenster("Y%d(%s)" % [nr, ok], 4.0)
			await warte(1.0)
			p.global_position = s.global_position + Vector3(0, 0, -4.0)
	print("T: fertig")
	quit()
