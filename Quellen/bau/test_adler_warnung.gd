extends SceneTree
## Adler-Warnung fuer Bogenschuetzinnen: Der Adler der Uebungsgegnerin greift an, die Warnung muss sofort da sein
## (nicht erst 0,5 s vor dem Aufprall). Bild mit HUD. Aufruf: bash Quellen/bau/adler_warnung.sh <figur>
var m
var ad
var ordner := ""
const WARTET := 1
const ANGRIFF := 3

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var a := OS.get_cmdline_user_args()
	ordner = a[0]
	var SP = load("res://spielerin.gd")
	SP.figur = a[1] if a.size() > 1 else "frost"
	SP.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	m.menue._los()
	await warte(1.5)
	var s = m.get_node("Spielerin")
	var p = m.puppe
	ad = m.adler
	var raum := Vector3(8, 0.05, 50)
	s._versetzen(raum)
	s.schutz = 0.0
	p.set_physics_process(false)
	p.global_position = raum + Vector3(0, -0.05, -14)
	await warte(0.5)
	ad.zuruecksetzen()
	ad.platz = p.global_position + Vector3(1.2, 0, 0.5)
	ad.zustand = WARTET
	ad.pos = ad._kreis_punkt()
	ad.vogel.visible = true
	ad.rekrutieren(p)
	await warte(1.0)
	ad.angreifen()
	while ad.zustand == ANGRIFF and ad.flug_zeit < 0.25:
		await process_frame
	print("T: %s Angriff seit %.2f s, Ziel ist sie %s, Warnung %s (alt erst ab %.2f s)" % [SP.figur, ad.flug_zeit, ad.ziel == s, ad._warnen(), ad.ANLAUF + ad.KURVE + ad.STURZ - ad.WARNUNG])
	await process_frame
	root.get_texture().get_image().save_jpg("%s/warnung_%s.jpg" % [ordner, SP.figur], 0.88)
	quit()
