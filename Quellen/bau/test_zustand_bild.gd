extends SceneTree
## Bilder von Eis- und Feuerpfeil (GPU) auf Ritterin und Daemonin: Eis waechst, gefroren, zerspringt, Kleidung waechst
## nach; Feuer frisst sich von der Trefferstelle aus, Flammen, Nachwachsen; dazu die Spielansicht mit gesperrtem Flug.
## Aufruf ueber zustand_bild.sh -> /tmp/opencode/zustand_bild/
var m
var s
var p
var cam: Camera3D
var ordner := ""

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(name: String) -> void:
	if p and is_instance_valid(p):
		p._blitz_aus() # Brandschaden laesst sie aufleuchten, ohne Physik klingt das nicht ab
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [ordner, name], 0.88)
	print("T: bild ", name)

func blick(winkel: float, r: float, hoehe: float) -> void:
	cam.make_current()
	m.hud.visible = false
	var z: Vector3 = p.global_position + Vector3.UP * 1.05
	cam.global_position = z + Vector3(sin(deg_to_rad(winkel)), 0, cos(deg_to_rad(winkel))) * r + Vector3.UP * hoehe
	cam.look_at(z, Vector3.UP)

func gegner(f: String, start: Vector3) -> void:
	var S = load("res://spielerin.gd")
	S.gegner_figur = f
	m._puppe_neu()
	await warte(0.6)
	p = m.puppe
	p.set_physics_process(false)
	p.schutz = 0.0
	p.global_position = start + Vector3(0, 0, -9)
	p.modell.rotation.y = 0.0
	await warte(0.6)

func ablauf(f: String, start: Vector3) -> void:
	var brust := func() -> Vector3: return p.global_position + Vector3.UP * 1.2
	# Eis
	await gegner(f, start)
	blick(20.0, 2.9, 0.1)
	await warte(0.3)
	await bild(f + "_0_vorher")
	p.treffer(p.global_position + Vector3(0, 1.2, 9), 20, 0.0, false, "eis", brust.call())
	p._blitz_aus() # ohne Physik klingt das Aufleuchten nicht ab
	await warte(0.25)
	await bild(f + "_1_eis_waechst")
	await warte(0.95)
	await bild(f + "_2_eis_gefroren")
	blick(-35.0, 2.6, 0.4)
	await warte(0.2)
	await bild(f + "_3_eis_nah")
	blick(20.0, 3.2, 0.1)
	while p.zustand_fx.phase == "eis":
		await process_frame
	await warte(0.1)
	await bild(f + "_4_eis_zerspringt")
	await warte(1.8)
	await bild(f + "_5_eis_waechst_nach")
	await warte(3.0)
	# Feuer (Treffer an der Brust, etwas seitlich)
	await gegner(f, start)
	blick(20.0, 2.9, 0.1)
	p.treffer(p.global_position + Vector3(0, 1.2, 9), 15, 0.0, false, "feuer", brust.call() + p.modell.global_basis.x * 0.08)
	p._blitz_aus()
	await warte(0.55)
	await bild(f + "_6_feuer_brennt")
	await warte(0.9)
	await bild(f + "_7_feuer_frisst")
	await warte(2.6)
	blick(-30.0, 2.7, 0.3)
	await warte(0.1)
	await bild(f + "_8_feuer_flammen")
	blick(20.0, 2.9, 0.1)
	while p.zustand_fx.phase == "brennt":
		await process_frame
	await warte(1.6)
	await bild(f + "_9_feuer_waechst_nach")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	ordner = args[0]
	var S = load("res://spielerin.gd")
	S.figur = "frost"
	S.gegner_figur = "ritterin"
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.fov = 45.0
	root.add_child(cam)
	m.menue._los()
	await warte(1.2)
	s = m.get_node("Spielerin")
	var start: Vector3 = K.k().start
	s._versetzen(start)
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.12
	s.bogen.maus_pruefen = false
	var liste: PackedStringArray = (args[1] if args.size() > 1 else "ritterin,daemon").split(",") # Figuren der Getroffenen
	for f in liste:
		await ablauf(f, start)
	# Spielansicht: die Schuetzin selbst ist eingefroren (Flug gesperrt im Fluegelfeld unten)
	p.global_position = start + Vector3(0, 0, -30)
	s._versetzen(start)
	s.schutz = 0.0
	await warte(0.5)
	s.treffer(s.global_position + Vector3(0, 1.2, -6), 20, 0.0, false, "eis", s.global_position + Vector3.UP * 1.2)
	s.kamera.make_current()
	m.hud.visible = true
	await warte(1.2)
	await bild("spiel_eis_hud")
	print("T: bilder fertig")
	quit()
