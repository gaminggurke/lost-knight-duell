extends SceneTree
## Vorstellungsvideo einer Bogenschuetzin (GPU, --write-movie mit Ton): Spannen und Schuss, Kopftreffer, drei Dashes
## (links, vor, Salto), Flug mit Schuss aus der Luft, Goldpfeil (Q) und Eis- bzw. Feuerpfeil (X) auf die
## Uebungsgegnerin. Aufruf ueber video_bogen.sh <frost|flamme>
var m
var s
var p
var cam: Camera3D
var t := 0.0
var bereit := false
var tasten := {}
var schritte := {}
var start := Vector3(10.5, 0.05, 50)
var gegner_platz := Vector3(8, -0.09, 41) # gut 9 m vor ihr: Treffer gut zu sehen
var k_pos := Vector3.ZERO # Kamera gleitet zu ihrem Ziel
var k_ziel := Vector3.ZERO
var blitz_t := 0.0
var q_klick := false

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func einmal(n: String, wann: float, bedingung := true) -> bool:
	if t >= wann and bedingung and not schritte.has(n):
		schritte[n] = true
		return true
	return false

func taste(k: Key, an: bool) -> void:
	if tasten.get(k, false) == an:
		return
	tasten[k] = an
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)

func brust(f: Node3D) -> Vector3:
	return f.global_position + Vector3.UP * (1.2 + f.modell.position.y)

## Bogen auf die Uebungsgegnerin richten (Brust oder Kopf, mit Ausgleich fuer die Schwerkraft)
func zielen(kopf := false) -> void:
	var b = s.bogen
	b.maus_pruefen = false
	b.ziel_von_aussen = true
	var zp: Vector3 = p.kopf_mitte() if kopf else brust(p)
	var auge: Vector3 = s.global_position + Vector3.UP * 1.45
	var flug := auge.distance_to(zp) / 45.0
	b.ziel = zp + Vector3.UP * (0.5 * b.PFEIL.SCHWERE * flug * flug)
	var d: Vector3 = p.global_position - s.global_position
	s.kamera_yaw = atan2(-d.x, -d.z)
	s.kamera_pitch = -0.04

## Blickrichtung der Schuetzin (waagerecht)
func vorn() -> Vector3:
	var v: Vector3 = s.modell.global_basis.z
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else Vector3.FORWARD

## Kameraziel: um sie herum (Winkel 0 = vor ihr), ueber die Schulter, oder fest
func um(winkel: float, abstand: float, hoehe: float, ziel_hoehe := 1.15) -> Array:
	var z: Vector3 = s.global_position + Vector3.UP * (ziel_hoehe + s.modell.position.y)
	return [z + vorn().rotated(Vector3.UP, winkel) * abstand + Vector3.UP * hoehe, z]

func schulter() -> Array:
	var v := vorn()
	var r := v.cross(Vector3.UP) # ihre rechte Seite
	var pos: Vector3 = s.global_position + Vector3.UP * (1.7 + s.modell.position.y) + r * 0.6 - v * 2.4 # ueber die rechte Schulter
	return [pos, brust(p)]

func _process(delta: float) -> bool:
	if not bereit:
		return false
	t += delta
	var b = s.bogen
	# Aufleuchten der Uebungsgegnerin abklingen lassen (sie hat keine Physik)
	if not p._blitz_teile.is_empty():
		blitz_t += delta
		if blitz_t > 0.18:
			p._blitz_aus()
			blitz_t = 0.0
	# --- Ablauf
	if einmal("z1", 1.6): zielen(); b.spannen(true)
	if einmal("s1", 2.45): b.spannen(false)
	if einmal("z2", 3.1): zielen(true); b.spannen(true)
	if einmal("s2", 3.95): b.spannen(false)
	if einmal("d1", 4.9): s.kamera_yaw = 0.0; s._dash_start(Vector3.LEFT)
	if einmal("d2", 5.5): s._dash_start(Vector3.FORWARD)
	if einmal("d3", 6.1): s._dash_start(Vector3.BACK)
	if einmal("f1", 7.3): taste(KEY_SPACE, true)
	if einmal("f2", 9.6): zielen(); b.spannen(true)
	if einmal("f3", 10.45): b.spannen(false)
	if einmal("f4", 10.9): taste(KEY_SPACE, false)
	if einmal("q", 13.2, s.boden and s.dash_zeit <= 0.0):
		zielen()
		b.ziel_von_aussen = false
		s.ult_ladung = s.ULT_ORBS
		s.ulti()
	if schritte.has("q") and not q_klick and s.ult_zeit >= 3.4:
		q_klick = true
		s.bogen_ult.klick()
	if einmal("x", 20.0, s.ult_zeit <= 0.0 and schritte.has("q")):
		s.x_ladung = s.X_LADUNG
		s.x_faehigkeit()
	if einmal("xz", 20.4, schritte.has("x")): zielen(); b.spannen(true)
	if einmal("xs", 21.25, schritte.has("xz")): b.spannen(false)
	# --- Kamera
	var soll: Array
	if t < 1.6:
		soll = um(0.45 + t * 0.25, 3.4, 0.2)
	elif t < 4.6:
		soll = schulter()
	elif t < 7.1:
		soll = [Vector3(8.5, 2.6, 57.0), s.global_position + Vector3.UP * 1.0] # von hinten oben, die Uebungsgegnerin im Hintergrund
	elif t < 12.6:
		soll = um(PI * 0.62, 4.8, 0.5, 1.2)
	elif not schritte.has("q") or (s.ult_zeit > 0.0 and s.ult_zeit < 2.5):
		soll = um(0.35, 3.3, 0.1, 1.3)
	elif s.ult_zeit > 0.0 and not q_klick:
		soll = schulter()
	elif t < 20.0 or not schritte.has("xz"):
		if not schritte.has("x"):
			soll = [p.global_position + Vector3(3.2, 1.6, 3.6), brust(p)]
		else:
			soll = schulter()
	elif not schritte.has("xs") or t < 21.5:
		soll = schulter()
	else:
		soll = [p.global_position + Vector3(2.6, 1.3, 3.2), p.global_position + Vector3.UP * 1.0]
	var w := 1.0 - exp(-5.0 * delta)
	k_pos = k_pos.lerp(soll[0], w)
	k_ziel = k_ziel.lerp(soll[1], w)
	cam.global_position = k_pos
	if k_pos.distance_to(k_ziel) > 0.05:
		cam.look_at(k_ziel, Vector3.UP)
	if t > 25.0:
		print("T: fertig, Gegnerin Leben %d, Zustand '%s'" % [p.leben, p.zustand_fx.phase])
		return true
	return false

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var S = load("res://spielerin.gd")
	S.figur = args[0] if args.size() > 0 else "flamme"
	S.gegner_figur = "ritterin"
	load("res://karten.gd").fest = "whitechapel"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	m.menue._los()
	# Uebungsgegnerin sofort anhalten: sonst beginnt sie vielleicht eine Attacke, deren Bilder (z. B. der Bannkreis
	# der E-Attacke) dann stehen bleiben
	p = m.puppe
	p.set_physics_process(false)
	await warte(1.5)
	s = m.get_node("Spielerin")
	# Steuerungshinweis oben (main.gd _hinweis) fuers Video ausblenden, Text ins Log
	for l: Label in m.find_children("*", "Label", true, false):
		if l.text.begins_with("W A S D"):
			print("T: Hinweis: ", l.text.replace("\n", " / "))
			l.visible = false
	p.global_position = gegner_platz
	p.modell.rotation.y = 0.0 # schaut zur Schuetzin (+z)
	p.schutz = 0.0
	s._versetzen(start)
	s.kamera_yaw = 0.0
	s.kamera_pitch = -0.04
	s.modell.rotation.y = PI
	m.hud.visible = false
	cam = Camera3D.new()
	cam.fov = 50.0
	root.add_child(cam)
	var a := um(0.45, 3.4, 0.2)
	k_pos = a[0]
	k_ziel = a[1]
	cam.global_position = k_pos
	cam.look_at(k_ziel, Vector3.UP)
	cam.make_current()
	await warte(1.2)
	p.schutz = 0.0
	a = um(0.45, 3.4, 0.2)
	k_pos = a[0]
	k_ziel = a[1]
	# Bildnummer des Starts: video_bogen.sh schneidet das Video ab hier (Menue und Ladebild weg)
	print("T: start ", s.art, " gegen ", p.art, " bild ", Engine.get_frames_drawn())
	bereit = true