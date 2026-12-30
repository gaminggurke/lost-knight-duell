extends SceneTree
## Adler abschiessen (PLAN_BOGEN.md 4.5, headless, kurz): ein echter Pfeil holt den angreifenden Adler herunter (er
## trudelt zu Boden, kein Schaden beim Opfer), der eigene Pfeil trifft den eigenen Adler nicht, online kommt "ab" von
## der Seite des Opfers, die Uebungsgegnerin (Bogen) schiesst einen angreifenden Adler ab.
## Aufruf: ... -s ../Quellen/bau/test_adler_pfeil.gd
var m
var s
var p
var ad
var raum := Vector3(8, 0.05, 50)
const WARTET := 1
const ANGRIFF := 3
const FERTIG := 4
const ABSTURZ := 5

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func takte(n: int) -> void:
	for i in n:
		await physics_frame

## Adler sofort neben f hinsetzen und f gehoeren lassen
func adler_fuer(f: Node3D) -> void:
	ad.zuruecksetzen()
	ad.platz = f.global_position + Vector3(1.2, 0, 0.5)
	ad.winkel = 0.0
	ad.zustand = WARTET
	ad.pos = ad._kreis_punkt()
	ad.vogel.visible = true
	ad.rekrutieren(f)
	await warte(1.0)

## Echter Pfeil von f genau auf den Adler (sehr schnell, damit er ihn sicher erreicht)
func schuss_auf_adler(f: Node3D) -> void:
	var pf = load("res://pfeil.gd").new()
	m.add_child(pf)
	var start: Vector3 = f.global_position + Vector3.UP * 1.4
	var ziel: Vector3 = ad.pos + ad.geschw * (start.distance_to(ad.pos) / 150.0)
	var d: Vector3 = (ziel - start).normalized()
	pf.starten(f, start, d * 150.0, "", 10, 25, true, f.bogen.pfeil_netz)

func bis_flug(t: float) -> void:
	var n := 0
	while ad.zustand == ANGRIFF and ad.flug_zeit < t and n < 1000:
		await process_frame
		n += 1

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	SP.figur = "frost"
	SP.gegner_figur = "flamme"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	ad = m.adler
	s._versetzen(raum)
	s.schutz = 0.0
	p.bogen.abbrechen() # kein halb gespannter Pfeil von vorher
	p.set_physics_process(false)
	p.global_position = raum + Vector3(0, -0.05, -12)
	p.schutz = 0.0
	p._blitz_aus()
	await takte(10)

	# 1) Adler der Uebungsgegnerin greift die Spielerin an, sie schiesst ihn ab
	await adler_fuer(p)
	s.leben = 1000
	var los: bool = ad.angreifen()
	await bis_flug(1.1)
	var flug: float = ad.flug_zeit
	schuss_auf_adler(s)
	var n0 := 0
	while ad.zustand == ANGRIFF and n0 < 24:
		await physics_frame
		n0 += 1
	var ab: bool = ad.zustand == ABSTURZ
	var hoehe: float = ad.pos.y
	var t0 := Time.get_ticks_msec()
	while ad.zustand == ABSTURZ and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	var fall := (Time.get_ticks_msec() - t0) / 1000.0
	await warte(1.0)
	print("T: 1 Angriff %s, Pfeil bei %.2f s Flug: abgeschossen %s (Hoehe %.1f m), Meldung '%s', am Boden nach %.2f s, weg %s, Leben der Spielerin %d (1000)" % [los, flug, ab, hoehe, ad.hinweis, fall, ad.zustand == FERTIG and not ad.vogel.visible, s.leben])

	# 2) Eigener Adler: der eigene Pfeil fliegt durch, online kommt "ab" von der Seite des Opfers
	p.leben = 1000
	p.schutz = 0.0
	await adler_fuer(s)
	los = ad.angreifen()
	var opfer_ok: bool = ad.ziel == p
	await bis_flug(1.1)
	schuss_auf_adler(s)
	await takte(6)
	var weiter: bool = ad.zustand == ANGRIFF
	ad.netz_urteil("ab")
	await takte(3)
	var ab2: bool = ad.zustand == ABSTURZ
	var meldung: String = ad.hinweis
	await warte(3.5)
	print("T: 2 eigener Adler: Angriff %s auf die Gegnerin %s, eigener Pfeil fliegt durch %s, online 'ab' -> Absturz %s, Meldung '%s', danach weg %s, Gegnerin Leben %d (1000)" % [los, opfer_ok, weiter, ab2, meldung, ad.zustand == FERTIG, p.leben])

	# 3) Uebungsgegnerin (Flammenschuetzin, Bogen) schiesst den Adler der Spielerin ab
	var treffer := 0
	for versuch in 3:
		s._versetzen(raum)
		p.global_position = raum + Vector3(0, -0.05, -14)
		p.leben = 1000
		p.schutz = 0.0
		p.treffer_schutz = 0.0
		p.set_physics_process(true)
		await adler_fuer(s)
		ad.angreifen()
		var n := 0
		var zuletzt := 0.0
		var abstand := 0.0
		while ad.zustand == ANGRIFF and n < 2000:
			p.puppe_adler = 1 # diesmal bemerkt sie ihn sicher
			zuletzt = ad.flug_zeit
			abstand = ad.pos.distance_to(p.global_position + Vector3.UP * 1.2)
			await process_frame
			n += 1
		var erg := "abgeschossen nach %.2f s Flug, %.1f m vor ihr" % [zuletzt, abstand] if ad.zustand == ABSTURZ else "nicht (Zustand %d)" % ad.zustand
		if ad.zustand == ABSTURZ:
			treffer += 1
		await warte(0.3)
		print("T: 3.%d Uebungsgegnerin: Adler %s, ihr Leben %d" % [versuch + 1, erg, p.leben])
		p.set_physics_process(false)
		while ad.zustand == ABSTURZ:
			await process_frame
	print("T: 3 Uebungsgegnerin trifft %d von 3" % treffer)
	await warte(0.5)
	quit()