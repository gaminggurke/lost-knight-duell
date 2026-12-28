extends Node3D
## Hintergrund der Karte: Abendhimmel mit Wolken, Sonne und fernen Bergketten (eigener Himmels-Shader),
## dazu die Ruinenlandschaft rundherum. Die Ruinen sind nur Bilder, die sich zum Spieler drehen
## (alle zusammen in einem einzigen Zeichenaufruf).
## Abgrund: eine grosse Flaeche unter der Karte, je tiefer etwas darunter liegt, desto dunkler. Zum Horizont hin
## geht sie in denselben Dunst ueber wie der Himmel, darum gibt es keine harte Kante mehr.

const GRUND := -2.2 # Hoehe der Abgrund-Flaeche
static var sonne := Vector3(0.5, 0.5, 0.7).normalized() # Richtung zur Sonne, setzt karte.gd

## Gemeinsame Farben fuer Himmel und Ruinenbilder
static func farben() -> String:
	return """
const vec3 SONNE = vec3(%.5f, %.5f, %.5f);
const float GRUND = %.3f;
const vec3 TIEF = vec3(0.010, 0.012, 0.020);
// Grundfarbe in Richtung d, ohne Wolken und Berge: oben tiefblau, am Horizont warmer Dunst, darunter der dunkle Abgrund
vec3 himmel_grund(vec3 d) {
	float s = max(dot(d, SONNE), 0.0);
	float y = d.y;
	vec3 horizont = mix(vec3(0.60, 0.58, 0.66), vec3(1.18, 0.66, 0.34), pow(s, 2.2));
	vec3 c = mix(horizont, vec3(0.30, 0.39, 0.58), smoothstep(0.0, 0.30, y));
	c = mix(c, vec3(0.075, 0.15, 0.33), smoothstep(0.22, 0.95, y));
	float u = max(-y, 0.0);
	vec3 unten = mix(mix(horizont, horizont * vec3(0.50, 0.52, 0.60), smoothstep(0.0, 0.07, u)), vec3(0.014, 0.017, 0.028), smoothstep(0.04, 0.55, u));
	c = y < 0.0 ? unten : c;
	// Lichthof um die Sonne
	c += vec3(1.0, 0.52, 0.20) * (pow(s, 14.0) * 0.6 + pow(s, 3.0) * 0.14) * smoothstep(-0.25, 0.06, y);
	return c;
}
// Farbe des Abgrunds: nah fast schwarz, in der Ferne der Dunst am Horizont
vec3 abgrund(vec3 rn, float d) {
	vec3 hz = himmel_grund(normalize(vec3(rn.x, 0.0, rn.z)));
	float f = 1.0 - exp(-pow(d / 170.0, 1.25));
	return mix(TIEF, hz * mix(vec3(0.55, 0.58, 0.70), vec3(1.0), f * f), f);
}
""" % [sonne.x, sonne.y, sonne.z, GRUND]

const RAUSCHEN := """
vec2 g(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0; }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return 0.5 + 0.7 * mix(mix(dot(g(i), f), dot(g(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x), mix(dot(g(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(g(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y); }
float wolken(vec2 p) { float s = 0.0; float a = 0.5; mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)); for (int i = 0; i < 6; i++) { s += a * n(p); p = m * p + 7.1; a *= 0.5; } return s; }
// Gratlinie einer Bergkette ueber dem Horizont, r = waagerechte Blickrichtung
float grat(vec2 r, float f, float o) { float h = 0.0; float a = 0.5; vec2 p = r * f + o; for (int i = 0; i < 6; i++) { h += a * n(p); p = p * 2.07 + 3.3; a *= 0.48; } return h; }
"""

func _ready() -> void:
	_ruinen()
	_abgrund()

func _ruinen() -> void:
	var f := FileAccess.open("res://modelle/ruinen.json", FileAccess.READ)
	var liste: Array = JSON.parse_string(f.get_as_text())
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = liste.size()
	for i in liste.size():
		var q: Dictionary = liste[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(q.b, q.h, 1)), Vector3(q.x, q.unten + q.h * 0.5, q.z)))
		mm.set_instance_custom_data(i, Color(q.uv[0], q.uv[1], q.uv[2], q.uv[3]))
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
""" + farben() + """
varying vec3 ort;
void vertex() {
	vec3 mitte = MODEL_MATRIX[3].xyz;
	vec3 zu = CAMERA_POSITION_WORLD - mitte; zu.y = 0.0;
	vec3 rechts = normalize(cross(vec3(0.0, 1.0, 0.0), zu));
	VERTEX = mitte + rechts * (UV.x - 0.5) * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (0.5 - UV.y) * length(MODEL_MATRIX[1].xyz), 0.0);
	ort = VERTEX;
	UV = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
}
void fragment() {
	vec4 b = texture(bild, UV);
	vec3 r = ort - CAMERA_POSITION_WORLD; float d = length(r); vec3 rn = r / d;
	// Abendlicht: warm von der Sonnenseite, kuehler im Gegenlicht
	float seite = dot(normalize(vec2(rn.x, rn.z)), normalize(SONNE.xz));
	vec3 f = b.rgb * mix(vec3(0.95, 0.92, 1.0), vec3(1.25, 1.02, 0.80), smoothstep(0.3, -0.6, seite));
	float nebel = 1.0 - exp(-pow(d * 0.0030, 1.25));
	vec3 c = mix(f, himmel_grund(rn), nebel);
	// Unterhalb der Karte im Abgrund versinken, passend zur Flaeche aus _abgrund()
	float unter = max(0.0, GRUND - ort.y);
	float k = (CAMERA_POSITION_WORLD.y - GRUND) / max(CAMERA_POSITION_WORLD.y - ort.y, 0.01);
	ALBEDO = unter > 0.0 && k > 0.0 ? mix(c, abgrund(rn, d * k), 1.0 - exp(-unter / 9.0)) : c;
	ALPHA = b.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(bild, 0));
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("bild", load("res://modelle/ruinen.png"))
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.custom_aabb = AABB(Vector3(-600, -100, -600), Vector3(1200, 400, 1200))
	add_child(i)

## Eine grosse Flaeche unter der Karte: Je tiefer etwas darunter liegt, desto dunkler wird es.
## Darin treiben langsam Nebelschwaden, damit der Abgrund nicht wie eine schwarze Wand wirkt.
func _abgrund() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(6000, 6000)
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D tiefe : hint_depth_texture, repeat_disable, filter_nearest;
""" + farben() + RAUSCHEN + """
varying vec3 ort;
void vertex() { ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float unter = z <= 0.000001 ? 1000.0 : max(0.0, ort.y - w.y);
	vec3 r = ort - CAMERA_POSITION_WORLD; float d = length(r); vec3 rn = r / d;
	vec3 c = abgrund(rn, d);
	// Treibende Nebelschwaden, vom Abendlicht leicht angestrahlt, in der Ferne im Dunst verschwunden
	vec2 p = ort.xz * 0.012 + vec2(TIME * 0.004, TIME * 0.0025);
	float schwaden = smoothstep(0.45, 0.95, wolken(p) * 0.8 + n(ort.xz * 0.05 - TIME * 0.01) * 0.3);
	float nah = exp(-d / 260.0);
	c += mix(vec3(0.05, 0.055, 0.075), vec3(0.16, 0.11, 0.08), pow(max(dot(rn, SONNE), 0.0), 3.0)) * schwaden * nah;
	ALBEDO = c;
	ALPHA = 1.0 - exp(-unter / 10.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = m
	i.position = Vector3(13, GRUND, -9)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.sorting_offset = -1000.0
	add_child(i)

## Abendhimmel. Die Wolken rechnet Godot in einem Viertel der Aufloesung (sie sind ohnehin weich),
## Sonne und Berggrate in voller Aufloesung. Fuer Umgebungslicht und Dunst nur der Farbverlauf.
static func himmel() -> Sky:
	var s := Shader.new()
	s.code = "shader_type sky;\nrender_mode use_quarter_res_pass;\n" + farben() + RAUSCHEN + """
void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		vec3 c = himmel_grund(d);
		// Die Wolkendecke daempft das Licht von oben etwas
		COLOR = d.y > 0.0 ? mix(c, c * 0.8 + vec3(0.05, 0.05, 0.06), 0.4 * smoothstep(0.05, 0.5, d.y)) : c;
	} else if (AT_QUARTER_RES_PASS) {
		if (d.y <= 0.0) {
			COLOR = vec3(0.0);
			ALPHA = 0.0;
		} else {
			vec2 p = d.xz / (d.y + 0.10) * 0.55;
			float w = wolken(p + vec2(3.0, 1.0));
			float w2 = wolken(p * 2.4 + vec2(w * 1.6, 9.0));
			float k = w * 0.72 + w2 * 0.36;
			float dichte = smoothstep(0.50, 0.80, k);
			// Licht: ein Stueck naeher zur Sonne nachsehen, wo weniger Wolke davor ist, leuchtet der Rand
			vec2 q = p + normalize(SONNE.xz) * 0.10;
			float kl = wolken(q + vec2(3.0, 1.0)) * 0.72 + wolken(q * 2.4 + vec2(w * 1.6, 9.0)) * 0.36;
			float hell = clamp(0.55 + (k - kl) * 5.0, 0.0, 1.0);
			float s = max(dot(d, SONNE), 0.0);
			vec3 wc = mix(vec3(0.26, 0.27, 0.38), vec3(1.30, 0.90, 0.64), hell);
			wc += vec3(1.6, 0.9, 0.42) * pow(s, 7.0) * (1.0 - dichte * 0.6) * 1.6;
			wc = mix(wc, himmel_grund(d), smoothstep(0.30, 0.0, d.y) * 0.65);
			COLOR = wc;
			ALPHA = dichte * smoothstep(0.0, 0.16, d.y) * 0.94;
		}
	} else {
		vec3 c = himmel_grund(d);
		float s = dot(d, SONNE);
		// Sonnenscheibe, das Glow macht sie weich
		c += vec3(30.0, 21.0, 12.0) * smoothstep(0.99950, 0.99972, s);
		vec4 w = QUARTER_RES_COLOR;
		c = mix(c, w.rgb, w.a);
		// Zwei ferne Bergketten, die hintere bleich im Dunst, ihr Fuss verschwimmt im Abgrund
		if (d.y < 0.20 && d.y > -0.06) {
			vec2 r = normalize(d.xz);
			vec3 hz = himmel_grund(normalize(vec3(r.x, 0.0005, r.y)));
			float b = max(fwidth(d.y), 0.0004) * 1.2;
			float h1 = 0.012 + 0.17 * pow(grat(r, 2.0, 0.0), 2.2);
			float h2 = 0.004 + 0.085 * pow(grat(r, 4.2, 11.0), 2.0);
			float fuss = smoothstep(-0.05, 0.012, d.y);
			vec3 fern = mix(hz, vec3(0.30, 0.31, 0.43), 0.58);
			c = mix(c, mix(hz, fern, smoothstep(-0.004, h1 * 0.8, d.y)), smoothstep(h1 + b, h1 - b, d.y) * fuss);
			vec3 nah = mix(hz, vec3(0.09, 0.10, 0.15), 0.76);
			c = mix(c, mix(hz, nah, smoothstep(-0.004, h2 * 0.9 + 0.006, d.y)), smoothstep(h2 + b, h2 - b, d.y) * fuss);
		}
		COLOR = c;
	}
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	return sky