extends Node3D
## Licht und Stimmung der Karte: tief stehende Abendsonne, Himmel und Dunst (hintergrund.gd),
## Lichtschaechte (volumetrischer Nebel ab Grafikstufe Hoch), Fackeln an den Ruinenwaenden und
## schwebende Glut um die Kamera. Wird von main.gd (_licht) als Knoten angelegt.

const GRAFIK := preload("res://grafik.gd")
const HINTERGRUND := preload("res://hintergrund.gd")
# Warme Lichter im Hof: dort sucht sich je eine Fackel die naechste Wand
const LAMPEN: Array[Vector3] = [
	Vector3(-3.2, 3.2, 2), Vector3(3.2, 3.2, -10), Vector3(0, 3.4, -26),
	Vector3(-16, 3.2, 18), Vector3(18, 3.2, 18), Vector3(9.5, 21, 15.5), Vector3(19, 21, 15.5)]
const SONNE_WINKEL := Vector3(-33, 35, 0)
const FACKEL_FARBE := Color(1.0, 0.60, 0.28)

var umwelt: Environment
var sonne: DirectionalLight3D
var fackeln: Array[OmniLight3D] = []
var glut: GPUParticles3D

func _ready() -> void:
	sonne = DirectionalLight3D.new()
	sonne.rotation_degrees = SONNE_WINKEL
	sonne.light_color = Color(1.0, 0.82, 0.62)
	sonne.light_energy = 2.4
	# Kein light_angular_distance: weiche Sonnenschatten (PCSS) verrutschen sichtbar, wenn man die Kamera dreht
	sonne.shadow_enabled = true
	sonne.shadow_blur = 1.0
	sonne.shadow_normal_bias = 1.4
	sonne.directional_shadow_blend_splits = true # weiche Uebergaenge zwischen den Schattenstufen, kein Springen
	sonne.directional_shadow_max_distance = 50.0
	sonne.directional_shadow_fade_start = 0.85
	add_child(sonne)
	HINTERGRUND.sonne = sonne.global_basis.z.normalized()
	add_child(HINTERGRUND.new())
	_umgebung()
	# Spiegelungen der Umgebung (einmal aufgenommen)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(90, 50, 90)
	probe.position = Vector3(5, 8, 0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 120.0
	probe.intensity = 0.7
	add_child(probe)
	GRAFIK.einrichten(get_viewport(), umwelt, sonne)
	_fackeln.call_deferred() # braucht die Kollision der Karte
	_glut()

func _umgebung() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = HINTERGRUND.himmel()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.5
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.05
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.04
	e.adjustment_contrast = 1.08
	e.ssao_enabled = true
	e.ssao_radius = 1.4
	e.ssao_intensity = 2.2
	e.ssao_power = 1.6
	e.ssao_light_affect = 0.15
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_strength = 1.0
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.1
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Dunst: Farbe kommt aus dem Himmel, zur Sonne hin golden
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = Color(0.62, 0.60, 0.66)
	e.fog_density = 0.0045
	e.fog_aerial_perspective = 1.0
	e.fog_sun_scatter = 0.12
	e.fog_sky_affect = 0.0
	# Lichtschaechte: duenner volumetrischer Nebel, den die Sonne durch die Ruinen streift (an/aus in grafik.gd)
	e.volumetric_fog_density = 0.0045
	e.volumetric_fog_albedo = Color(1.0, 0.93, 0.85)
	e.volumetric_fog_anisotropy = 0.72
	e.volumetric_fog_length = 48.0
	e.volumetric_fog_detail_spread = 2.0
	e.volumetric_fog_ambient_inject = 0.15
	e.volumetric_fog_sky_affect = 0.0
	umwelt = e
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

## Fackeln: an jeder Lampe die naechste Wand suchen (Strahlen in 16 Richtungen) und dort eine Fackel anbringen.
## Wo keine Wand ist, bleibt ein freies, schwaches Licht.
func _fackeln() -> void:
	var raum := get_world_3d().direct_space_state
	for p in LAMPEN:
		var boden := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 8.0))
		if boden.is_empty(): # Lampe steckt in einer Mauer: bleibt ein freies Licht wie bisher
			_licht(p, 1.6, 9.0)
			continue
		var mitte := Vector3(p.x, boden.position.y + 2.3, p.z)
		var best := {}
		for w in 16:
			var r := Vector3(sin(w * TAU / 16.0), 0, cos(w * TAU / 16.0))
			var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(mitte, mitte + r * 5.0))
			if t.is_empty() or absf(t.normal.y) > 0.25 or t.position.distance_to(mitte) < 0.4:
				continue
			if best.is_empty() or t.position.distance_to(mitte) < best.position.distance_to(mitte):
				best = t
		if best.is_empty():
			_licht(mitte, 1.6, 9.0)
		else:
			_fackel(best.position, Vector3(best.normal.x, 0, best.normal.z).normalized())

func _licht(p: Vector3, staerke: float, weite: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = FACKEL_FARBE
	l.light_energy = staerke
	l.omni_range = weite
	l.omni_attenuation = 1.4
	l.light_volumetric_fog_energy = 1.5
	# Weit weg wird das Licht ausgeblendet und kostet nichts mehr
	l.distance_fade_enabled = true
	l.distance_fade_begin = 38.0
	l.distance_fade_length = 10.0
	add_child(l)
	l.global_position = p
	l.set_meta("grund", staerke)
	fackeln.append(l)
	return l

func _fackel(wand: Vector3, n: Vector3) -> void:
	var f := Node3D.new()
	add_child(f)
	f.global_position = wand
	f.global_basis = Basis.looking_at(-n, Vector3.UP) # -Z zeigt in die Wand, +Z in den Raum
	var eisen := StandardMaterial3D.new()
	eisen.albedo_color = Color(0.09, 0.075, 0.065)
	eisen.metallic = 0.7
	eisen.roughness = 0.55
	var halter := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.06, 0.06, 0.34)
	halter.mesh = hb
	halter.material_override = eisen
	halter.position = Vector3(0, -0.05, 0.17)
	f.add_child(halter)
	var platte := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.16, 0.30, 0.03)
	platte.mesh = pb
	platte.material_override = eisen
	platte.position = Vector3(0, -0.08, 0.015)
	f.add_child(platte)
	var schale := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.13
	sm.bottom_radius = 0.05
	sm.height = 0.15
	sm.radial_segments = 12
	sm.rings = 1
	schale.mesh = sm
	schale.material_override = eisen
	schale.position = Vector3(0, 0.0, 0.36)
	f.add_child(schale)
	# Glut in der Schale
	var glut_m := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.11
	gm.bottom_radius = 0.11
	gm.height = 0.01
	gm.radial_segments = 12
	gm.rings = 1
	glut_m.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(1.0, 0.42, 0.12)
	glut_m.material_override = gmat
	glut_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glut_m.position = Vector3(0, 0.07, 0.36)
	f.add_child(glut_m)
	var flamme := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.9)
	flamme.mesh = q
	flamme.material_override = _flammen_material()
	flamme.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flamme.position = Vector3(0, 0.46, 0.36)
	flamme.set_instance_shader_parameter("phase", randf() * 50.0)
	f.add_child(flamme)
	f.add_child(_funken())
	f.get_child(-1).position = Vector3(0, 0.25, 0.36)
	# Kleine Teile: kein Schatten, weit weg gar nicht mehr zeichnen
	for x: GeometryInstance3D in f.find_children("*", "GeometryInstance3D", true, false):
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x.visibility_range_end = 55.0
		x.visibility_range_end_margin = 5.0
		x.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_licht(f.to_global(Vector3(0, 0.35, 0.62)), 2.6, 10.0)

static var _flamme: ShaderMaterial
static func _flammen_material() -> ShaderMaterial:
	if _flamme:
		return _flamme
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
instance uniform float phase = 0.0;
vec2 g(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0; }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return 0.5 + 0.7 * mix(mix(dot(g(i), f), dot(g(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x), mix(dot(g(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(g(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y); }
void vertex() {
	// Dreht sich um die senkrechte Achse zur Kamera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME + phase;
	float x = (UV.x - 0.5) * 2.0;
	float r1 = n(vec2(UV.x * 3.5, y * 2.5 - t * 3.2));
	float r2 = n(vec2(UV.x * 7.0 + 4.0, y * 5.0 - t * 5.5));
	float rau = r1 * 0.65 + r2 * 0.35;
	float wehen = (rau - 0.5) * 0.9 * y + sin(t * 2.3 + y * 3.0) * 0.06 * y;
	float breite = mix(0.62, 0.04, pow(y, 0.8));
	float form = 1.0 - smoothstep(breite * 0.35, breite, abs(x + wehen));
	form *= smoothstep(0.0, 0.10, y) * (1.0 - smoothstep(0.35 + rau * 0.45, 0.95, y));
	float k = clamp(form * (0.55 + rau * 0.7), 0.0, 1.0);
	vec3 c = mix(vec3(0.85, 0.16, 0.02), vec3(1.0, 0.52, 0.14), smoothstep(0.1, 0.6, k));
	c = mix(c, vec3(1.0, 0.80, 0.45), smoothstep(0.75, 1.0, k) * (1.0 - y) * 0.7);
	ALBEDO = c * k * 2.4;
}"""
	_flamme = ShaderMaterial.new()
	_flamme.shader = s
	return _flamme

## Ein paar Funken, die aus der Fackel aufsteigen
func _funken() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 1.6
	p.randomness = 0.6
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.08
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 0.3, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 1.5
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	pm.color_ramp = _ausblenden()
	p.process_material = pm
	p.draw_pass_1 = _funken_netz(0.025)
	p.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 3, 2))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

static func _ausblenden() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _funken_netz(groesse: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(groesse, groesse)
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = (1.0 - smoothstep(0.2, 1.0, r)) * COLOR.a;
	ALBEDO = vec3(1.0, 0.55, 0.20) * 3.0 * k;
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	q.material = m
	return q

## Schwebende Glut und Staub in der Luft um die Kamera, ganz sparsam
func _glut() -> void:
	glut = GPUParticles3D.new()
	glut.amount = 110
	glut.lifetime = 9.0
	glut.preprocess = 9.0
	glut.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13, 5, 13)
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3(0.08, 0.06, 0.03)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 6.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.color_ramp = _ausblenden()
	glut.process_material = pm
	glut.draw_pass_1 = _funken_netz(0.035)
	glut.visibility_aabb = AABB(Vector3(-16, -7, -16), Vector3(32, 14, 32))
	glut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glut)

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	# Fackeln flackern leicht
	for i in fackeln.size():
		var l := fackeln[i]
		var g: float = l.get_meta("grund")
		l.light_energy = g * (0.86 + 0.09 * sin(t * 9.1 + i * 1.7) + 0.06 * sin(t * 23.0 + i * 4.1) + 0.04 * sin(t * 3.3 + i))
	var k := get_viewport().get_camera_3d()
	if k and glut:
		glut.global_position = k.global_position