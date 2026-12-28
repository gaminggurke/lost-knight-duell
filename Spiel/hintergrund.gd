extends Node3D
## Ruinenlandschaft rund um die Karte. Das sind nur Bilder, die sich zum Spieler drehen
## (alle zusammen in einem einzigen Zeichenaufruf), dazu Dunst, Himmel und der schwarze Abgrund.

const DUNST := Color(0.60, 0.635, 0.65)
const HIMMEL := """
uniform vec3 dunst : source_color = vec3(0.60, 0.635, 0.65);
uniform vec3 oben : source_color = vec3(0.33, 0.39, 0.45);
vec3 verlauf(float hoehe) { return mix(dunst, oben, smoothstep(0.02, 0.75, hoehe)); }
const float GRUND = -2.2;
vec3 schwarz(float d) { return mix(vec3(0.0015, 0.0018, 0.0022), dunst, 1.0 - exp(-pow(d * 0.0034, 2.2))); }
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
""" + HIMMEL + """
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
	vec3 r = ort - CAMERA_POSITION_WORLD; float d = length(r);
	vec3 f = b.rgb * 1.25;
	float nebel = 1.0 - exp(-pow(d * 0.0034, 1.25));
	vec3 c = mix(f, verlauf(r.y / d), nebel);
	// Unterhalb der Karte im schwarzen Abgrund verschwinden, passend zur Flaeche aus _abgrund()
	float unter = max(0.0, GRUND - ort.y);
	float k = (CAMERA_POSITION_WORLD.y - GRUND) / max(CAMERA_POSITION_WORLD.y - ort.y, 0.01);
	ALBEDO = unter > 0.0 && k > 0.0 ? mix(c, schwarz(d * k), 1.0 - exp(-unter / 9.0) * smoothstep(38.0, 20.0, unter)) : c;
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

## Eine grosse Flaeche unter der Karte: Je tiefer etwas darunter liegt, desto schwaerzer wird es
func _abgrund() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(6000, 6000)
	var s := Shader.new()
	s.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D tiefe : hint_depth_texture, repeat_disable, filter_nearest;
""" + HIMMEL + """
varying vec3 ort;
void vertex() { ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 w = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float unter = z <= 0.000001 ? 1000.0 : max(0.0, ort.y - w.y);
	vec3 r = ort - CAMERA_POSITION_WORLD; float d = length(r);
	ALBEDO = schwarz(d);
	ALPHA = 1.0 - exp(-unter / 11.0);
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = m
	i.position = Vector3(13, -2.2, -9)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.sorting_offset = -1000.0
	add_child(i)

static func himmel() -> Sky:
	var s := Shader.new()
	s.code = "shader_type sky;\n" + HIMMEL + """
vec2 g(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy) * 2.0 - 1.0; }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return 0.5 + 0.7 * mix(mix(dot(g(i), f), dot(g(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x), mix(dot(g(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(g(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x), u.y); }
float wolken(vec2 p) { float s = 0.0; float a = 0.5; mat2 m = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)); for (int i = 0; i < 6; i++) { s += a * n(p); p = m * p + 7.1; a *= 0.5; } return s; }
void sky() {
	float y = EYEDIR.y;
	if (AT_CUBEMAP_PASS) {
		// Nur fuer das Umgebungslicht, bleibt wie bisher
		vec3 o = vec3(0.073, 0.119, 0.195), hz = vec3(0.42, 0.448, 0.448), bh = vec3(0.17, 0.179, 0.179), bu = vec3(0.022, 0.024, 0.027);
		COLOR = y > 0.0 ? mix(hz, o, pow(y, 0.4)) : mix(bh, bu, pow(-y, 0.35));
	} else {
		vec3 c = verlauf(y);
		if (y > 0.0) {
			// Schwere, stehende Wolkendecke, zum Horizont hin im Dunst
			vec2 p = EYEDIR.xz / (y + 0.16);
			float w = wolken(p * 1.1 + 3.0);
			float w2 = wolken(p * 2.6 + vec2(w * 1.5, 9.0));
			float d = smoothstep(0.36, 0.72, w * 0.7 + w2 * 0.35);
			vec3 wolke = mix(oben * 0.62, dunst * 1.12, smoothstep(0.35, 0.75, w2 + (w - 0.5) * 0.6));
			c = mix(c, wolke, d * 0.75 * smoothstep(0.03, 0.40, y));
			c += vec3(0.22, 0.17, 0.10) * pow(max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0), 9.0) * smoothstep(0.0, 0.3, y);
		}
		COLOR = c;
	}
}"""
	var m := ShaderMaterial.new()
	m.shader = s
	var sky := Sky.new()
	sky.sky_material = m
	return sky
