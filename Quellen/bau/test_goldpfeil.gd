extends SceneTree
## Goldpfeil (Q der Bogenschuetzinnen, headless, kurz, PLAN_BOGEN.md 4.3 und 9): Ablauf (schweben, zerspringen, Staub,
## zielen, Schuss, Kleidung kehrt zurueck), Ring rastet ein, nicht blockbar 100 Schaden, laedt X nicht, von selbst bei
## 5,0 s, unsichtbare Gegnerin: kein Einrasten, Mauer dazwischen: kein Einrasten und er steckt in der Wand,
## angreifbar waehrend der Ult, Tod in der Ult: Pfeil verfaellt.
## Aufruf: ... -s ../Quellen/bau/test_goldpfeil.gd            (Spielerin Frostschuetzin gegen Ritterin)
##         ... -s ../Quellen/bau/test_goldpfeil.gd -- puppe   (Uebungsgegnerin Flammenschuetzin nutzt Q gegen die Ritterin)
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

func frisch(f: Node3D, wo: Vector3) -> void:
	f.neu_anfangen()
	await takte(2)
	f._versetzen(wo)
	f.schutz = 0.0
	f.treffer_schutz = 0.0
	f.leben = 1000
	await takte(10)
	f.schutz = 0.0

## Kamera der Spielerin auf einen Punkt richten
func blick(f: Node3D, ziel: Vector3) -> void:
	var d := ziel - f.global_position
	f.kamera_yaw = atan2(-d.x, -d.z)
	f.kamera_pitch = -0.06

## Puppe still an einen Ort (ohne eigene Physik: sie bleibt, wo sie ist)
func puppe_hin(wo: Vector3, zu: Vector3) -> void:
	p.global_position = wo
	var d := zu - wo
	p.modell.rotation.y = atan2(d.x, d.z)
	p.schutz = 0.0
	p.treffer_schutz = 0.0
	p.leben = 1000
	p.unsichtbar_zeit = 0.0
	p.tarn = 0.0
	p._blitz_aus()

## Warten bis zur Ult-Zeit t (die Physik laeuft headless etwa in Echtzeit, aber nicht genau)
func bis(t: float, f: Node3D = null) -> void:
	var x: Node3D = f if f else s
	var n := 0
	while x.ult_zeit > 0.0 and x.ult_zeit < t and n < 2000:
		await physics_frame
		n += 1

func run() -> void:
	var nur_puppe := OS.get_cmdline_user_args().has("puppe")
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	SP.figur = "ritterin" if nur_puppe else ("flamme" if OS.get_cmdline_user_args().has("flamme") else "frost")
	SP.gegner_figur = "flamme" if nur_puppe else "ritterin"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	if nur_puppe:
		await puppe_test()
		quit()
		return
	p.set_physics_process(false)
	var u: Node = s.bogen_ult
	var huelle: MeshInstance3D = s.ult_effekt.huelle[0]
	var koerper: MeshInstance3D = s.ult_effekt.koerper

	# --- 1. Ablauf mit Klick, die Ritterin blockt (Goldpfeil geht trotzdem durch)
	await frisch(s, raum)
	puppe_hin(raum + Vector3(0, 0, -14), raum)
	p.blockt = true
	p.block_kraft = 1.0
	blick(s, p.global_position + Vector3.UP * 1.2)
	s.ult_ladung = s.ULT_ORBS
	s.x_ladung = 0
	s.ulti()
	print("T: Q gestartet %s, Ladung jetzt %d" % [s.ult_zeit > 0.0, s.ult_ladung])
	await bis(0.55)
	print("T: 0,55 s: Hoehe %.2f m, Kleidung %s, Risse-Material %s" % [s.modell.position.y, huelle.visible, huelle.get_surface_override_material(0) is ShaderMaterial])
	await bis(0.9)
	print("T: 0,9 s: Kleidung weg %s, zweiter Skin %s, Bogen erhoben %.2f" % [not huelle.visible, koerper.visible, s.bogen.halt])
	await bis(1.8)
	print("T: 1,8 s: Goldpfeil auf der Sehne %s (Goldnetz %s), Staub %d Teilchen, Aura %s (Groesse %.2f), Spannung %.2f" % [s.bogen.pfeil_hand.visible, s.bogen.pfeil_hand.mesh == u.gold_netz, u.staub_mm.visible_instance_count, u.aura.visible, u.aura.scale.x, s.bogen.spann])
	s.bogen_ult.klick() # zu frueh: nichts
	await bis(2.75)
	print("T: 2,75 s: frueher Klick ignoriert %s, Zielphase %s, eingerastet auf die Ritterin %s, Spannung %.2f" % [u.schuss_zeit < 0.0, u.zielt_jetzt(), u.ziel == p, s.bogen.spann])
	u.klick()
	var t_schuss: float = u.schuss_zeit
	var gp: Node3D = u.pfeil
	var n := 0
	while is_instance_valid(gp) and p.leben == 1000 and n < 600:
		await physics_frame
		n += 1
	print("T: Schuss bei %.2f s, Treffer nach %.2f s: Leben der blockenden Ritterin %d (100 Schaden), X-Ladung %d (bleibt 0)" % [t_schuss, n / 120.0, p.leben, s.x_ladung])
	var t_letzt: float = s.ult_zeit
	while s.ult_zeit > 0.0 and n < 900:
		t_letzt = s.ult_zeit
		await physics_frame
		n += 1
	var ende: float = t_letzt
	print("T: Ende %.2f s nach dem Schuss: Kleidung %s ohne Ult-Material %s, zweiter Skin aus %s, Hoehe %.2f, Bogen frei %s, normaler Pfeil %s" % [ende - t_schuss, huelle.visible, huelle.get_surface_override_material(0) == null, not koerper.visible, s.modell.position.y, not s.bogen.ult, s.bogen.pfeil_hand.mesh == s.bogen.pfeil_netz])

	# --- 2. Unsichtbare Gegnerin: kein Einrasten, Pfeil geht bei 5,0 s von selbst geradeaus (daneben gezielt)
	await frisch(s, raum)
	puppe_hin(raum + Vector3(0, 0, -14), raum)
	p.blockt = false
	p.unsichtbar_zeit = 6.0
	blick(s, p.global_position + Vector3.UP * 1.2)
	s.kamera_yaw += 0.22
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	await bis(3.5)
	var gesperrt_unsichtbar: bool = u.ziel != null
	p.unsichtbar_zeit = 0.0
	s.kamera_yaw -= 0.22 # jetzt waere sie sichtbar und in der Mitte: rastet ein
	await bis(3.8)
	var gesperrt_sichtbar: bool = u.ziel == p
	p.unsichtbar_zeit = 6.0
	s.kamera_yaw += 0.22
	await bis(4.2)
	await bis(5.2)
	var auto: float = u.schuss_zeit
	gp = u.pfeil
	n = 0
	while is_instance_valid(gp) and gp.steckt <= 0.0 and n < 400:
		await physics_frame
		n += 1
	print("T: Unsichtbar eingerastet %s, sichtbar eingerastet %s, wieder unsichtbar losgelassen %s; Schuss von selbst bei %.2f s, Leben %d (daneben), Pfeil steckt %s" % [gesperrt_unsichtbar, gesperrt_sichtbar, u.ziel == null or u.schuss_zeit >= 0.0, auto, p.leben, is_instance_valid(gp) and gp.steckt > 0.0])
	await bis(9.0)

	# --- 3. Mauer dazwischen: kein Einrasten, der Pfeil steckt in der Wand
	await frisch(s, raum)
	p.unsichtbar_zeit = 0.0
	var a: Vector3 = s.global_position + Vector3.UP * 1.4
	var wand := {}
	var wand_dir := Vector3.ZERO
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		var h: Dictionary = s.strahl(a, a + d * 25.0)
		if h and a.distance_to(h.position) > 3.0:
			wand = h
			wand_dir = d
			break
	if wand.is_empty():
		print("T: FEHLER keine Hauswand neben der Strasse gefunden")
	else:
		puppe_hin(wand.position + wand_dir * 2.5 + Vector3.DOWN * 1.2, s.global_position)
		blick(s, p.global_position + Vector3.UP * 1.2)
		s.ult_ladung = s.ULT_ORBS
		s.ulti()
		await bis(3.0)
		var hinter_wand: bool = u.ziel != null
		u.klick()
		gp = u.pfeil
		n = 0
		while is_instance_valid(gp) and gp.steckt <= 0.0 and n < 400:
			await physics_frame
			n += 1
		print("T: Mauer (%.1f m): eingerastet %s, Pfeil steckt in der Wand %s (%.2f m davor), Leben %d" % [a.distance_to(wand.position), hinter_wand, is_instance_valid(gp) and gp.steckt > 0.0, gp.global_position.distance_to(wand.position) if is_instance_valid(gp) else -1.0, p.leben])
		await bis(9.0)

	# --- 4. Angreifbar waehrend der Ult, Tod in der Ult: Pfeil verfaellt
	await frisch(s, raum)
	puppe_hin(raum + Vector3(0, 0, -14), raum)
	blick(s, p.global_position + Vector3.UP * 1.2)
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	await bis(1.5)
	var r1: String = s.treffer(p.global_position, 50, 0.0, false)
	var leben1: int = s.leben
	await bis(2.0)
	s.treffer(p.global_position, 2000, 0.0, false)
	await takte(3)
	print("T: Treffer in der Ult: %s, Leben %d; nach dem Tod: Ult aus %s, kein Schuss %s, Kleidung zurueck %s, Bogen frei %s" % [r1, leben1, s.ult_zeit <= 0.0 and not u.laeuft, u.schuss_zeit < 0.0, huelle.visible and huelle.get_surface_override_material(0) == null, not s.bogen.ult])
	# Kurz warten: direkt nach einem Tod in einer Ult beendet, meldet der Headless-Renderer "material is null"
	# (auch bei der Ritterin, nur ohne Grafikkarte)
	await warte(1.0)
	quit()

## Uebungsgegnerin (Flammenschuetzin) mit voller Q-Ladung gegen die stehende Ritterin
func puppe_test() -> void:
	await frisch(s, raum)
	s.set_physics_process(false)
	p.leben = 1000
	p._versetzen(raum + Vector3(0, 0, -16))
	await takte(10)
	p.schutz = 0.0
	p.ult_ladung = p.ULT_ORBS
	var n := 0
	while p.ult_zeit <= 0.0 and n < 1200:
		await physics_frame
		n += 1
	print("T: Puppe startet Q nach %.2f s: %s" % [n / 120.0, p.ult_zeit > 0.0])
	var leben_vor: int = s.leben
	n = 0
	while p.bogen_ult.schuss_zeit < 0.0 and p.ult_zeit > 0.0 and n < 1200:
		await physics_frame
		n += 1
	var gesperrt: bool = p.bogen_ult.ziel == s
	var t_schuss: float = p.bogen_ult.schuss_zeit
	var gp: Node3D = p.bogen_ult.pfeil
	n = 0
	while is_instance_valid(gp) and n < 600:
		await physics_frame
		n += 1
	print("T: Puppe schiesst bei %.2f s, eingerastet auf die Spielerin %s, Goldpfeil-Schaden %d" % [t_schuss, gesperrt, leben_vor - s.leben])