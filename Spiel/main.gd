extends Node3D
## Duell-Fassung: Karte, Licht, eine Kaempferin. Gegner kommen spaeter als zweite Figur (Mehrspieler).

const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
const START := Vector3(0, 0.1, 0)
# Warme Lampen im Hof
const LAMPEN: Array[Vector3] = [
	Vector3(-3.2, 3.2, 2), Vector3(3.2, 3.2, -10), Vector3(0, 3.4, -26),
	Vector3(-16, 3.2, 18), Vector3(18, 3.2, 18), Vector3(9.5, 21, 15.5), Vector3(19, 21, 15.5)]
var hud: CanvasLayer
var menue: CanvasLayer
var menue_kamera: Camera3D
var erster_start := true

func _ready() -> void:
	add_child(TON.new())
	var karte: Node3D = load("res://modelle/karte.glb").instantiate()
	add_child(karte)
	_oberflaechen(karte)
	preload("res://obergeschoss.gd").bauen(karte)
	_kollision(karte)
	_licht()
	$Spielerin.start(START)
	_spiel()

func _spiel() -> void:
	hud = preload("res://hud.gd").new()
	hud.spielerin = $Spielerin
	add_child(hud)
	$Spielerin.verletzt.connect(func(): hud.puls = 1.0)
	$Spielerin.gestorben.connect(_verloren)
	hud.visible = false
	menue = preload("res://menue.gd").new()
	menue.hud = hud
	add_child(menue)
	menue.spielen.connect(_los)
	menue.hauptmenue.connect(_hauptmenue)
	menue_kamera = Camera3D.new()
	menue_kamera.fov = 42
	menue_kamera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(menue_kamera)
	_hauptmenue()
	menue.start_zeigen()

## Feinere Oberflaechen: Normal- und Rauheitskarten (aus karte_maps.sh), Metall glaenzt
const FLAECHEN := {
	"Tiles_Concrete_Worn": ["boden", 0.9],
	"ConcretePlanksWorn_00": ["wand", 0.5],
	"ConcreteDirty": ["dreck", 0.9],
}

func _oberflaechen(karte: Node3D) -> void:
	for x: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count():
			var s := x.mesh.surface_get_material(i) as StandardMaterial3D
			if s == null:
				continue
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if FLAECHEN.has(s.resource_name):
				var f: Array = FLAECHEN[s.resource_name]
				s.normal_enabled = true
				s.normal_texture = load("res://modelle/karte_N_%s.png" % f[0])
				s.normal_scale = f[1]
				s.roughness_texture = load("res://modelle/karte_R_%s.png" % f[0])
				s.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
				s.roughness = 1.0
			elif s.resource_name.begins_with("RustPlates"):
				s.metallic = 0.55
				s.roughness = 0.5

func _kollision(karte: Node3D) -> void:
	# Punkte in Weltkoordinaten umrechnen: Die Physik vertraegt keine skalierten Koerper.
	var koerper := StaticBody3D.new()
	add_child(koerper)
	for m: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		var punkte := m.global_transform * m.mesh.get_faces()
		if punkte.is_empty():
			continue
		var form := ConcavePolygonShape3D.new()
		form.backface_collision = true
		form.set_faces(punkte)
		var c := CollisionShape3D.new()
		c.shape = form
		koerper.add_child(c)

func _licht() -> void:
	var hinter := preload("res://hintergrund.gd")
	add_child(hinter.new())
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = hinter.himmel()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.15
	e.ssao_enabled = true
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.fog_enabled = true
	e.fog_light_color = Color(0.60, 0.64, 0.66)
	e.fog_density = 0.003
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-58, 35, 0)
	sonne.light_color = Color(1.0, 0.93, 0.82)
	sonne.light_energy = 1.5
	sonne.shadow_enabled = true
	sonne.directional_shadow_max_distance = 60.0
	add_child(sonne)
	# Spiegelungen der Umgebung (einmal aufgenommen)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(90, 50, 90)
	probe.position = Vector3(5, 8, 0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 120.0
	probe.intensity = 0.8
	add_child(probe)
	GRAFIK.einrichten(get_viewport(), e, sonne)
	for p in LAMPEN:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.86, 0.62)
		l.light_energy = 2.5
		l.omni_range = 11.0
		add_child(l)

func _hinweis() -> void:
	var c := CanvasLayer.new()
	add_child(c)
	var t := Label.new()
	t.text = "W A S D  laufen    Shift  schnell    Leertaste  springen, halten: fliegen    Linksklick  Angriff    Rechtsklick  Schild    E  besondere Attacke    Q  Ult    Esc  Maus frei    F11  Vollbild"
	t.position = Vector2(20, 14)
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_outline_color", Color.BLACK)
	t.add_theme_constant_override("outline_size", 6)
	c.add_child(t)
	var tw := create_tween()
	tw.tween_interval(12.0)
	tw.tween_property(t, "modulate:a", 0.0, 2.0)

# ---------------------------------------------------------------- Ablauf
func _zuruecksetzen() -> void:
	TON.stille()
	hud.ausblenden()
	hud.puls = 0.0
	$Spielerin.neu_anfangen()

func _hauptmenue() -> void:
	_zuruecksetzen()
	TON.musik("musik_menue")
	hud.visible = false
	$Spielerin.steuerbar = false
	$Spielerin.modell.rotation.y = 0.35
	menue_kamera.make_current()

func _los() -> void:
	_zuruecksetzen()
	TON.musik("musik_kampf")
	hud.visible = true
	$Spielerin.steuerbar = true
	$Spielerin.kamera_yaw = 0.0
	$Spielerin.kamera_pitch = -0.15
	$Spielerin.kamera.make_current()
	# Training: allein auf der Karte, Ult gleich bereit zum Ausprobieren
	$Spielerin.ult_ladung = $Spielerin.ULT_KILLS
	hud.melden("Training", "Hier kommt später das Duell gegen den zweiten Kämpfer")
	if erster_start:
		erster_start = false
		_hinweis()

func _verloren() -> void:
	var sturz: bool = $Spielerin.abgestuerzt
	await get_tree().create_timer(1.8 if sturz else 2.4, false).timeout
	if not $Spielerin.lebt() and menue.zustand == menue.SPIEL:
		TON.musik("musik_menue")
		menue.ende_zeigen("Besiegt", "Du bist in den Abgrund gestürzt." if sturz else "Du hast keine Lebenskraft mehr.")

func _process(_delta: float) -> void:
	if menue_kamera and menue_kamera.current:
		# Langsame Fahrt vor der Figur, sie steht dabei rechts im Bild
		var t := Time.get_ticks_msec() * 0.001
		var w := 0.35 + 0.22 * sin(t * 0.18)
		var m: Vector3 = $Spielerin.global_position + Vector3.UP * 0.98
		menue_kamera.global_position = m + Vector3(sin(w), 0.10 + 0.05 * sin(t * 0.23), cos(w)) * 3.3
		menue_kamera.look_at(m)
		menue_kamera.global_position -= menue_kamera.global_basis.x * 0.75
