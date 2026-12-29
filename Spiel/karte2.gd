extends Node3D
## Licht und Stimmung der Karte Whitechapel: eine Winternacht im alten London. Kalter Mond, warme Gaslaternen
## (Lichter an den Koepfen aus karte2_feld.gd, nur die naechsten werfen Schatten), Nebel zwischen den Haeusern,
## leiser Schneefall um die Kamera, Spiegelungen auf dem nassen Pflaster. Wird von main.gd als Knoten angelegt.

const GRAFIK := preload("res://grafik.gd")
const FELD := preload("res://karte2_feld.gd")
const MOND_WINKEL := Vector3(-38, 150, 0)
const GAS := Color(1.0, 0.70, 0.40) # Farbe der Gaslaternen
const SCHATTEN_LAMPEN := [0, 0, 1, 2] # so viele der naechsten Laternen werfen je Grafikstufe Schatten
const MITTE := Vector3(18, 0, 26) # ungefaehre Mitte der Strasse

## Fenster: dunkle, glatte Scheiben ab dem ersten Stock leuchten warm, verteilt wie zufaellig beleuchtete Zimmer
const FENSTER_SHADER := """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool mit_normale = false;
uniform vec3 licht = vec3(1.0, 0.42, 0.13);
uniform float staerke = 0.85;
uniform float anteil = 0.36;
varying vec3 welt;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float rausch(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 a = texture(farbe, UV);
	vec4 m = texture(mr, UV);
	ALBEDO = a.rgb;
	ROUGHNESS = m.g;
	METALLIC = m.b;
	if (mit_normale) { NORMAL_MAP = texture(normale, UV).rgb; }
	float hell = dot(a.rgb, vec3(0.333));
	float glas = (1.0 - smoothstep(0.22, 0.38, m.g)) * (1.0 - smoothstep(0.2, 0.36, hell));
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	glas *= 1.0 - smoothstep(0.35, 0.6, abs(wn.y));
	float etage = smoothstep(2.4, 2.9, welt.y);
	float n = rausch(welt * vec3(0.42, 0.30, 0.42));
	float an = smoothstep(1.0 - anteil - 0.04, 1.0 - anteil + 0.04, n);
	vec3 ton = mix(licht, vec3(1.0, 0.66, 0.32), rausch(welt * 0.23 + 7.0));
	EMISSION = ton * staerke * glas * etage * an * (0.25 + hell * 1.6);
}
"""

## Ferne Stadt: Haeuserbloecke rundum im Nebel, mit einzelnen erleuchteten Fenstern (eine MultiMesh, ein Aufruf)
const STADT_SHADER := """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
varying vec3 welt;
varying float saat;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; saat = INSTANCE_CUSTOM.x; }
void fragment() {
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = vec3(0.035, 0.032, 0.034) * (0.8 + 0.4 * saat);
	ROUGHNESS = 0.92;
	if (abs(n.y) < 0.5) {
		float u = abs(n.x) > abs(n.z) ? welt.z : welt.x;
		vec2 k = vec2(u / 2.3, (welt.y - 0.4) / 3.0);
		vec2 zelle = floor(k);
		vec2 f = fract(k);
		float fenster = step(0.32, f.x) * step(f.x, 0.68) * step(0.28, f.y) * step(f.y, 0.8) * step(0.0, zelle.y);
		float an = step(0.88, h2(zelle + saat * 97.0));
		ALBEDO = mix(ALBEDO, vec3(0.015, 0.017, 0.024), fenster);
		EMISSION = mix(vec3(1.0, 0.45, 0.15), vec3(1.0, 0.68, 0.35), h2(zelle * 1.7 + saat)) * fenster * an * 1.4;
	}
}
"""

## Felsen der Schlucht hinter den Haeusern: oben eine Stuetzmauer aus nassen Quadern, darunter rauer Fels,
## der nach unten im Dunkel verschwindet. Alles im Weltraum berechnet (keine UVs), Relief per Ableitung.
const FELS_SHADER := """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform float tiefe = 70.0;
varying vec3 welt;
varying vec3 wn;
float h3(vec3 p) { p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float rausch(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return 0.5 * rausch(p) + 0.25 * rausch(p * 2.03 + 1.7) + 0.125 * rausch(p * 4.07 + 3.1) + 0.0625 * rausch(p * 8.13 + 5.3); }
void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 p = welt;
	float mauer = smoothstep(-6.6, -5.2, p.y); // 1: Stuetzmauer, 0: Fels
	float f0 = fbm(p * vec3(0.5, 0.9, 0.5)); // waagrecht geschichtet
	vec3 fels = mix(vec3(0.06, 0.057, 0.055), vec3(0.17, 0.16, 0.15), f0);
	fels *= 0.75 + 0.35 * rausch(p * vec3(0.08, 1.6, 0.08)); // Schichtbaender
	// Quader 1,1 x 0,55 m im Verband (an waagrechten Flaechen Platten)
	float u = abs(wn.x) > abs(wn.z) ? p.z : p.x;
	vec2 eb = abs(wn.y) > 0.7 ? p.xz : vec2(u, p.y);
	float reihe = floor(eb.y / 0.55);
	vec2 k = vec2(eb.x / 1.1 + 0.5 * mod(reihe, 2.0), eb.y / 0.55);
	vec2 zelle = floor(k);
	vec2 f = fract(k);
	float fuge = 1.0 - smoothstep(0.0, 0.08, min(min(f.x, 1.0 - f.x) * 2.0, min(f.y, 1.0 - f.y)));
	vec3 stein = mix(vec3(0.11, 0.10, 0.095), vec3(0.13, 0.125, 0.12), h2(zelle + 3.0)) * (0.55 + 0.6 * h2(zelle + 7.0)) * (0.7 + 0.5 * f0);
	stein = mix(stein, vec3(0.035, 0.035, 0.037), fuge);
	// Russ und Regenspuren: senkrechte dunkle Streifen, oben unter der Kante dichter
	float spur = smoothstep(0.45, 0.8, rausch(vec3(u * 1.7, p.y * 0.12, 0.0))) * (0.5 + 0.5 * smoothstep(-5.0, 0.0, p.y));
	stein *= 1.0 - 0.55 * spur;
	// Moos und Naesse am Fuss der Mauer
	float moos = smoothstep(-3.6, -5.3, p.y) * smoothstep(0.35, 0.7, f0);
	stein = mix(stein, vec3(0.035, 0.05, 0.03), moos * 0.8);
	vec3 farbe = mix(fels, stein, mauer);
	float hoehe = mix(f0 * 0.45, (1.0 - fuge) * 0.035 + f0 * 0.015, mauer);
	// Die Tiefe verschluckt das Licht
	float t = clamp(-p.y / tiefe, 0.0, 1.0);
	farbe *= mix(1.0, 0.07, sqrt(t));
	ALBEDO = farbe;
	ROUGHNESS = mix(0.9, 0.68, mauer * (1.0 - fuge)); // nasse Steine glaenzen etwas
	SPECULAR = 0.25; // die Spiegelungen der Strasse (Lichtsonden) sollen die Mauer draussen nicht aufhellen
	// Relief: Hoehe ueber die Bildschirm-Ableitungen auf die Normale
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 r1 = cross(dy, wn);
	vec3 r2 = cross(wn, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(hoehe) * r1 + dFdy(hoehe) * r2);
	vec3 nw = normalize(abs(det) * wn - grad);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
"""
const ABGRUND_TIEFE := 70.0
const ABGRUND_WEITE := 26.0 # so weit vor der Hochebene liegt die Gegenseite der Schlucht
const RINGE := [0.0, -0.9, -2.2, -3.8, -5.4, -6.4, -8.8, -12.5, -18.0, -26.0, -37.0, -51.0, -70.0]
const BODEN_Y := -0.12 # Hoehe des Bodens ausserhalb der Strassen (wie der bisherige Aussenboden)
var karte: Node3D # setzt main.gd vor _ready
var umwelt: Environment
var mond: DirectionalLight3D
var lampen: Array[OmniLight3D] = []
var schnee: GPUParticles3D
var _takt := 0.0
var zeppelin: MeshInstance3D
var _zeppelin_lichter: Array[MeshInstance3D] = []
var _zeppelin_winkel := 0.0
var _zeppelin_radius := 0.0
var _zeppelin_hoehe := 0.0
var _zeit := 0.0
var aussen_rand := PackedVector2Array() # Gegenseite der Schlucht, dahinter steht die ferne Stadt

func _ready() -> void:
	mond = DirectionalLight3D.new()
	mond.rotation_degrees = MOND_WINKEL
	mond.light_color = Color(0.62, 0.72, 1.0)
	mond.light_energy = 0.55
	mond.shadow_enabled = true
	mond.shadow_blur = 1.5
	mond.shadow_normal_bias = 1.4
	mond.directional_shadow_blend_splits = true
	mond.directional_shadow_max_distance = 45.0
	mond.directional_shadow_fade_start = 0.85
	mond.light_volumetric_fog_energy = 0.6
	add_child(mond)
	_umgebung()
	_spiegelungen()
	GRAFIK.schatten_stufen = 2
	GRAFIK.einrichten(get_viewport(), umwelt, mond)
	if karte:
		_materialien(karte)
	_laternen()
	_schnee()
	_abgrund()
	if karte:
		_stadt()
		_zeppelin_lichter_bauen()
	_wandlaternen.call_deferred()

func _umgebung() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = _himmel()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.75
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.06
	e.adjustment_contrast = 1.06
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 2.0
	e.ssao_power = 1.5
	e.ssao_light_affect = 0.1
	e.glow_enabled = true
	e.glow_intensity = 0.8
	e.glow_strength = 1.05
	e.glow_bloom = 0.05
	e.glow_hdr_threshold = 0.9
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Londoner Nebel: kuehles Grau-Blau, unten dichter
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = Color(0.20, 0.23, 0.30)
	e.fog_light_energy = 1.0
	e.fog_density = 0.016
	e.fog_aerial_perspective = 0.35
	e.fog_sky_affect = 0.35
	e.fog_height = 3.0
	e.fog_height_density = 0.05
	# Volumetrischer Nebel (Hoch und Ultra): die Laternen bekommen Lichthoefe
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color(0.82, 0.86, 0.95)
	e.volumetric_fog_anisotropy = 0.55
	e.volumetric_fog_length = 40.0
	e.volumetric_fog_detail_spread = 2.0
	e.volumetric_fog_ambient_inject = 0.25
	e.volumetric_fog_sky_affect = 0.0
	umwelt = e
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

## Nachthimmel: tiefes Blau, Sterne, Mond hinter duennen Wolken, ueber den Daechern der warme Schein der Stadt
static func _himmel() -> Sky:
	var s := Shader.new()
	s.code = """shader_type sky;
render_mode use_quarter_res_pass;
uniform vec3 mond = vec3(0.0, 0.6, 0.8);
vec2 g(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0; }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return 0.5 + 0.7 * mix(mix(dot(g(i), f), dot(g(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x), mix(dot(g(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(g(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y); }
float wolken(vec2 p) { float s = 0.0; float a = 0.5; mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)); for (int i = 0; i < 5; i++) { s += a * n(p); p = m * p + 7.1; a *= 0.5; } return s; }
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
vec3 grund(vec3 d) {
	float y = d.y;
	vec3 c = mix(vec3(0.115, 0.105, 0.115), vec3(0.030, 0.045, 0.085), smoothstep(-0.02, 0.35, y));
	c = mix(c, vec3(0.008, 0.014, 0.034), smoothstep(0.3, 1.0, y));
	// Stadtschein am Horizont, zum Mond hin etwas heller
	float m = max(dot(d, mond), 0.0);
	c += vec3(0.16, 0.085, 0.045) * exp(-max(y, 0.0) * 9.0) * 0.8;
	c += vec3(0.10, 0.13, 0.20) * pow(m, 6.0) * 0.6;
	return y < 0.0 ? mix(c, vec3(0.03, 0.03, 0.04), smoothstep(0.0, 0.3, -y)) : c;
}
void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		COLOR = grund(d);
	} else if (AT_QUARTER_RES_PASS) {
		if (d.y <= 0.0) { COLOR = vec3(0.0); ALPHA = 0.0; }
		else {
			vec2 p = d.xz / (d.y + 0.12) * 0.6 + vec2(TIME * 0.0015, TIME * 0.0006);
			float w = wolken(p);
			float k = w * 0.75 + wolken(p * 2.3 + w) * 0.35;
			float dichte = smoothstep(0.52, 0.85, k);
			float m = max(dot(d, mond), 0.0);
			vec3 wc = mix(vec3(0.035, 0.040, 0.060), vec3(0.20, 0.22, 0.30), pow(m, 8.0));
			wc += vec3(0.12, 0.07, 0.04) * exp(-d.y * 6.0) * 0.6;
			COLOR = wc;
			ALPHA = dichte * smoothstep(0.0, 0.2, d.y) * 0.9;
		}
	} else {
		vec3 c = grund(d);
		// Sterne: feste Punkte, die ganz leicht flimmern
		vec3 z = floor(d * 380.0);
		float h = hash(z);
		float stern = step(0.9965, h) * smoothstep(0.02, 0.25, d.y);
		c += vec3(0.75, 0.82, 1.0) * stern * (0.5 + 0.5 * sin(TIME * (1.0 + h * 3.0) + h * 40.0)) * 1.6;
		// Mond mit Hof
		float m = dot(d, mond);
		c += vec3(2.6, 2.7, 2.9) * smoothstep(0.99955, 0.99975, m);
		c += vec3(0.25, 0.30, 0.42) * pow(max(m, 0.0), 220.0) * 1.5 + vec3(0.06, 0.08, 0.12) * pow(max(m, 0.0), 24.0);
		vec4 w = QUARTER_RES_COLOR;
		c = mix(c, w.rgb, w.a);
		COLOR = c;
	}
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	var richtung := Basis.from_euler(MOND_WINKEL * PI / 180.0).z.normalized()
	m.set_shader_parameter("mond", richtung)
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	return sky

## Spiegelungen: drei Sonden entlang der Strasse (einmal aufgenommen)
func _spiegelungen() -> void:
	for p in [[Vector3(8, 6, 52), Vector3(30, 24, 52)], [Vector3(26, 6, 44), Vector3(18, 24, 34)], [Vector3(12, 6, 5), Vector3(40, 24, 50)]]:
		var probe := ReflectionProbe.new()
		probe.position = p[0]
		probe.size = p[1]
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.box_projection = true
		probe.max_distance = 80.0
		probe.intensity = 0.9
		probe.blend_distance = 3.0
		add_child(probe)

## Laub und Gras mit Alpha-Schere, Glas der Laternen leuchtet, Pflaster etwas nasser
func _materialien(k: Node3D) -> void:
	for x: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		if x.mesh == null:
			continue
		var name_ := String(x.name)
		if name_.begins_with("zeppelin") or name_.begins_with("aussenboden"):
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Grasbueschel werfen keine Schatten (viele kleine Flaechen, man saehe es kaum)
		var m0 := x.mesh.surface_get_material(0)
		if m0 and (m0.resource_name.begins_with("3td_Africa") or m0.resource_name.begins_with("DryWeeds") or m0.resource_name.begins_with("fgrass")):
			x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in x.mesh.get_surface_count():
			var s := x.mesh.surface_get_material(i) as StandardMaterial3D
			if s == null:
				continue
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			var n := s.resource_name
			if n.ends_with("-fenetres") and s.albedo_texture:
				x.mesh.surface_set_material(i, _fenster_material(s))
				continue
			if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				# Laub und Gras: Alpha-Schere (wirft Schatten, keine Sortierfehler)
				s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				s.alpha_scissor_threshold = 0.45
				s.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				s.cull_mode = BaseMaterial3D.CULL_DISABLED
				if n.begins_with("arbre-feuille") or n.begins_with("Leaves") or n.begins_with("TexturesCom"):
					s.albedo_color = Color(0.45, 0.42, 0.36) # im Original dunkler gestellt
			if n == "lampadaire-verre":
				s.emission_enabled = true
				s.emission = GAS
				s.emission_energy_multiplier = 3.2
				s.emission_texture = s.albedo_texture
				s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			elif n.begins_with("ground") or n == "trottoir":
				# nasses Pflaster: etwas glatter, damit die Laternen sich spiegeln
				s.roughness = 0.78

static var _fenster_shader: Shader
func _fenster_material(s: StandardMaterial3D) -> ShaderMaterial:
	if _fenster_shader == null:
		_fenster_shader = Shader.new()
		_fenster_shader.code = FENSTER_SHADER
	var m := ShaderMaterial.new()
	m.shader = _fenster_shader
	m.resource_name = s.resource_name
	m.set_shader_parameter("farbe", s.albedo_texture)
	m.set_shader_parameter("mr", s.roughness_texture if s.roughness_texture else s.metallic_texture)
	if s.normal_enabled and s.normal_texture:
		m.set_shader_parameter("normale", s.normal_texture)
		m.set_shader_parameter("mit_normale", true)
	return m

## Gaslaternen: ein warmes Licht an jedem Kopf, weit weg ausgeblendet
func _laternen() -> void:
	for p in FELD.LAMPEN:
		var l := OmniLight3D.new()
		l.light_color = GAS
		l.light_energy = 2.2
		l.light_indirect_energy = 0.6
		l.light_volumetric_fog_energy = 2.0
		l.omni_range = 11.0
		l.omni_attenuation = 1.3
		l.light_size = 0.12
		l.shadow_enabled = false
		l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID # zwei statt sechs Schattenbilder
		l.shadow_normal_bias = 1.2
		l.shadow_blur = 1.4
		l.distance_fade_enabled = true
		l.distance_fade_begin = 42.0
		l.distance_fade_length = 10.0
		l.distance_fade_shadow = 22.0
		add_child(l)
		l.global_position = p + Vector3(0, -0.12, 0)
		l.set_meta("grund", l.light_energy)
		lampen.append(l)

## Leiser Schneefall um die Kamera
func _schnee() -> void:
	schnee = GPUParticles3D.new()
	schnee.amount = 900
	schnee.lifetime = 7.0
	schnee.preprocess = 7.0
	schnee.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 1, 14)
	pm.direction = Vector3.DOWN
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0.15, -0.35, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.1, 0.85, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	schnee.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.78, 0.82, 0.90);
	ALPHA = (1.0 - smoothstep(0.3, 1.0, r)) * COLOR.a * 0.85;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	q.material = m
	schnee.draw_pass_1 = q
	schnee.visibility_aabb = AABB(Vector3(-16, -12, -16), Vector3(32, 16, 32))
	schnee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(schnee)

## Schlucht hinter den Haeusern: die Hochebene (Strasse, Haeuser, Daecher aus karte2_feld.gd) endet an einer
## Stuetzmauer, darunter faellt Fels 70 m tief in den Nebel. Gegenueber (konvexe Huelle + ABGRUND_WEITE) steigt
## die Gegenseite wieder auf, dort steht die ferne Stadt. Der flache Aussenboden aus Blender wird ausgeblendet.
var _v := PackedVector3Array() # Puffer beim Bauen der Schlucht
var _n := PackedVector3Array()
var _i := PackedInt32Array()
var _k := PackedVector3Array() # Dreiecke fuer die Kollision
var _mit_kollision := false

func _abgrund() -> void:
	var plateau := _groesstes(Geometry2D.offset_polygon(PackedVector2Array(FELD.PLATEAU), 0.35, Geometry2D.JOIN_MITER))
	var huelle := Geometry2D.convex_hull(PackedVector2Array(FELD.PLATEAU))
	aussen_rand = _groesstes(Geometry2D.offset_polygon(huelle, ABGRUND_WEITE, Geometry2D.JOIN_ROUND))
	var rausch := FastNoiseLite.new()
	rausch.seed = 1888
	rausch.frequency = 0.09
	rausch.fractal_octaves = 3
	_v.clear()
	_n.clear()
	_i.clear()
	_k.clear()
	# Klippe unter der Hochebene (mit Kollision: wer abstuerzt, rutscht an ihr entlang) und die Gegenseite
	_mit_kollision = true
	_klippe(plateau, true, rausch)
	_mit_kollision = false
	_klippe(aussen_rand, false, rausch)
	# Deckel der Hochebene knapp unter dem Pflaster: Hoefe und schmale Raender bekommen festen Grund
	var drei := Geometry2D.triangulate_polygon(plateau)
	if drei.is_empty():
		push_warning("Hochebene liess sich nicht triangulieren")
	var b0 := _v.size()
	for p: Vector2 in plateau:
		_v.append(Vector3(p.x, BODEN_Y, p.y))
		_n.append(Vector3.ZERO)
	_mit_kollision = true
	for i in range(0, drei.size(), 3):
		_dreieck(b0 + drei[i], b0 + drei[i + 1], b0 + drei[i + 2], Vector3.UP)
	_mit_kollision = false
	# Grund der Schlucht (konvex: Faecher)
	b0 = _v.size()
	for p: Vector2 in aussen_rand:
		_v.append(Vector3(p.x, -ABGRUND_TIEFE, p.y))
		_n.append(Vector3.ZERO)
	for i in range(1, aussen_rand.size() - 1):
		_dreieck(b0, b0 + i, b0 + i + 1, Vector3.UP)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _flaeche())
	var sh := Shader.new()
	sh.code = FELS_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tiefe", ABGRUND_TIEFE)
	mesh.surface_set_material(0, mat)
	var kollision := _k.duplicate()
	# Boden jenseits der Schlucht: Ring von der Gegenseite bis weit hinaus (Material des alten Aussenbodens)
	var bodenmat: Material = null
	if karte:
		for m: MeshInstance3D in karte.find_children("aussenboden*", "MeshInstance3D", true, false):
			if m.mesh and not bodenmat:
				bodenmat = m.get_active_material(0)
			m.visible = false
	var mitte := Vector2.ZERO
	for p: Vector2 in aussen_rand:
		mitte += p
	mitte /= aussen_rand.size()
	_v.clear()
	_n.clear()
	_i.clear()
	var n := aussen_rand.size()
	for p: Vector2 in aussen_rand:
		var weit := mitte + (p - mitte).normalized() * 330.0
		_v.append(Vector3(p.x, BODEN_Y, p.y))
		_v.append(Vector3(weit.x, BODEN_Y, weit.y))
		_n.append(Vector3.ZERO)
		_n.append(Vector3.ZERO)
	for i in n:
		var j := (i + 1) % n
		_dreieck(2 * i, 2 * j, 2 * j + 1, Vector3.UP)
		_dreieck(2 * i, 2 * j + 1, 2 * i + 1, Vector3.UP)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _flaeche())
	if bodenmat:
		mesh.surface_set_material(1, bodenmat)
	_v.clear()
	_n.clear()
	_i.clear()
	_k.clear()
	var mi := MeshInstance3D.new()
	mi.name = "Schlucht"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var koerper := StaticBody3D.new()
	koerper.name = "Schluchtkollision"
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(kollision)
	var c := CollisionShape3D.new()
	c.shape = form
	koerper.add_child(c)
	add_child(koerper)

func _flaeche() -> Array:
	for i in _n.size():
		_n[i] = _n[i].normalized() if _n[i].length_squared() > 0.0 else Vector3.UP
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v.duplicate()
	a[Mesh.ARRAY_NORMAL] = _n.duplicate()
	a[Mesh.ARRAY_INDEX] = _i.duplicate()
	return a

## Eine Felswand entlang des Vielecks: land_innen = true heisst, das feste Land liegt innen (Hochebene),
## sonst aussen (Gegenseite). Die Wand schaut immer in die Schlucht.
func _klippe(poly: PackedVector2Array, land_innen: bool, rausch: FastNoiseLite) -> void:
	var pts := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var p0 := poly[i]
		var p1 := poly[(i + 1) % n]
		var teile := maxi(1, ceili(p0.distance_to(p1) / 1.6))
		for s in teile:
			pts.append(p0.lerp(p1, float(s) / teile))
	var m := pts.size()
	var flaeche := 0.0
	for i in m:
		var p0 := pts[i]
		var p1 := pts[(i + 1) % m]
		flaeche += p0.x * p1.y - p1.x * p0.y
	var vz := (1.0 if flaeche > 0.0 else -1.0) * (1.0 if land_innen else -1.0)
	var richt: Array[Vector2] = []
	var lauf: Array[float] = []
	var weg := 0.0
	for i in m:
		var tg := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized()
		richt.append(Vector2(tg.y, -tg.x) * vz) # in die Schlucht
		lauf.append(weg)
		weg += pts[i].distance_to(pts[(i + 1) % m])
	var b0 := _v.size()
	var saat := 0.0 if land_innen else 500.0
	for y: float in RINGE:
		for i in m:
			# Mauer: unten etwas weiter draussen (Boeschung), darunter Fels mit Vorspruengen und Nischen
			var aus := -y * 0.06 if y > -5.5 else 0.33 + rausch.get_noise_2d(lauf[i] + saat, y * 1.3) * clampf(-y * 0.12, 0.8, 2.6)
			var p := pts[i] + richt[i] * aus
			_v.append(Vector3(p.x, BODEN_Y if y == 0.0 else y, p.y))
			_n.append(Vector3.ZERO)
	for r in RINGE.size() - 1:
		for i in m:
			var j := (i + 1) % m
			var a := b0 + r * m + i
			var bb := b0 + r * m + j
			var c := b0 + (r + 1) * m + j
			var d := b0 + (r + 1) * m + i
			var soll := Vector3(richt[i].x + richt[j].x, 0, richt[i].y + richt[j].y).normalized()
			_dreieck(a, bb, c, soll)
			_dreieck(a, c, d, soll)

## Dreieck mit Godots Umlaufsinn (im Uhrzeigersinn von vorn); die Flaechennormale geht anteilig an die Ecken
func _dreieck(a: int, b: int, c: int, soll: Vector3) -> void:
	var kreuz := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if kreuz.dot(soll) > 0.0:
		var t := b
		b = c
		c = t
		kreuz = -kreuz
	var vorn := -kreuz
	_i.append(a)
	_i.append(b)
	_i.append(c)
	_n[a] += vorn
	_n[b] += vorn
	_n[c] += vorn
	if _mit_kollision:
		_k.append(_v[a])
		_k.append(_v[b])
		_k.append(_v[c])
static func _groesstes(liste: Array[PackedVector2Array]) -> PackedVector2Array:
	var beste := PackedVector2Array()
	for g in liste:
		if (not Geometry2D.is_polygon_clockwise(g) or beste.is_empty()) and g.size() > beste.size():
			beste = g
	return beste
## Ferne Stadt rundum: Bloecke auf freiem Grund (nicht auf der Karte), Daecher als Prismen, Nebel verschluckt sie
func _stadt() -> void:
	# belegte Flaeche der Karte (2-m-Raster aus den Huellen aller Teile)
	var belegt := {}
	for m: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		var nm := String(m.name)
		if nm.begins_with("aussenboden") or nm.begins_with("zeppelin") or m.mesh == null:
			continue
		var bb := m.global_transform * m.get_aabb()
		if bb.size.x > 150.0 or bb.size.z > 150.0:
			continue
		for gx in range(floori(bb.position.x / 2.0), floori(bb.end.x / 2.0) + 1):
			for gz in range(floori(bb.position.z / 2.0), floori(bb.end.z / 2.0) + 1):
				belegt[Vector2i(gx, gz)] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 1888
	var bloecke: Array[Transform3D] = []
	var daecher: Array[Transform3D] = []
	var spitzen: Array[Transform3D] = []
	var saaten: Array[float] = []
	var saaten_dach: Array[float] = []
	var saaten_spitze: Array[float] = []
	var schritt := 13.0
	for ix in range(-14, 15):
		for iz in range(-14, 15):
			if ix % 4 == 0 or iz % 5 == 0:
				continue # Strassen zwischen den Vierteln
			var p := MITTE + Vector3(ix * schritt + rng.randf_range(-1.5, 1.5), 0, iz * schritt + rng.randf_range(-1.5, 1.5))
			var weit := Vector2(p.x - MITTE.x, p.z - MITTE.z).length()
			if weit > 185.0:
				continue
			var gr := Vector3(rng.randf_range(9.0, 12.5), rng.randf_range(6.0, 9.5) + minf(weit * 0.025, 4.0), rng.randf_range(9.0, 12.5))
			var turm := rng.randf() < 0.03 and weit > 60.0
			if turm: # Kirchturm: schmal, hoch, spitzes Dach
				gr.x *= 0.42
				gr.z *= 0.42
				gr.y += rng.randf_range(12.0, 18.0)
			# Abstand zur Karte: kein Block in den echten Haeusern
			var frei := true
			for gx in range(floori((p.x - gr.x * 0.5 - 10.0) / 2.0), floori((p.x + gr.x * 0.5 + 10.0) / 2.0) + 1):
				for gz in range(floori((p.z - gr.z * 0.5 - 10.0) / 2.0), floori((p.z + gr.z * 0.5 + 10.0) / 2.0) + 1):
					if belegt.has(Vector2i(gx, gz)):
						frei = false
						break
				if not frei:
					break
			# und nur jenseits der Schlucht
			for ecke: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				if frei and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z) + ecke * Vector2(gr.x, gr.z) * 0.6 + ecke * 2.0, aussen_rand):
					frei = false
			if not frei:
				continue
			var drehung := Basis(Vector3.UP, deg_to_rad(rng.randf_range(-4.0, 4.0)))
			# erst skalieren, dann drehen (sonst werden die Bloecke schief verzerrt)
			bloecke.append(Transform3D(drehung * Basis.from_scale(gr), p + Vector3(0, gr.y * 0.5 - 0.15, 0)))
			var saat := rng.randf()
			saaten.append(saat)
			if turm:
				# spitzer Helm: vierseitige Pyramide, um 45 Grad gedreht, damit die Kanten zu den Waenden passen
				var sh := rng.randf_range(7.0, 11.0)
				var sb := drehung * Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(gr.x * 0.72, sh, gr.z * 0.72))
				spitzen.append(Transform3D(sb, p + Vector3(0, gr.y - 0.15 + sh * 0.5, 0)))
				saaten_spitze.append(saat)
				continue
			var dh := rng.randf_range(2.8, 4.5)
			var quer := rng.randf() < 0.5
			var db := drehung * Basis(Vector3.UP, PI * 0.5) if quer else drehung
			var dg := Vector3(gr.z if quer else gr.x, dh, gr.x if quer else gr.z) * Vector3(1.04, 1, 1.04)
			daecher.append(Transform3D(db * Basis.from_scale(dg), p + Vector3(0, gr.y - 0.15 + dh * 0.5, 0)))
			saaten_dach.append(saat)
	var box := BoxMesh.new()
	var prisma := PrismMesh.new()
	var pyramide := CylinderMesh.new()
	pyramide.top_radius = 0.0
	pyramide.bottom_radius = 0.5
	pyramide.height = 1.0
	pyramide.radial_segments = 4
	pyramide.rings = 1
	pyramide.cap_top = false
	var sh := Shader.new()
	sh.code = STADT_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	box.material = mat
	prisma.material = mat
	pyramide.material = mat
	for teil in [[box, bloecke, saaten], [prisma, daecher, saaten_dach], [pyramide, spitzen, saaten_spitze]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = teil[0]
		var liste: Array = teil[1]
		var s_: Array = teil[2]
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
			mm.set_instance_custom_data(i, Color(s_[i], 0, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "FerneStadt"
		add_child(mi)

## Zeppelin: rote und gruene Positionslichter, ein weisser Blitz, warme Gondel; zieht langsam seine Bahn
func _zeppelin_lichter_bauen() -> void:
	for m: MeshInstance3D in karte.find_children("zeppelin*", "MeshInstance3D", true, false):
		zeppelin = m
		break
	if zeppelin == null:
		return
	var rel := zeppelin.global_position - MITTE
	_zeppelin_radius = Vector2(rel.x, rel.z).length()
	_zeppelin_winkel = atan2(rel.z, rel.x)
	_zeppelin_hoehe = zeppelin.global_position.y
	var bb := zeppelin.get_aabb()
	# laengste Achse = Rumpf; Lichter seitlich in der Mitte, Blitz hinten, Gondel unten
	var lang := 0 if bb.size.x >= bb.size.y and bb.size.x >= bb.size.z else (1 if bb.size.y >= bb.size.z else 2)
	var c := bb.get_center()
	var punkte := []
	var achsen := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var quer: Vector3 = achsen[(lang + 1) % 3] if lang != 1 else Vector3.RIGHT
	var rumpf: Vector3 = achsen[lang]
	var halb_quer: float = bb.size[(lang + 1) % 3 if lang != 1 else 0] * 0.5
	punkte.append([c + quer * (halb_quer + 0.3), Color(1.0, 0.08, 0.05), 0.0])
	punkte.append([c - quer * (halb_quer + 0.3), Color(0.1, 1.0, 0.25), 0.0])
	punkte.append([c - rumpf * bb.size[lang] * 0.48, Color(1, 1, 1), 1.0])
	for p in punkte:
		var k := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 1.4
		s.height = 2.8
		s.radial_segments = 8
		s.rings = 4
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = p[1]
		m.emission_enabled = true
		m.emission = p[1]
		m.emission_energy_multiplier = 6.0
		m.disable_fog = true
		s.material = m
		k.mesh = s
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.set_meta("blitz", p[2])
		zeppelin.add_child(k)
		k.position = p[0]
		_zeppelin_lichter.append(k)
	print_verbose("Zeppelin bei %s, Lichter %s" % [zeppelin.global_position, _zeppelin_lichter.map(func(x: Node3D) -> Vector3: return x.global_position)])

## Wandlaternen im Durchgang und im Hof (dort stehen keine Strassenlaternen, sonst waere es stockdunkel).
## Die Wand wird mit Strahlen gesucht, darum erst nach zwei Physikschritten (dann gibt es die Kollision).
const WANDLATERNEN := [
	[Vector3(17.0, 3.0, 47.0), [Vector3(0, 0, 1), Vector3(0, 0, -1)]],
	[Vector3(25.5, 3.0, 52.0), [Vector3(1, 0, 0), Vector3(-1, 0, 0)]],
	[Vector3(25.5, 3.0, 37.0), [Vector3(-1, 0, 0), Vector3(1, 0, 0)]],
]
func _wandlaternen() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var raum := get_world_3d().direct_space_state
	for w in WANDLATERNEN:
		var mitte: Vector3 = w[0]
		var beste: Dictionary = {}
		for r: Vector3 in w[1]:
			var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(mitte, mitte + r * 9.0, 1))
			if h and absf(h.normal.y) < 0.3 and (beste.is_empty() or h.position.distance_to(mitte) < beste.position.distance_to(mitte)):
				beste = h
		if beste.is_empty():
			continue
		_wandlaterne(beste.position, beste.normal)

func _wandlaterne(wand: Vector3, nach_innen: Vector3) -> void:
	nach_innen.y = 0.0
	nach_innen = nach_innen.normalized()
	var halter := Node3D.new()
	add_child(halter)
	halter.global_position = wand + nach_innen * 0.28
	# kleine Laterne: Kasten mit leuchtendem Glas, Arm zur Wand
	var glas := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.18, 0.26, 0.18)
	var mg := StandardMaterial3D.new()
	mg.albedo_color = Color(1.0, 0.8, 0.5)
	mg.emission_enabled = true
	mg.emission = GAS
	mg.emission_energy_multiplier = 2.4
	gm.material = mg
	glas.mesh = gm
	halter.add_child(glas)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.05, 0.05, 0.3)
	var ma := StandardMaterial3D.new()
	ma.albedo_color = Color(0.05, 0.05, 0.05)
	ma.metallic = 0.7
	ma.roughness = 0.5
	am.material = ma
	arm.mesh = am
	halter.add_child(arm)
	arm.look_at_from_position(halter.global_position + Vector3.UP * 0.2 - nach_innen * 0.14, wand + Vector3.UP * 0.2, Vector3.UP)
	var dach := MeshInstance3D.new()
	var dm := PrismMesh.new()
	dm.size = Vector3(0.3, 0.12, 0.3)
	dm.material = ma
	dach.mesh = dm
	halter.add_child(dach)
	dach.position = Vector3(0, 0.22, 0)
	var l := OmniLight3D.new()
	l.light_color = GAS
	l.light_energy = 1.6
	l.light_volumetric_fog_energy = 2.0
	l.omni_range = 8.0
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	halter.add_child(l)
	l.position = nach_innen * 0.15
	l.set_meta("grund", l.light_energy)

func _process(delta: float) -> void:
	_zeit += delta
	if zeppelin and is_instance_valid(zeppelin):
		# langsam im Kreis um die Stadt, Bug voran
		_zeppelin_winkel += delta * 0.004
		var p := MITTE + Vector3(cos(_zeppelin_winkel) * _zeppelin_radius, 0, sin(_zeppelin_winkel) * _zeppelin_radius)
		p.y = _zeppelin_hoehe + sin(_zeit * 0.1) * 2.0
		zeppelin.global_position = p
		for k in _zeppelin_lichter:
			var blitz: float = k.get_meta("blitz")
			if blitz > 0.0:
				k.visible = fmod(_zeit, 2.4) < 0.12
			else:
				k.visible = fmod(_zeit + 0.6, 1.6) < 1.1
	var k := get_viewport().get_camera_3d()
	if k and schnee:
		schnee.global_position = k.global_position + Vector3(0, 7.0, 0)
	# Nur die naechsten Laternen werfen Schatten (Grafikstufe), zweimal pro Sekunde neu verteilt
	_takt -= delta
	if _takt <= 0.0 and k:
		_takt = 0.5
		var n: int = SCHATTEN_LAMPEN[GRAFIK.stufe]
		var reihe := lampen.duplicate()
		var c := k.global_position
		reihe.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.global_position.distance_squared_to(c) < b.global_position.distance_squared_to(c))
		for i in reihe.size():
			reihe[i].shadow_enabled = i < n