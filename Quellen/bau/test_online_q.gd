extends SceneTree
## Online-Test Goldpfeil (headless, zwei Instanzen ueber 127.0.0.1): Host spielt die Frostschuetzin und schiesst den
## Goldpfeil (Q) auf den Gast (Ritterin). Gast: sieht die Ult und den Pfeil, verliert 100 Leben.
## Aufruf: bash Quellen/bau/online.sh test_online_q.gd
## (Kopf von test_online.gd:) Host waehlt Whitechapel in der Lobby, Gast bekommt sie,
## Host startet, beide pruefen Karte, Startpunkte und Rundenbeginn. Im Duell: Host trifft mit einem Eispfeil, Gast
## mit einem Feuerpfeil (zustand.gd): beide Seiten muessen dasselbe zeigen, Brandschaden zaehlt nur bei der Getroffenen.
## Aufruf: bash Quellen/bau/online.sh
var m
var netz
var rolle := "host"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func zeige(t: String) -> void:
	var K = load("res://karten.gd")
	var s = m.get_node("Spielerin")
	var g = m.get_node_or_null("Gegnerin")
	print("T: %s %s aktiv %s laedt '%s' netz.karte '%s' Spielerin %s Gegnerin %s Runde %s online %s" % [rolle, t, K.aktiv, m.karte_laedt(), netz.karte, s.global_position,
		g.global_position if g else Vector3.ZERO, m.sync.runde if m.sync else -1, m.online])

func zustand_zeigen() -> void:
	var s = m.get_node("Spielerin")
	var g = m.get_node_or_null("Gegnerin")
	print("T: %s Zustand: selbst '%s' Leben %d, Gegnerin (Kopie) '%s' Leben %d" % [rolle, s.zustand_fx.phase, s.leben, g.zustand_fx.phase if g else "-", g.leben if g else -1])

## Pfeil der Art a trifft die Gegnerin (Netz-Kopie: die Getroffene entscheidet auf ihrer Seite)
func pfeil_auf_gegnerin(a: String, schaden: int) -> void:
	var s = m.get_node("Spielerin")
	var g = m.get_node_or_null("Gegnerin")
	if g == null:
		print("T: %s FEHLER keine Gegnerin" % rolle)
		return
	g.schutz = 0.0
	print("T: %s %spfeil auf die Gegnerin: %s" % [rolle, a, g.treffer(s.global_position, schaden, 0.0, false, a, g.global_position + Vector3.UP * 1.2)])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	rolle = args[0] if args.size() > 0 else "host"
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	var SP = load("res://spielerin.gd")
	SP.figur = "frost" if rolle == "host" else "ritterin"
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
		zeige("im duell")
		# Goldpfeil: Q, Ring rastet auf die Netz-Kopie der Gegnerin ein, Klick
		var s = m.get_node("Spielerin")
		var g = m.get_node_or_null("Gegnerin")
		var d: Vector3 = g.global_position - s.global_position
		s.kamera_yaw = atan2(-d.x, -d.z)
		s.kamera_pitch = -0.04
		s.ult_ladung = s.ULT_ORBS
		s.ulti()
		var n := 0
		while s.ult_zeit > 0.0 and s.ult_zeit < 2.9 and n < 2000:
			await physics_frame
			n += 1
		print("T: host Goldpfeil: Zielphase %s, eingerastet auf die Gegnerin %s (%.1f m)" % [s.bogen_ult.zielt_jetzt(), s.bogen_ult.ziel == g, d.length()])
		s.bogen_ult.klick()
		await warte(2.0)
		print("T: host nach dem Schuss: Ult aus %s, Gegnerin (Kopie) Leben %d" % [s.ult_zeit <= 0.0, g.leben])
		await warte(1.5)
		zeige("ende")
	else:
		await warte(1.5)
		netz.direkt_beitreten("127.0.0.1")
		await warte(1.0)
		await warte(11.5)
		zeige("im duell")
		var s = m.get_node("Spielerin")
		var g = m.get_node_or_null("Gegnerin")
		var leben0: int = s.leben
		var ult_gesehen := false
		var pfeil_gesehen := false
		var nach_bersten := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000:
			await process_frame
			if g and g.bogen_ult and g.bogen_ult.laeuft:
				ult_gesehen = true
				if g.ult_effekt.koerper.visible:
					nach_bersten = true
				if is_instance_valid(g.bogen_ult.pfeil):
					pfeil_gesehen = true
		print("T: gast sieht: Goldpfeil-Ult %s, zweiter Skin %s, Pfeil zum Ansehen %s, eigene Leben %d -> %d (Goldpfeil 100), Ult der Kopie wieder aus %s" % [ult_gesehen, nach_bersten, pfeil_gesehen, leben0, s.leben, not g.bogen_ult.laeuft])
		zeige("ende")
	quit()