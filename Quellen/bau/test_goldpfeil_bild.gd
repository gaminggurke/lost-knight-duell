extends SceneTree
## Bilder vom Goldpfeil (Q der Bogenschuetzinnen, GPU): schweben und Risse, Zerspringen, Goldstaub in den Pfeil, Aura,
## Spielansicht mit eingerastetem Ring, Pfeil im Flug, Einschlag, Kleidung kehrt zurueck, Pfeil im Boden.
## Aufruf ueber goldpfeil_bild.sh -> /tmp/opencode/goldpfeil_bild/   (Argumente: Ordner, Figur)
var m
var s
var p
var cam: Camera3D
var ordner := ""
var f := "frost"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(name: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [ordner, f, name], 0.88)
	print("T: bild ", f, "_", name, " bei ", snappedf(s.ult_zeit, 0.01))

## Bis zur Ult-Zeit t warten (die Physik kann auf der GPU hinter der echten Zeit liegen)
func bis(t: float) -> void:
	var n := 0
	while s.ult_zeit > 0.0 and s.ult_zeit < t and n < 4000:
		await process_frame
		n += 1

## Eigene Kamera auf sie: vor ihr (in ihrer Blickrichtung), etwas seitlich
func nah(abstand: float, seite: float, hoehe: float, ziel_hoehe := 1.2) -> void:
	cam.make_current()
	m.hud.visible = false
	var vor: Vector3 = s.modell.global_basis.z.normalized()
	var re: Vector3 = -s.modell.global_basis.x.normalized()
	var z: Vector3 = s.modell.global_position + Vector3.UP * ziel_hoehe
	cam.global_position = z + vor * abstand + re * seite + Vector3.UP * hoehe
	cam.look_at(z + vor * 0.25, Vector3.UP)

func spiel_ansicht() -> void:
	s.kamera.make_current()
	m.hud.visible = true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	f = args[1] if args.size() > 1 else "frost"
	var S = load("res://spielerin.gd")
	S.figur = f
	S.gegner_figur = "ritterin"
	var K = load("res://karten.gd")
	K.fest = "whitechapel" # lange freie Strasse: die Ritterin ist frei zu sehen
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.fov = 42.0
	root.add_child(cam)
	m.menue._los()
	await warte(1.2)
	s = m.get_node("Spielerin")
	p = m.puppe
	p.set_physics_process(false)
	var start := Vector3(8, 0.05, 57)
	s._versetzen(start)
	p.global_position = Vector3(8, -0.09, 41)
	p.modell.rotation.y = 0.0
	p.schutz = 0.0
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.05
	s.bogen.maus_pruefen = false
	await warte(1.0)
	s.schutz = 0.0
	nah(2.6, 0.5, 0.15)
	await warte(0.2)
	await bild("0_vorher")
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	await bis(0.42)
	nah(2.6, 0.5, 0.15)
	await bild("1_risse")
	await bis(0.72)
	nah(3.0, 0.6, 0.2)
	await bild("2_zerspringt")
	await bis(1.75)
	nah(1.9, -0.55, 0.15, 1.3)
	await bild("3_staub")
	await bis(2.5)
	nah(2.2, -0.7, 0.1, 1.35)
	await bild("4_aura")
	await bis(2.95)
	spiel_ansicht()
	await warte(0.25)
	await bild("5_ring")
	s.bogen_ult.klick()
	var gp: Node3D = s.bogen_ult.pfeil
	await warte(0.10)
	await bild("6_flug")
	var n := 0
	while is_instance_valid(gp) and n < 400:
		await process_frame
		n += 1
	cam.make_current()
	m.hud.visible = false
	cam.global_position = p.global_position + Vector3(3.2, 1.6, 2.6)
	cam.look_at(p.global_position + Vector3.UP * 1.1, Vector3.UP)
	await bild("7_einschlag")
	await bis(s.bogen_ult.schuss_zeit + 0.42)
	nah(2.6, 0.5, 0.15)
	await bild("8_rueckkehr")
	while s.ult_zeit > 0.0:
		await process_frame
	await warte(0.3)
	nah(2.6, 0.5, 0.15)
	await bild("9_danach")
	# Zweiter Goldpfeil schraeg in den Boden (kein Ziel): Funken und Risse
	s.kamera_yaw = 0.9
	s.kamera_pitch = -0.55
	await warte(0.5)
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	await bis(2.7)
	s.bogen_ult.klick()
	gp = s.bogen_ult.pfeil
	n = 0
	while is_instance_valid(gp) and gp.steckt <= 0.0 and n < 400:
		await process_frame
		n += 1
	if is_instance_valid(gp):
		var q: Vector3 = gp.global_position
		cam.make_current()
		m.hud.visible = false
		cam.global_position = q + Vector3(1.8, 1.4, 1.8)
		cam.look_at(q, Vector3.UP)
		await warte(0.05)
		await bild("10_boden")
		await warte(0.9)
		await bild("11_boden_danach")
	print("T: bilder fertig")
	quit()