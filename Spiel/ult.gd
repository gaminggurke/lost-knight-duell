extends Node3D
## Taste Q: Schwert in den Himmel, Bannkreis, Pfeilhagel aus Licht.
## Die Ruestung zerspringt und kehrt am Ende von unten nach oben zurueck.

const EFFEKTE := preload("res://effekte.gd")
const SPEZIAL := preload("res://spezial.gd")
const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
const BERST := 1.02 # Ruestung zerspringt
const HAGEL := 1.05 # erster Pfeil startet oben
const HAGEL_ENDE := 3.45
const FINALE := 4.30
const RUECK := 4.55
const RUECK_ENDE := 5.45
const DAUER := 5.70
const RADIUS := 9.0
const TEMPO := 78.0
const HOCH := 46.0
const PFEILE := 110
const GOLD := Color(1.0, 0.70, 0.26)
const BLAU := Color(0.45, 0.70, 1.0)

const RUESTUNG := """shader_type spatial;
uniform sampler2D farbe_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float rau = 1.0; uniform float metall = 0.0; uniform float normal_an = 0.0;
uniform float boden = 0.0; uniform float schnitt = 100.0; uniform float seite = 1.0; uniform float kante = 0.0;
uniform float risse = 0.0; uniform float glanz = 0.0;
uniform float haut = 0.0; // 1 = Haut, etwas Glanz wie im Originalmodell
uniform float farbe_an = 0.0; // 1 = Vertex-Farben (Warzenhoefe, Scham) auf die Haut legen
varying vec3 ort; varying vec3 lokal;
vec3 h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
void vertex() { lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float spalt(vec3 x) {
	vec3 n = floor(x), f = fract(x); float a = 8.0, b = 8.0;
	for (int k = -1; k <= 1; k++) for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec3 g = vec3(float(i), float(j), float(k)); vec3 r = g + h3(n + g) - f; float d = dot(r, r);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return sqrt(b) - sqrt(a);
}
void fragment() {
	float e = 0.0;
	if (kante > 0.0) {
		float w = 0.035 * sin(ort.x * 21.0 + TIME * 9.0) + 0.03 * sin(ort.z * 27.0 - TIME * 7.0);
		float d = (schnitt - (ort.y - boden) - w) * seite;
		if (d < 0.0) discard;
		e = exp(-d * 34.0) * kante;
	}
	vec4 t = texture(farbe_tex, UV) * farbe;
	vec3 o = texture(orm_tex, UV).rgb;
	ALBEDO = t.rgb * mix(vec3(1.0), COLOR.rgb, farbe_an); ROUGHNESS = o.g * rau; METALLIC = o.b * metall;
	SPECULAR = mix(0.5, 0.78, haut);
	if (normal_an > 0.5) { NORMAL_MAP = texture(normal_tex, UV).rgb; }
	float rand = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	vec3 licht = vec3(1.0, 0.62, 0.20) * (e * 3.5 + rand * glanz);
	if (risse > 0.0) {
		float s = spalt(lokal * 11.0); float b = 0.015 + 0.035 * risse;
		licht += (vec3(1.0, 0.86, 0.55) * smoothstep(b, b * 0.25, s) * 2.6 + vec3(1.0, 0.45, 0.08) * exp(-s * (30.0 - 6.0 * risse)) * 0.45) * smoothstep(0.0, 0.25, risse) + vec3(1.0, 0.75, 0.4) * pow(risse, 6.0) * 0.08;
	}
	EMISSION = licht;
}"""

const RUNEN := """uniform float auf = 0.0; uniform float kraft = 0.0; uniform float puls = 0.0;
float linie(float d, float b) { return smoothstep(b, 0.0, abs(d)); }
float stern(vec2 p, float n_, float r, float dreh) { float a = atan(p.y, p.x) + dreh; float s = TAU / n_; a = mod(a + s * 0.5, s) - s * 0.5; return length(p) * cos(a) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.12 / max(auf, 0.01); float r = length(p); float a = atan(p.y, p.x);
	float f = linie(r - 0.985, 0.012) * 1.6 + linie(r - 0.945, 0.005) + linie(r - 0.80, 0.007) + linie(r - 0.775, 0.004) + linie(r - 0.50, 0.006) + linie(r - 0.20, 0.006);
	f += (linie(stern(p, 4.0, 0.565, TIME * 0.35), 0.008) + linie(stern(p, 4.0, 0.565, TIME * 0.35 + PI * 0.25), 0.008)) * step(r, 0.80);
	f += (linie(stern(p, 3.0, 0.25, -TIME * 0.8), 0.008) + linie(stern(p, 3.0, 0.25, -TIME * 0.8 + PI), 0.008)) * step(r, 0.50);
	// Schriftzeichen im aeusseren Band, laufen langsam um
	float w = (a - TIME * 0.12) / TAU * 60.0; vec2 z = vec2(fract(w) * 4.0, (r - 0.81) / 0.125 * 6.0);
	float an = step(0.42, h(floor(z) + floor(w) * 7.3)) * step(0.4, z.x) * step(z.x, 3.4) * step(0.0, z.y) * step(z.y, 6.0);
	f += an * 0.95;
	float strahlen = pow(n(vec2(a * 14.0, r * 3.0 - TIME * 1.6)), 3.0) * smoothstep(0.15, 0.95, r) * 0.7;
	float welle = exp(-pow((r - fract(TIME * 0.55) * 1.05) * 13.0, 2.0)) * 0.55;
	float innen = exp(-r * r * 7.0) * 0.45;
	float grund = 0.10 + strahlen + welle + innen + exp(-pow((r - 0.985) * 11.0, 2.0)) * 0.55;
	vec3 c = mix(vec3(1.0, 0.44, 0.05), vec3(0.12, 0.42, 1.0), smoothstep(0.56, 0.48, r) * smoothstep(0.18, 0.24, r));
	ALBEDO = c * (1.3 + f * 2.2 + puls * 2.0) + vec3(1.0, 0.85, 0.6) * f * 0.7;
	ALPHA = clamp((f + grund * (1.0 + puls)) * kraft, 0.0, 1.0) * smoothstep(1.06, 1.0, r);
}"""

var spielerin: Node3D
var ruestung: MeshInstance3D
var koerper: MeshInstance3D
var rest: MeshInstance3D
var schild: Node3D
var alle: Array = [] # [Material, gehoert zur Ruestung]
var klinge: Node3D
var spitze: Node3D
var spirale: MeshInstance3D
var kranz: MeshInstance3D
var wirbel: MeshInstance3D
var rand_saeulen: Node3D
var brocken: CPUParticles3D
var saeule: MeshInstance3D
var kreis: MeshInstance3D
var himmel: MeshInstance3D
var wand: MeshInstance3D
var reif: MeshInstance3D
var finale: MeshInstance3D
var blitze: MeshInstance3D
var blitz_netz: ImmediateMesh
var blitz_zeit := 0.0
var glimmer: CPUParticles3D
var licht: OmniLight3D
var fuell: OmniLight3D # weiches Licht nur fuer sie
var grund_licht := -1.0
var schwarm: MultiMesh
var pfeile: Array = []
var frei := 0
var naechster := 0.0
var platz := 0
var plaetze: Array = []
var mitte := Vector3.ZERO
var alt := 0.0
var laeuft := false
var puls := 0.0

func _mat(code: String, plus := false) -> ShaderMaterial:
	var s := Shader.new()
	s.code = (SPEZIAL.KOPF if plus else SPEZIAL.KOPF.replace("blend_add", "blend_mix")) + SPEZIAL.RAUSCH + code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

func _netz(mesh: Mesh, m: Material, eltern: Node = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	i.visible = false
	eltern.add_child(i)
	return i

func _liegend(g: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(g, g)
	q.orientation = PlaneMesh.FACE_Y
	return q

func _rohr(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 64
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	return c

func _umziehen(netz: MeshInstance3D, zur_ruestung: bool, sh: Shader) -> Array:
	var l := []
	for i in netz.mesh.get_surface_count():
		var a := netz.mesh.surface_get_material(i) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = sh
		if a:
			m.set_shader_parameter("farbe", a.albedo_color)
			m.set_shader_parameter("rau", a.roughness)
			m.set_shader_parameter("metall", a.metallic)
			if a.albedo_texture: m.set_shader_parameter("farbe_tex", a.albedo_texture)
			if a.roughness_texture: m.set_shader_parameter("orm_tex", a.roughness_texture)
			if a.normal_texture:
				m.set_shader_parameter("normal_tex", a.normal_texture)
				m.set_shader_parameter("normal_an", 1.0)
		alle.append([m, zur_ruestung])
		l.append(m)
	return l

func einrichten(s: Node3D, basis_klinge: Vector3, ende: Vector3) -> void:
	spielerin = s
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sh := Shader.new()
	sh.code = RUESTUNG
	ruestung = s.modell.find_child("Ritterin", true, false)
	koerper = s.modell.find_child("UltKoerper", true, false)
	rest = s.modell.find_child("UltRest", true, false)
	schild = s.modell.find_child("Schild", true, false)
	fuell = OmniLight3D.new()
	fuell.light_color = Color(1.0, 0.96, 0.90)
	fuell.omni_range = 7.0
	fuell.light_cull_mask = 2
	fuell.visible = false
	add_child(fuell)
	ruestung.set_meta("ult", _umziehen(ruestung, true, sh))
	# Waehrend der Ult ohne Top und Hose: diese Flaechen werden unsichtbar, der Koerper (Haut) bleibt
	var unsichtbar := StandardMaterial3D.new()
	unsichtbar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	unsichtbar.albedo_color = Color(0, 0, 0, 0)
	for x in [koerper, rest]:
		var l := _umziehen(x, false, sh)
		for i in l.size():
			var roh: Material = x.mesh.surface_get_material(i)
			if roh and roh.resource_name in ["Stoff_Top", "Stoff_Hose", "Knopf"]:
				l[i] = unsichtbar
			elif roh and roh.resource_name == "Haut_Ult":
				# Haut leicht glaenzen lassen (nur Parameter, jederzeit rueckgaengig)
				l[i].set_shader_parameter("rau", 0.36)
				l[i].set_shader_parameter("haut", 1.0)
				l[i].set_shader_parameter("farbe_an", 1.0)
			x.set_surface_override_material(i, l[i])
		x.visible = false
	# --- An der Klinge
	var halter := BoneAttachment3D.new()
	s.skelett.add_child(halter)
	halter.bone_name = "handR"
	klinge = Node3D.new()
	halter.add_child(klinge)
	var y := (ende - basis_klinge).normalized()
	var x_ := y.cross(Vector3.FORWARD).normalized()
	klinge.transform = Transform3D(Basis(x_, y, x_.cross(y)), basis_klinge)
	spitze = Node3D.new()
	klinge.add_child(spitze)
	spitze.position.y = (ende - basis_klinge).length()
	spirale = _netz(SPEZIAL.wendel(4, 4.0, 1.25, 0.26, 0.05, 0.10), _mat("""uniform float kraft = 0.0; uniform float wachs = 0.0;
void fragment() {
	float quer = clamp(1.0 - abs(UV.y - 0.5) * 2.0, 0.001, 1.0); float fl = 0.4 + 1.5 * pow(fract(UV.x * 2.5 - TIME * 3.2 + COLOR.r * 0.5), 3.0);
	ALBEDO = (mix(vec3(1.0, 0.42, 0.04), vec3(0.10, 0.40, 1.0), step(0.3, COLOR.r) * step(COLOR.r, 0.7)) * 2.2 + vec3(1.0, 0.85, 0.6) * pow(quer, 5.0)) * (0.7 + fl);
	ALPHA = smoothstep(0.0, 0.6, quer) * smoothstep(wachs, wachs - 0.12, UV.x) * clamp(kraft, 0.0, 1.0);
}"""), klinge)
	licht = OmniLight3D.new()
	licht.light_color = Color(1.0, 0.78, 0.45)
	licht.omni_range = 16.0
	licht.light_cull_mask = 1 # beleuchtet die Umgebung, aber nicht sie selbst
	licht.light_energy = 0.0
	licht.visible = false
	add_child(licht)
	# --- Lichtsaeule aus der Klinge in den Himmel
	saeule = _netz(_rohr(0.9, 70.0), _mat("""uniform float kraft = 0.0; uniform float wachs = 0.0; uniform float breit = 1.0;
void vertex() { VERTEX.xz *= breit; }
void fragment() {
	float m = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0); float y = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float s = n(vec2(UV.x * 26.0, y * 34.0 - TIME * 15.0)) * 0.6 + n(vec2(UV.x * 60.0, y * 90.0 - TIME * 34.0)) * 0.4;
	float kern = pow(m, 9.0); float mantel = pow(m, 2.2) * (0.25 + 0.9 * s * s);
	ALBEDO = mix(vec3(1.0, 0.48, 0.08) * 2.2, vec3(1.0, 0.92, 0.75) * 3.2, clamp(kern * 1.3, 0.0, 1.0));
	ALPHA = clamp((kern + mantel) * kraft, 0.0, 1.0) * smoothstep(wachs, wachs - 0.05, y);
}"""))
	# --- Kreise am Boden und am Himmel, Lichtvorhang am Rand
	kreis = _netz(_liegend(RADIUS * 2.12), _mat(RUNEN))
	himmel = _netz(_liegend(RADIUS * 3.0), _mat(RUNEN))
	wand = _netz(_rohr(RADIUS * 0.985, 5.6), _mat("""uniform float kraft = 0.0;
void fragment() {
	float y = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float s = pow(n(vec2(UV.x * 150.0, y * 2.0 - TIME * 1.8)), 2.0) + 0.6 * pow(n(vec2(UV.x * 420.0, y * 3.0 - TIME * 4.0)), 3.0);
	float a = (0.18 + 1.3 * s) * pow(clamp(1.0 - y, 0.0, 1.0), 2.2) + exp(-y * 26.0) * 0.8;
	ALBEDO = mix(vec3(1.0, 0.42, 0.05), vec3(1.0, 0.80, 0.45), exp(-y * 9.0)) * 2.0;
	ALPHA = clamp(a * kraft, 0.0, 0.9);
}"""))
	reif = _netz(_liegend(2.6), _mat("""uniform float kraft = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0; float a = atan(UV.y - 0.5, UV.x - 0.5); float s = n(vec2(a * 9.0 + TIME * 6.0, r * 5.0));
	float f = exp(-pow((r - 0.42) * 15.0, 2.0)) * 1.3 + exp(-pow((r - 0.55) * 6.0, 2.0)) * s * 0.9;
	ALBEDO = mix(vec3(1.0, 0.50, 0.08), vec3(1.0, 0.90, 0.65), clamp(f, 0.0, 1.0)) * 2.4; ALPHA = clamp(f * kraft, 0.0, 1.0) * smoothstep(1.0, 0.8, r);
}"""))
	finale = _netz(_rohr(1.0, 60.0), _mat("""uniform float t = 1.0;
varying float hoehe;
void vertex() { hoehe = VERTEX.y + 29.5; VERTEX.xz *= 0.5 + 2.6 * (1.0 - pow(1.0 - t, 3.0)); }
void fragment() {
	float m = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0); float s = n(vec2(UV.x * 40.0, UV.y * 30.0 + TIME * 20.0));
	float k = pow(m, 1.6) * (0.55 + 0.7 * s);
	ALBEDO = mix(vec3(1.0, 0.50, 0.08), vec3(1.0, 0.93, 0.78), clamp(pow(m, 4.0) + 0.3 - t * 0.5, 0.0, 1.0)) * 2.8;
	ALPHA = clamp(k * pow(clamp(1.0 - t, 0.0, 1.0), 1.4) * 1.5, 0.0, 1.0) * mix(0.06, 1.0, smoothstep(2.0, 6.0, hoehe)); // unten frei, damit man sie sieht
}"""))
	# --- Rund um sie herum: Strahlenkranz hinter ihr, Wirbel, Lichtsaeulen am Rand, schwebende Steine
	kranz = _netz(QuadMesh.new(), _mat("""uniform float kraft = 0.0; uniform float auf = 1.0;
float li(float d, float b) { return smoothstep(b, 0.0, abs(d)); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 / max(auf, 0.05); float r = length(p); float a = atan(p.y, p.x);
	float ringe = li(r - 0.46, 0.012) * 1.5 + li(r - 0.50, 0.006) + li(r - 0.62, 0.008);
	float w = (a + TIME * 0.35) / TAU * 36.0; vec2 z = vec2(fract(w) * 4.0, (r - 0.52) / 0.08 * 5.0);
	float runen = step(0.40, h(floor(z) + floor(w) * 5.1)) * step(0.4, z.x) * step(z.x, 3.4) * step(0.0, z.y) * step(z.y, 5.0);
	float zack = pow(abs(cos(a * 8.0 - TIME * 0.5)), 22.0) + 0.6 * pow(abs(cos(a * 12.0 + TIME * 0.8)), 40.0);
	float strahl = zack * smoothstep(0.60, 0.66, r) * smoothstep(1.0, 0.62, r) * (0.7 + 0.6 * n(vec2(a * 6.0, r * 6.0 - TIME * 5.0)));
	float f = ringe + runen * 0.9 + strahl * 1.3 + exp(-pow((r - 0.56) * 9.0, 2.0)) * 0.30;
	ALBEDO = mix(vec3(1.0, 0.45, 0.05) * 2.0, vec3(1.0, 0.88, 0.62) * 2.8, clamp(f - 0.5, 0.0, 1.0));
	// innen leer, damit ihr Umriss klar bleibt
	ALPHA = clamp(f * kraft, 0.0, 1.0) * smoothstep(0.38, 0.46, r) * smoothstep(1.0, 0.92, r);
}"""))
	kranz.mesh.size = Vector2(6.4, 6.4)
	# "tiefe" = Abstand der Kamera zu ihr: alles davor wird ausgeblendet
	wirbel = _netz(SPEZIAL.wendel(5, 1.5, 15.0, 5.4, 8.4, 1.1), _mat("""uniform float kraft = 0.0; uniform float wachs = 0.0; uniform float tiefe = 5.0;
void fragment() {
	float quer = clamp(1.0 - abs(UV.y - 0.5) * 2.0, 0.001, 1.0); float fl = n(vec2(UV.x * 40.0 - TIME * 9.0, UV.y * 4.0 + COLOR.r * 9.0));
	ALBEDO = mix(vec3(1.0, 0.44, 0.05), vec3(0.12, 0.42, 1.0), step(0.3, COLOR.r) * step(COLOR.r, 0.6)) * 2.2 + vec3(1.0, 0.85, 0.6) * pow(quer, 6.0) * 1.8;
	ALPHA = clamp((pow(quer, 1.5) * (0.15 + 1.1 * fl * fl) + pow(quer, 9.0) * 0.8) * kraft, 0.0, 1.0) * smoothstep(wachs, wachs - 0.15, UV.x) * smoothstep(tiefe - 0.6, tiefe + 1.2, -VERTEX.z);
}"""))
	var sm := _mat("""uniform float kraft = 0.0; uniform float tiefe = 5.0; uniform float wachs = 0.0;
void fragment() {
	float m = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0); float y = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float s = n(vec2(UV.x * 18.0, y * 16.0 - TIME * 9.0)); float kern = pow(m, 7.0);
	ALBEDO = mix(vec3(1.0, 0.46, 0.06) * 2.0, vec3(1.0, 0.92, 0.75) * 3.0, kern);
	ALPHA = clamp((kern + pow(m, 2.0) * (0.2 + 0.8 * s * s)) * kraft, 0.0, 1.0) * pow(1.0 - y, 0.8) * smoothstep(wachs, wachs - 0.1, y) * smoothstep(tiefe - 0.6, tiefe + 1.2, -VERTEX.z);
}""")
	rand_saeulen = Node3D.new()
	rand_saeulen.visible = false
	add_child(rand_saeulen)
	for i in 10:
		var x := _netz(_rohr(0.30, 13.0), sm, rand_saeulen)
		x.position = Vector3(cos(TAU * i / 10.0), 0.0, sin(TAU * i / 10.0)) * RADIUS * 0.95 + Vector3.UP * 6.5
		x.visible = true
	brocken = CPUParticles3D.new()
	brocken.emitting = false
	brocken.amount = 80
	brocken.lifetime = 2.0
	brocken.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	brocken.emission_ring_axis = Vector3.UP
	brocken.emission_ring_radius = RADIUS * 0.95
	brocken.emission_ring_inner_radius = 2.8
	brocken.emission_ring_height = 0.1
	brocken.direction = Vector3.UP
	brocken.spread = 8.0
	brocken.initial_velocity_min = 0.5
	brocken.initial_velocity_max = 2.6
	brocken.gravity = Vector3(0, 0.8, 0)
	brocken.angle_max = 360.0
	brocken.angular_velocity_min = -160.0
	brocken.angular_velocity_max = 160.0
	brocken.scale_amount_min = 0.25
	brocken.scale_amount_max = 1.2
	var kb := Curve.new()
	kb.add_point(Vector2(0, 0)); kb.add_point(Vector2(0.12, 1)); kb.add_point(Vector2(0.75, 0.9)); kb.add_point(Vector2(1, 0))
	brocken.scale_amount_curve = kb
	var stein := StandardMaterial3D.new()
	stein.albedo_color = Color(0.46, 0.41, 0.32)
	stein.roughness = 0.95
	var bm := PrismMesh.new()
	bm.size = Vector3(0.20, 0.17, 0.15)
	bm.left_to_right = 0.3
	bm.material = stein
	brocken.mesh = bm
	add_child(brocken)
	blitz_netz = ImmediateMesh.new()
	blitze = _netz(blitz_netz, _mat("""void fragment() { float q = 1.0 - abs(UV.y - 0.5) * 2.0; ALBEDO = mix(vec3(0.20, 0.50, 1.0) * 2.2, vec3(1.0, 0.95, 0.85) * 3.5, smoothstep(0.45, 0.8, q)); ALPHA = smoothstep(0.0, 0.5, q) * COLOR.a; }"""))
	blitze.extra_cull_margin = 30.0
	glimmer = CPUParticles3D.new()
	glimmer.emitting = false
	glimmer.amount = 300
	glimmer.lifetime = 1.7
	glimmer.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	glimmer.emission_ring_axis = Vector3.UP
	glimmer.emission_ring_radius = RADIUS * 0.95
	glimmer.emission_ring_inner_radius = 0.4
	glimmer.emission_ring_height = 0.1
	glimmer.direction = Vector3.UP
	glimmer.spread = 12.0
	glimmer.initial_velocity_min = 0.6
	glimmer.initial_velocity_max = 3.4
	glimmer.gravity = Vector3(0, 1.0, 0)
	glimmer.scale_amount_curve = _abnehmend()
	glimmer.scale_amount_min = 0.4
	glimmer.mesh = _korn(Vector3(0.022, 0.09, 0.022), Color(2.6, 1.6, 0.5))
	add_child(glimmer)
	# --- Pfeile: alle in einem Netz, damit es schnell bleibt
	schwarm = MultiMesh.new()
	schwarm.transform_format = MultiMesh.TRANSFORM_3D
	schwarm.use_custom_data = true
	schwarm.mesh = _pfeil_netz()
	schwarm.instance_count = PFEILE
	schwarm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = schwarm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.custom_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 300, 400))
	mi.material_override = _mat("""varying float a;
void vertex() { a = INSTANCE_CUSTOM.x; }
void fragment() {
	float y = UV.y; float x = abs(UV.x - 0.5) * 2.0;
	// Spitze unten, Schaft, dann langer Schweif
	float b = y < 0.10 ? y * 4.6 : 0.46 * exp(-(y - 0.10) * 26.0) + 0.09 * (1.0 - y);
	float kern = smoothstep(b, b * 0.45, x); float schein = exp(-x / (b * 0.9 + 0.03)) * (1.0 - y);
	float fl = 0.6 + 0.8 * n(vec2(x * 4.0, y * 14.0 + TIME * 18.0));
	ALBEDO = mix(vec3(1.0, 0.46, 0.06) * 2.0, vec3(1.0, 0.94, 0.78) * 3.4, kern);
	ALPHA = clamp(kern * pow(1.0 - y, 0.7) + schein * 0.65 * fl, 0.0, 1.0) * smoothstep(1.0, 0.85, x) * a;
}""")
	add_child(mi)
	# Gleichmaessig verteilte Einschlagstellen (Sonnenblumenmuster), in zufaelliger Reihenfolge
	for i in 48:
		var r := RADIUS * 0.96 * sqrt((i + 1.6) / 49.6)
		plaetze.append(Vector2.from_angle(i * 2.39996) * r)

func _abnehmend() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c

func _korn(g: Vector3, f: Color) -> BoxMesh:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = f
	var b := BoxMesh.new()
	b.size = g
	b.material = m
	return b

func _pfeil_netz() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var r := Vector3(cos(PI * k / 3.0), 0, sin(PI * k / 3.0)) * 0.36
		var e := [[-r, Vector2(0, 0)], [r, Vector2(1, 0)], [r + Vector3.UP * 8.0, Vector2(1, 1)], [-r + Vector3.UP * 8.0, Vector2(0, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(e[i][1])
			st.add_vertex(e[i][0])
	return st.commit()

# ---------------------------------------------------------------- Ablauf
func start() -> void:
	laeuft = true
	alt = 0.0
	for x in spielerin.modell.find_children("*", "MeshInstance3D", true, false):
		x.layers = 2
	TON.spiel("q_laden", -2.0, 1.0, 0.0)
	naechster = HAGEL
	platz = 0
	plaetze.shuffle()
	pfeile.clear()
	var p := spielerin.global_position
	var h: Dictionary = spielerin.strahl(p + Vector3.UP * 0.7, p + Vector3.DOWN * 60.0)
	mitte = h.position if h and h.position.y > -6.0 else p
	kreis.global_position = mitte + Vector3.UP * 0.06
	wand.global_position = mitte + Vector3.UP * 2.82
	himmel.global_position = mitte + Vector3.UP * 34.0
	finale.global_position = mitte + Vector3.UP * 29.5
	glimmer.global_position = mitte + Vector3.UP * 0.1
	brocken.global_position = mitte + Vector3.UP * 0.05
	wirbel.global_position = mitte
	rand_saeulen.global_position = mitte
	var l: Array = ruestung.get_meta("ult")
	for i in l.size():
		ruestung.set_surface_override_material(i, l[i])
	_setz("kante", 0.0)
	_setz("risse", 0.0)
	_setz("glanz", 0.0)

func _setz(n: String, w: float) -> void:
	for a in alle:
		a[0].set_shader_parameter(n, w)

func stopp() -> void:
	laeuft = false
	for x in spielerin.modell.find_children("*", "MeshInstance3D", true, false):
		x.layers = 1
	fuell.visible = false
	if grund_licht > 0.0:
		GRAFIK.umwelt.ambient_light_energy = grund_licht
		grund_licht = -1.0
	pfeile.clear()
	schwarm.visible_instance_count = 0
	for i in ruestung.mesh.get_surface_count():
		ruestung.set_surface_override_material(i, null)
	ruestung.visible = true
	schild.visible = true
	for x in [koerper, rest, spirale, saeule, kreis, himmel, wand, reif, finale, blitze, licht, kranz, wirbel, rand_saeulen]:
		x.visible = false
	glimmer.emitting = false
	brocken.emitting = false

func _bersten() -> void:
	TON.spiel("q_bersten", 1.0, 1.0, 0.0)
	TON.spiel("frau_q", -3.0, 1.0, 0.0)
	TON.spiel("q_schweben", -9.0, 1.0, 0.0)
	ruestung.visible = false
	schild.visible = false
	koerper.visible = true
	rest.visible = true
	var w := spielerin.get_parent()
	var p: Vector3 = spielerin.modell.global_position + Vector3.UP * 0.95
	_splitter(p, Color(0.92, 0.90, 0.96), 0.25, 110, 9.5, Vector3(0.09, 0.15, 0.012))
	_splitter(p, Color(1.0, 0.72, 0.25), 1.2, 70, 12.0, Vector3(0.05, 0.10, 0.010))
	EFFEKTE.funken(w, p, Vector3.UP, Color(1.0, 0.75, 0.35), 90, 17.0, 180.0)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.10, RADIUS * 1.35, GOLD, 0.7)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.12, RADIUS * 0.7, BLAU, 0.5)
	EFFEKTE.risse(w, mitte + Vector3.UP * 0.05, 6.5)
	_wellen(3, RADIUS * 1.3, 0.16)
	_staub(46, 6.0, 1.5)
	_stern(p, 7.0, 0.40, true)
	spielerin.wucht = 3.8
	spielerin.ult_blitz = 0.30
	spielerin.halt(0.10, 0.08)
	puls = 1.0

## Mehrere Druckwellen nacheinander
func _wellen(zahl: int, radius: float, abstand: float) -> void:
	var t := create_tween()
	for i in zahl:
		t.tween_interval(abstand)
		t.tween_callback(func():
			if laeuft:
				EFFEKTE.ring(spielerin.get_parent(), mitte + Vector3.UP * (0.14 + 0.02 * i), radius * (1.0 + 0.12 * i), BLAU if i % 2 == 0 else GOLD, 0.7)
				puls = maxf(puls, 0.6))
## Bruchstuecke der Ruestung
func _splitter(p: Vector3, f: Color, glut: float, menge: int, tempo: float, g: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = menge
	c.lifetime = 1.5
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.22, 0.75, 0.18)
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = tempo * 0.25
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -7.0, 0)
	c.damping_min = 2.0
	c.damping_max = 6.0
	c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	c.angular_velocity_min = -900.0
	c.angular_velocity_max = 900.0
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(0.6, 0.85)); ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.35
	c.scale_amount_max = 1.25
	var m := StandardMaterial3D.new()
	m.albedo_color = f
	m.metallic = 0.8
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color(1.0, 0.66, 0.25)
	m.emission_energy_multiplier = glut * 2.5
	var b := PrismMesh.new()
	b.size = g
	b.material = m
	c.mesh = b
	spielerin.get_parent().add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)

## Weicher Staub, der nach aussen wegrollt
func _staub(menge: int, tempo: float, g: float) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = menge
	c.lifetime = 1.3
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	c.emission_ring_axis = Vector3.UP
	c.emission_ring_radius = 3.6 # rollt um sie herum, nicht vor ihr
	c.emission_ring_inner_radius = 2.6
	c.emission_ring_height = 0.1
	c.direction = Vector3.UP
	c.spread = 25.0
	c.initial_velocity_min = 0.2
	c.initial_velocity_max = 1.4
	c.radial_accel_min = tempo * 2.0
	c.radial_accel_max = tempo * 4.0
	c.damping_min = 3.0
	c.damping_max = 6.0
	c.gravity = Vector3(0, 0.3, 0)
	c.angle_max = 360.0
	var ku := Curve.new()
	ku.add_point(Vector2(0, 0.3)); ku.add_point(Vector2(1, 1))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.3
	var fa := Gradient.new()
	fa.set_color(0, Color(0.80, 0.70, 0.55, 0.30))
	fa.set_color(1, Color(0.70, 0.64, 0.55, 0.0))
	c.color_ramp = fa
	var weich := Gradient.new()
	weich.set_color(0, Color(1, 1, 1, 1))
	weich.set_color(1, Color(1, 1, 1, 0))
	var bild := GradientTexture2D.new()
	bild.gradient = weich
	bild.fill = GradientTexture2D.FILL_RADIAL
	bild.fill_from = Vector2(0.5, 0.5)
	bild.fill_to = Vector2(0.95, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = bild
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.5
	var q := QuadMesh.new()
	q.size = Vector2(g, g)
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spielerin.get_parent().add_child(c)
	c.global_position = mitte + Vector3.UP * 0.25
	c.emitting = true
	c.finished.connect(c.queue_free)
## Kurzer sternfoermiger Lichtblitz, schaut immer zur Kamera
func _stern(p: Vector3, g: float, dauer: float, hinter := false) -> void:
	var k := get_viewport().get_camera_3d()
	if k == null:
		return
	var m := EFFEKTE._shader("ult_stern", """uniform float t = 0.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q); float s = 1.0 - pow(1.0 - t, 3.0);
	float z = exp(-abs(q.x) * (40.0 + 60.0 * t)) * exp(-abs(q.y) * 3.0) + exp(-abs(q.y) * (40.0 + 60.0 * t)) * exp(-abs(q.x) * 3.0);
	float f = exp(-r * r * mix(60.0, 9.0, s)) * 1.5 + z * 1.2;
	ALBEDO = mix(vec3(1.0, 0.50, 0.08) * 2.0, vec3(1.0, 0.94, 0.8) * 3.2, clamp(f - 0.3, 0.0, 1.0));
	ALPHA = clamp(f * pow(clamp(1.0 - t, 0.0, 1.0), 1.3), 0.0, 1.0) * smoothstep(1.0, 0.7, r);
}""")
	var i := EFFEKTE._platte(spielerin.get_parent(), Vector2(g, g), m, false)
	i.global_transform = Transform3D(k.global_basis.orthonormalized(), p + (k.global_position - p).normalized() * (-1.6 if hinter else 0.4 + g * 0.11))
	EFFEKTE._ablauf(i, m, dauer)

# ---------------------------------------------------------------- Pfeile
func _im_kreis(g) -> bool:
	var d: Vector3 = g.global_position - mitte
	return Vector2(d.x, d.z).length() < RADIUS + 0.4 and d.y > -3.0 and d.y < 30.0

func _pfeil(x: float, z: float, gegner, gross := 1.0) -> void:
	if pfeile.size() >= PFEILE:
		return
	var oben := mitte.y + 1.7
	if gegner:
		oben = gegner.global_position.y + 1.0
	var h: Dictionary = spielerin.strahl(Vector3(x, oben, z), Vector3(x, oben - 60.0, z))
	var fest: bool = not h.is_empty() and h.position.y > -6.0
	pfeile.append({"p": Vector3(x, mitte.y + HOCH + (randf() * 5.0 if gross < 3.0 else 0.0), z), "ziel": h.position.y if fest else -40.0, "fest": fest, "gegner": gegner, "gross": gross, "steckt": -1.0,
		"dreh": randf() * TAU, "neig": Vector3(randf_range(-0.05, 0.05), 1.0, randf_range(-0.05, 0.05)).normalized() if gegner == null and gross == 1.0 else Vector3.UP})

func _schiessen(t: float) -> void:
	while naechster < t and naechster < HAGEL_ENDE:
		naechster += 0.032
		var ziel = null
		for g in get_tree().get_nodes_in_group("gegner"):
			if g.lebt() and _im_kreis(g) and not pfeile.any(func(q): return q.gegner == g):
				ziel = g
				break
		if ziel:
			_pfeil(ziel.global_position.x, ziel.global_position.z, ziel, 1.35)
		else:
			var o: Vector2 = plaetze[platz % plaetze.size()]
			platz += 1
			_pfeil(mitte.x + o.x, mitte.z + o.y, null)

func _fliegen(delta: float) -> void:
	var bleibt := []
	for q in pfeile:
		if q.steckt >= 0.0:
			q.steckt += delta
			if q.steckt < 0.42:
				bleibt.append(q)
			continue
		if q.gegner != null:
			if is_instance_valid(q.gegner) and q.gegner.lebt():
				q.p.x = q.gegner.global_position.x
				q.p.z = q.gegner.global_position.z
			else:
				q.gegner = null
		q.p.y -= TEMPO * delta
		if q.gegner != null and q.p.y < q.gegner.global_position.y + 1.2:
			_erlegen(q.gegner)
			q.gegner = null
		if q.p.y <= q.ziel:
			q.p.y = q.ziel
			if q.fest:
				q.steckt = 0.0 if q.gross < 3.0 else 0.28 # der grosse verschwindet sofort
				_einschlag(q.p, q.gross)
				bleibt.append(q)
		else:
			bleibt.append(q)
	pfeile = bleibt
	schwarm.visible_instance_count = pfeile.size()
	for i in pfeile.size():
		var q: Dictionary = pfeile[i]
		var weg := clampf(q.steckt / 0.42, 0.0, 1.0)
		var b := Basis(Quaternion(Vector3.UP, q.neig)) * Basis(Vector3.UP, q.dreh)
		var s: float = q.gross
		schwarm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(s * (1.0 - 0.6 * weg), minf(s, 2.6) * (1.0 - 0.5 * weg), s * (1.0 - 0.6 * weg))), q.p))
		schwarm.set_instance_custom_data(i, Color(1.0 - weg * weg, 0, 0, 0))

func _erlegen(g) -> void:
	var r: Vector3 = g.global_position - mitte
	r.y = 0.0
	g.toeten(r.normalized() if r.length() > 0.1 else Vector3.FORWARD, 3.5)
	if not g.lebt():
		_stern(g.global_position + Vector3.UP * 1.1, 2.6, 0.22)
		EFFEKTE.funken(spielerin.get_parent(), g.global_position + Vector3.UP * 1.1, Vector3.DOWN, GOLD, 16, 9.0, 80.0)

func _einschlag(p: Vector3, gross: float) -> void:
	var w := spielerin.get_parent()
	if gross < 3.0:
		TON.ort("q_pfeil", p, -5.0, 1.0, 0.12)
	EFFEKTE.ring(w, p + Vector3.UP * 0.08, 2.0 * gross, GOLD, 0.36)
	EFFEKTE.funken(w, p + Vector3.UP * 0.1, Vector3.UP, Color(1.0, 0.72, 0.32), 10, 9.0, 60.0)
	if gross < 3.0:
		_stern(p + Vector3.UP * 0.25, 1.9 * gross, 0.20)
	if randf() < 0.45:
		EFFEKTE.risse(w, p + Vector3.UP * 0.05, 1.3 * gross)
	spielerin.wucht = maxf(spielerin.wucht, 0.9)
	puls = maxf(puls, 0.35)
	for g in get_tree().get_nodes_in_group("gegner"):
		if g.lebt() and _im_kreis(g) and absf(g.global_position.y - p.y) < 2.5 and Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length() < 1.6:
			_erlegen(g)

func _grosser_einschlag() -> void:
	var w := spielerin.get_parent()
	finale.visible = true
	create_tween().tween_method(func(x): finale.material_override.set_shader_parameter("t", x), 0.0, 1.0, 0.75)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.10, RADIUS * 1.6, GOLD, 0.85)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.13, RADIUS * 1.1, BLAU, 0.65)
	EFFEKTE.risse(w, mitte + Vector3.UP * 0.05, 9.0)
	_wellen(4, RADIUS * 1.6, 0.12)
	EFFEKTE.funken(w, mitte + Vector3.UP * 0.3, Vector3.UP, GOLD, 110, 20.0, 78.0)
	_staub(64, 8.0, 1.9)
	_stern(mitte + Vector3.UP * 1.2, 11.0, 0.45, true)
	spielerin.wucht = 4.4
	spielerin.ult_blitz = 0.35
	spielerin.halt(0.12, 0.06)
	puls = 1.0
	for g in get_tree().get_nodes_in_group("gegner"):
		if g.lebt() and _im_kreis(g):
			_erlegen(g)

# ---------------------------------------------------------------- Blitze
func _blitz(a: Vector3, b: Vector3, breit: float, k: Vector3) -> void:
	var n := 9
	var zack := (b - a).length() * 0.10
	var p := [a]
	for i in range(1, n):
		p.append(a.lerp(b, float(i) / n) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * zack)
	p.append(b)
	for i in n:
		# nichts direkt vor der Kamera zeichnen
		if p[i].distance_to(k) < 3.2 or p[i + 1].distance_to(k) < 3.2:
			continue
		var s: Vector3 = (p[i + 1] - p[i]).cross(k - p[i]).normalized() * breit
		var e := [[p[i] - s, 0.0], [p[i] + s, 1.0], [p[i + 1] + s, 1.0], [p[i + 1] - s, 0.0]]
		for j in [0, 1, 2, 0, 2, 3]:
			blitz_netz.surface_set_color(Color(1, 1, 1, 1))
			blitz_netz.surface_set_uv(Vector2(0, e[j][1]))
			blitz_netz.surface_add_vertex(e[j][0])

## Zufaellige Richtung, aber nie zwischen Kamera und ihr
func _hinter_ihr(r: float, p: Vector3, k: Camera3D) -> Vector3:
	var w := randf() * TAU
	var o := Vector3(cos(w), 0, sin(w))
	var zu := k.global_position - p
	zu.y = 0.0
	zu = zu.normalized()
	if o.dot(zu) > -0.1:
		o = (o - zu * (o.dot(zu) + 0.35)).normalized()
	return o * r

func _blitze_malen(staerke: float) -> void:
	blitz_netz.clear_surfaces()
	var k := get_viewport().get_camera_3d()
	if k == null or staerke <= 0.0:
		return
	blitz_netz.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3: # damit das Netz nie leer ist
		blitz_netz.surface_set_color(Color(1, 1, 1, 0))
		blitz_netz.surface_set_uv(Vector2.ZERO)
		blitz_netz.surface_add_vertex(spitze.global_position)
	var s := spitze.global_position
	var g := klinge.global_position
	var p: Vector3 = spielerin.modell.global_position
	for i in int(3 + 6 * staerke):
		var o := _hinter_ihr(randf_range(1.0, 2.4), p, k)
		_blitz(p + o + Vector3.UP * randf_range(0.0, 0.8), g.lerp(s, randf_range(0.4, 1.0)), 0.026, k.global_position)
	# Aus dem Himmel in den Kreis
	for i in int(3.4 * staerke):
		var u := mitte + _hinter_ihr(RADIUS * randf_range(0.45, 1.0), p, k)
		_blitz(u + Vector3(randf_range(-3, 3), 24.0, randf_range(-3, 3)), u, 0.055, k.global_position)
	for i in int(4 * staerke):
		_blitz(mitte + _hinter_ihr(RADIUS * randf_range(0.3, 0.98), p, k) + Vector3.UP * 0.1, s, 0.035, k.global_position)
	blitz_netz.surface_end()

# ---------------------------------------------------------------- Jedes Bild
func _process(delta: float) -> void:
	if not laeuft:
		return
	var t: float = spielerin.ult_zeit
	if t <= 0.0:
		return
	var fuss: float = spielerin.modell.global_position.y
	puls = maxf(0.0, puls - delta * 3.0)
	# --- Klinge, Saeule, Blitze
	var an := smoothstep(0.18, 0.55, t) * (1.0 - smoothstep(4.35, 4.75, t))
	# Beim Schlusseinschlag ist das Schwert unten: Spirale weg, sonst verdeckt sie ihre Beine
	var dreh := an * (1.0 - smoothstep(FINALE - 0.40, FINALE - 0.10, t))
	spirale.visible = dreh > 0.01
	spirale.rotation.y += delta * 16.0
	spirale.material_override.set_shader_parameter("kraft", dreh)
	spirale.material_override.set_shader_parameter("wachs", smoothstep(0.18, 0.6, t) * 1.2)
	var sk := smoothstep(0.52, 0.66, t) * (1.0 - smoothstep(4.02, 4.18, t))
	saeule.visible = sk > 0.01
	if saeule.visible:
		saeule.global_position = spitze.global_position + Vector3.UP * 34.8
		var stoss := exp(-absf(t - BERST) * 7.0)
		saeule.material_override.set_shader_parameter("kraft", sk * (0.75 + 0.5 * stoss + 0.12 * sin(t * 31.0)))
		saeule.material_override.set_shader_parameter("breit", 0.26 + 0.75 * stoss + 0.10 * sin(t * 9.0) * float(t > 1.4) + 0.12 * puls)
		saeule.material_override.set_shader_parameter("wachs", smoothstep(0.52, 0.78, t) * 1.1)
	blitz_zeit -= delta
	var bs := smoothstep(0.30, 0.95, t) * (1.0 - smoothstep(1.35, 1.7, t)) + 0.45 * float(t > 1.6 and t < 4.2) + 1.0 * float(t >= FINALE and t < FINALE + 0.3)
	blitze.visible = bs > 0.01
	if blitze.visible and blitz_zeit <= 0.0:
		blitz_zeit = 0.045
		_blitze_malen(bs)
	# --- Kreise
	var kk := smoothstep(0.30, 0.60, t) * (1.0 - smoothstep(4.55, 5.25, t))
	var auf := 0.10 + 0.90 * (1.0 - pow(1.0 - clampf((t - 0.30) / 0.75, 0.0, 1.0), 3.0))
	kreis.visible = kk > 0.01
	himmel.visible = kreis.visible and t > 0.7
	wand.visible = kreis.visible and t > 0.95
	for x in [kreis, himmel]:
		x.material_override.set_shader_parameter("kraft", kk if x == kreis else smoothstep(0.7, 1.0, t) * kk)
		x.material_override.set_shader_parameter("auf", auf)
		x.material_override.set_shader_parameter("puls", puls)
	wand.material_override.set_shader_parameter("kraft", smoothstep(0.95, 1.25, t) * kk * (1.0 + puls * 0.6))
	glimmer.emitting = t > 0.6 and t < 4.4
	# --- Kranz, Wirbel und Randsaeulen
	var ka := get_viewport().get_camera_3d()
	var brust: Vector3 = spielerin.modell.global_position + Vector3.UP * 1.25
	var weit := ka.global_position.distance_to(brust) if ka else 5.0
	var wk := smoothstep(BERST, BERST + 0.25, t) * (1.0 - smoothstep(4.5, 5.0, t))
	kranz.visible = wk > 0.01 and ka != null
	if kranz.visible:
		var ab := (brust - ka.global_position).normalized()
		kranz.global_transform = Transform3D(ka.global_basis.orthonormalized(), brust + ab * 1.7)
		kranz.material_override.set_shader_parameter("kraft", wk * (0.8 + puls * 0.5))
		kranz.material_override.set_shader_parameter("auf", 0.3 + 0.7 * (1.0 - pow(1.0 - clampf((t - BERST) / 0.45, 0.0, 1.0), 3.0)))
	wirbel.visible = wk > 0.01
	wirbel.rotation.y -= delta * 2.6
	wirbel.material_override.set_shader_parameter("kraft", wk * (0.8 + puls * 0.4))
	wirbel.material_override.set_shader_parameter("wachs", smoothstep(BERST, BERST + 0.9, t) * 1.2)
	wirbel.material_override.set_shader_parameter("tiefe", weit)
	rand_saeulen.visible = wk > 0.01
	rand_saeulen.rotation.y += delta * 0.35
	var rm: ShaderMaterial = rand_saeulen.get_child(0).material_override
	rm.set_shader_parameter("kraft", wk * (0.65 + 0.15 * sin(t * 13.0) + puls * 0.35))
	rm.set_shader_parameter("wachs", smoothstep(BERST, BERST + 0.35, t) * 1.15)
	rm.set_shader_parameter("tiefe", weit)
	brocken.emitting = t > 0.45 and t < 3.9
	# Die Umgebung wird etwas dunkler, sie selbst bleibt normal beleuchtet
	if grund_licht < 0.0 and GRAFIK.umwelt:
		grund_licht = GRAFIK.umwelt.ambient_light_energy
	var dunkel := smoothstep(0.2, 0.9, t) * (1.0 - smoothstep(4.8, 5.6, t))
	if GRAFIK.umwelt:
		GRAFIK.umwelt.ambient_light_energy = lerpf(grund_licht, grund_licht * 0.38, dunkel)
	fuell.visible = true
	fuell.light_energy = 1.1 * dunkel
	if ka:
		var sie: Vector3 = spielerin.modell.global_position + Vector3.UP * 1.2
		fuell.global_position = sie + (ka.global_position - sie).normalized() * 2.2 + Vector3.UP * 1.0
	licht.visible = true
	licht.global_position = Vector3(mitte.x, fuss + 2.6, mitte.z)
	licht.light_energy = (3.2 * an + 9.0 * exp(-absf(t - BERST) * 9.0) + 10.0 * exp(-absf(t - FINALE) * 7.0) + 1.8 * puls + 3.0 * float(t > RUECK) * (1.0 - smoothstep(RUECK_ENDE, DAUER, t))) * randf_range(0.92, 1.08)
	# --- Ruestung: Risse, Zerspringen, Rueckkehr
	if t < BERST:
		_setz("risse", smoothstep(0.35, BERST, t))
	elif alt < BERST:
		_setz("risse", 0.0)
		_bersten()
	_schiessen(t)
	# Der grosse Pfeil braucht 0,59 s bis zum Boden
	if alt < FINALE - HOCH / TEMPO and t >= FINALE - HOCH / TEMPO:
		_pfeil(mitte.x, mitte.z, null, 6.0)
	_fliegen(delta)
	if alt < FINALE - 0.72 and t >= FINALE - 0.72:
		TON.spiel("q_grosser_pfeil", -4.0, 1.0, 0.0)
	if alt < RUECK and t >= RUECK:
		TON.spiel("q_ruestung", -2.0, 1.0, 0.0)
	if alt < FINALE and t >= FINALE:
		TON.spiel("q_finale", 2.0, 1.0, 0.0)
		_grosser_einschlag()
	if t >= RUECK and t < RUECK_ENDE:
		var s := lerpf(-0.10, 2.05, smoothstep(RUECK, RUECK_ENDE, t))
		if alt < RUECK:
			ruestung.visible = true
			for a in alle:
				a[0].set_shader_parameter("seite", 1.0 if a[1] else -1.0)
			_setz("kante", 1.0)
		_setz("boden", fuss)
		_setz("schnitt", s)
		reif.visible = true
		reif.global_position = Vector3(spielerin.modell.global_position.x, fuss + s, spielerin.modell.global_position.z)
		reif.material_override.set_shader_parameter("kraft", 0.55 * smoothstep(-0.1, 0.1, s) * (1.0 - smoothstep(1.75, 2.05, s)))
		if randf() < delta * 40.0:
			EFFEKTE.funken(spielerin.get_parent(), reif.global_position, Vector3.UP, GOLD, 5, 4.0, 85.0)
		if not schild.visible and s > 1.15:
			schild.visible = true
			_stern(schild.global_transform * schild.get_aabb().get_center() if schild is VisualInstance3D else reif.global_position, 1.6, 0.25)
	elif t >= RUECK_ENDE and alt < RUECK_ENDE:
		koerper.visible = false
		rest.visible = false
		reif.visible = false
		_setz("kante", 0.0)
		for i in ruestung.mesh.get_surface_count():
			ruestung.set_surface_override_material(i, null)
		_stern(reif.global_position, 4.0, 0.35, true)
		EFFEKTE.ring(spielerin.get_parent(), Vector3(reif.global_position.x, fuss + 0.08, reif.global_position.z), 3.0, GOLD, 0.5)
	alt = t
