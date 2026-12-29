extends Node3D
## Taste Q: Schwert in den Himmel, Bannkreis um den Gegner, Pfeilhagel aus Licht.
## Die Ruestung zerspringt und kehrt am Ende von unten nach oben zurueck.
## Zwei Mittelpunkte: "sie" (ihre eigenen Effekte: Bersten, Wirbel, Kranz, Blitze um sie) und
## "mitte" (Bannkreis beim Gegner: Kreis, Himmelskreis, Lichtvorhang, Randsaeulen, Steine, Glimmer, Pfeile, Finale, Kreislicht).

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
const RADIUS := 4.5 # Bannkreis um den Gegner
const SIE_RADIUS := 9.0 # Wellen und Ringe um sie selbst beim Bersten
const TEMPO := 78.0
const HOCH := 46.0
const PFEILE := 110
# Duell: Der Kreis bildet sich um den Gegner und folgt ihm bis HAGEL, danach steht er fest.
# Dann kommt ploetzlich eine Salve zielsuchender Pfeile (trifft sicher), danach der Pfeilregen:
# gezielte Pfeile treffen nur, solange der Gegner im Kreis steht. Wer rausrennt, entgeht dem Rest.
const SALVE := 5
const SALVE_ZEIT := 0.3 # so lange brauchen die Salven-Pfeile bis zum Gegner
const REGEN_ABSTAND := 0.3 # alle so viele Sekunden ein Pfeil auf den Gegner im Kreis
const PFEIL_SCHADEN := 10 # Salve 5 x 10 = 50 trifft sicher, der Rest nur im Kreis
const FINALE_SCHADEN := 20
const Q_MAX_SCHADEN := 100 # alles zusammen inkl. Finale (wer still steht, bekommt alles)
const Q_REICHWEITE := 45.0
const STECKEN := 160 # so viele Pfeile koennen gleichzeitig im Boden stecken (nur Optik)
const FARBE := preload("res://farbe.gd")
var GOLD := Color(1.0, 0.70, 0.26) # bei der Daemonenkoenigin violett (einrichten)
var BLAU := Color(0.45, 0.70, 1.0)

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
uniform float tiefe = 0.0; // 1 = Haut lebendiger: leichte Unebenheit, durchscheinendes warmes Licht (nur Daemonenkoenigin)
uniform vec3 durchlicht = vec3(1.0); // Farbe des Lichts, das durch duenne Haut scheint (aus GDScript, wird nicht umgefaerbt)
varying vec3 ort; varying vec3 lokal;
vec3 h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
void vertex() { lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float rauschen(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i).x, h3(i + vec3(1.0, 0.0, 0.0)).x, f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)).x, h3(i + vec3(1.0, 1.0, 0.0)).x, f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)).x, h3(i + vec3(1.0, 0.0, 1.0)).x, f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)).x, h3(i + vec3(1.0, 1.0, 1.0)).x, f.x), f.y), f.z);
}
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
	SPECULAR = mix(0.5, 0.90, haut);
	// Glanz-Schicht auf der Haut (nur bei Haut_Ult, haut = 1): klarer Lackglanz
	CLEARCOAT = 0.65 * haut; CLEARCOAT_ROUGHNESS = mix(0.5, 0.14, haut);
	if (tiefe > 0.0) {
		float nz = rauschen(lokal * 7.0) * 0.65 + rauschen(lokal * 23.0) * 0.35;
		ALBEDO *= 1.0 + (nz - 0.5) * 0.10 * tiefe * vec3(1.0, 1.25, 1.4);
		ROUGHNESS = clamp(ROUGHNESS + (nz - 0.5) * 0.12 * tiefe, 0.05, 1.0);
		SSS_STRENGTH = 0.30 * tiefe;
		BACKLIGHT = durchlicht * 0.30 * tiefe;
	}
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
var verwandlung := false
var huelle: Array[MeshInstance3D] = [] # alles, was bei der Ult zerspringt und zurueckkehrt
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
var mitte := Vector3.ZERO # Mittelpunkt des Bannkreises (beim Gegner)
var sie := Vector3.ZERO # Boden unter ihr beim Start der Ult
var ziel = null # Gegner, um den sich der Kreis bildet (null: Kreis um sie)
var mitte_fest := false # Online-Duell: die Kreismitte kam von der echten Figur der Gegnerin (sync.gd)
var unterwegs := 0 # gezielte Pfeile in der Luft, die noch Schaden machen koennen
var salve_los := false
var stecken: MultiMesh
var steckende: Array = [] # {p, b: Basis, tief: Vector3, zeit, dauer}
var alt := 0.0
var laeuft := false
var puls := 0.0

func _mat(code: String, plus := false) -> ShaderMaterial:
	var s := Shader.new()
	s.code = (SPEZIAL.KOPF if plus else SPEZIAL.KOPF.replace("blend_add", "blend_mix")) + SPEZIAL.RAUSCH + FARBE.code(code)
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
	sh.code = FARBE.code(RUESTUNG)
	GOLD = FARBE.c(GOLD)
	BLAU = FARBE.c(BLAU)
	var art: Dictionary = s.FIGUREN[s.art]
	ruestung = s.modell.find_child(art.koerper, true, false)
	koerper = s.modell.find_child("UltKoerper", true, false)
	rest = s.modell.find_child("UltRest", true, false)
	schild = s.modell.find_child("Schild", true, false)
	fuell = OmniLight3D.new()
	fuell.light_color = Color(1.0, 0.96, 0.90)
	fuell.omni_range = 7.0
	fuell.light_cull_mask = 2
	fuell.visible = false
	add_child(fuell)
	# Die Daemonenkoenigin hat keine Verwandlung: sie behaelt Ruestung und Schild
	verwandlung = ruestung != null and koerper != null and rest != null
	if verwandlung:
		huelle.append(ruestung)
		for n in art.get("huelle", []):
			var x := s.modell.find_child(n, true, false) as MeshInstance3D
			if x:
				huelle.append(x)
		for x in huelle:
			x.set_meta("ult", _umziehen(x, true, sh))
	# Waehrend der Ult ohne Top und Hose: diese Flaechen werden unsichtbar, der Koerper (Haut) bleibt
	var unsichtbar := StandardMaterial3D.new()
	unsichtbar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	unsichtbar.albedo_color = Color(0, 0, 0, 0)
	for x in ([koerper, rest] if verwandlung else []):
		var l := _umziehen(x, false, sh)
		for i in l.size():
			var roh: Material = x.mesh.surface_get_material(i)
			if roh and roh.resource_name in art.get("ult_aus", []):
				l[i] = unsichtbar
			elif roh and roh.resource_name == "Haut_Ult":
				# Haut leicht glaenzen lassen (nur Parameter, jederzeit rueckgaengig)
				l[i].set_shader_parameter("rau", 0.30)
				l[i].set_shader_parameter("haut", 1.0)
				l[i].set_shader_parameter("farbe_an", 1.0)
				if art.get("haut_schatten", false):
					l[i].set_shader_parameter("tiefe", 1.0)
					l[i].set_shader_parameter("durchlicht", Color(1.0, 0.38, 0.26))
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
	licht.light_color = FARBE.c(Color(1.0, 0.78, 0.45))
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
	for i in 8:
		var x := _netz(_rohr(0.24, 11.0), sm, rand_saeulen)
		x.position = Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0)) * RADIUS * 0.95 + Vector3.UP * 5.5
		x.visible = true
	brocken = CPUParticles3D.new()
	brocken.emitting = false
	brocken.amount = 80
	brocken.lifetime = 2.0
	brocken.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	brocken.emission_ring_axis = Vector3.UP
	brocken.emission_ring_radius = RADIUS * 0.95
	brocken.emission_ring_inner_radius = RADIUS * 0.35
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
	glimmer.amount = 200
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
	glimmer.mesh = _korn(Vector3(0.022, 0.09, 0.022), FARBE.c(Color(2.6, 1.6, 0.5)))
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
	for i in 40:
		var r := RADIUS * 0.94 * sqrt((i + 1.6) / 41.6)
		plaetze.append(Vector2.from_angle(i * 2.39996) * r)
	_stecken_bauen()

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
var ziel_naechster := 0.0
var ziel_schaden := 0

func start() -> void:
	laeuft = true
	alt = 0.0
	ziel_naechster = HAGEL + SALVE_ZEIT + 0.2
	ziel_schaden = 0
	unterwegs = 0
	salve_los = false
	for x in spielerin.modell.find_children("*", "MeshInstance3D", true, false):
		x.layers = 2
	TON.spiel("q_laden", -2.0, 1.0, 0.0)
	naechster = HAGEL
	platz = 0
	plaetze.shuffle()
	pfeile.clear()
	sie = _boden(spielerin.global_position)
	mitte_fest = false
	ziel = _q_ziel()
	mitte = _boden(ziel.global_position) if ziel else sie
	_kreis_setzen()
	wirbel.global_position = sie
	for x in huelle:
		var l: Array = x.get_meta("ult")
		for i in l.size():
			x.set_surface_override_material(i, l[i])
	_setz("kante", 0.0)
	_setz("risse", 0.0)
	_setz("glanz", 0.0)

## Boden unter einem Punkt (oder der Punkt selbst ueber dem Abgrund)
func _boden(p: Vector3) -> Vector3:
	var h: Dictionary = spielerin.strahl(p + Vector3.UP * 0.7, p + Vector3.DOWN * 60.0)
	return h.position if h and h.position.y > -6.0 else p

## Alles, was zum Bannkreis gehoert, an "mitte" stellen
func _kreis_setzen() -> void:
	kreis.global_position = mitte + Vector3.UP * 0.06
	wand.global_position = mitte + Vector3.UP * 2.82
	himmel.global_position = mitte + Vector3.UP * 34.0
	finale.global_position = mitte + Vector3.UP * 29.5
	glimmer.global_position = mitte + Vector3.UP * 0.1
	brocken.global_position = mitte + Vector3.UP * 0.05
	rand_saeulen.global_position = mitte

## Power-up der Ritterin (Taste X): kurz im Ult-Koerper, ohne den restlichen Ult-Ablauf
func power(an: bool) -> void:
	if not verwandlung or laeuft:
		return
	for x in huelle:
		x.visible = not an
	if schild:
		schild.visible = not an
	koerper.visible = an
	rest.visible = an
	var p: Vector3 = spielerin.modell.global_position + Vector3.UP * 0.95
	if an:
		_splitter(p, Color(0.92, 0.90, 0.96), 0.25, 70, 7.0, Vector3(0.09, 0.15, 0.012))
	EFFEKTE.stoss(spielerin.get_parent(), p, GOLD, 36, 4.0, 0.06)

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
	for x in huelle:
		for i in x.mesh.get_surface_count():
			x.set_surface_override_material(i, null)
		x.visible = true
	if verwandlung:
		if schild:
			schild.visible = true
		koerper.visible = false
		rest.visible = false
	for x in [spirale, saeule, kreis, himmel, wand, reif, finale, blitze, licht, kranz, wirbel, rand_saeulen]:
		x.visible = false
	glimmer.emitting = false
	brocken.emitting = false

func _bersten() -> void:
	TON.spiel("q_bersten", 1.0, 1.0, 0.0)
	TON.spiel("frau_q", -3.0, 1.0, 0.0)
	TON.spiel("q_schweben", -9.0, 1.0, 0.0)
	for x in huelle:
		x.visible = false
	if verwandlung:
		if schild:
			schild.visible = false
		koerper.visible = true
		rest.visible = true
	var w := spielerin.get_parent()
	var p: Vector3 = spielerin.modell.global_position + Vector3.UP * 0.95
	if verwandlung:
		_splitter(p, Color(0.30, 0.17, 0.40) if FARBE.violett else Color(0.92, 0.90, 0.96), 0.25, 110, 9.5, Vector3(0.09, 0.15, 0.012))
	_splitter(p, FARBE.c(Color(1.0, 0.72, 0.25)), 1.2, 70, 12.0, Vector3(0.05, 0.10, 0.010))
	EFFEKTE.funken(w, p, Vector3.UP, FARBE.c(Color(1.0, 0.75, 0.35)), 90, 17.0, 180.0)
	EFFEKTE.ring(w, sie + Vector3.UP * 0.10, SIE_RADIUS * 1.35, GOLD, 0.7)
	EFFEKTE.ring(w, sie + Vector3.UP * 0.12, SIE_RADIUS * 0.7, BLAU, 0.5)
	EFFEKTE.risse(w, sie + Vector3.UP * 0.05, 6.5)
	_wellen(3, SIE_RADIUS * 1.3, 0.16, sie)
	_staub(46, 6.0, 1.5, sie, 3.6)
	_stern(p, 7.0, 0.40, true)
	spielerin.wucht = 3.8
	spielerin.ult_blitz = 0.30
	spielerin.halt(0.10, 0.08)
	puls = 1.0

## Mehrere Druckwellen nacheinander
func _wellen(zahl: int, radius: float, abstand: float, wo: Vector3) -> void:
	var t := create_tween()
	for i in zahl:
		t.tween_interval(abstand)
		t.tween_callback(func():
			if laeuft:
				EFFEKTE.ring(spielerin.get_parent(), wo + Vector3.UP * (0.14 + 0.02 * i), radius * (1.0 + 0.12 * i), BLAU if i % 2 == 0 else GOLD, 0.7)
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
	m.emission = FARBE.c(Color(1.0, 0.66, 0.25))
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
func _staub(menge: int, tempo: float, g: float, wo: Vector3, ring: float) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = menge
	c.lifetime = 1.3
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	c.emission_ring_axis = Vector3.UP
	c.emission_ring_radius = ring # rollt um die Mitte herum, nicht davor
	c.emission_ring_inner_radius = ring * 0.72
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
	c.global_position = wo + Vector3.UP * 0.25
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

## Ein Pfeil faellt senkrecht vom Himmel. Mit "gegner" folgt er ihm, solange er im Kreis steht, und trifft dann.
func _pfeil(x: float, z: float, gegner, gross := 1.0) -> bool:
	if pfeile.size() >= PFEILE:
		return false
	var oben := mitte.y + 1.7
	if gegner:
		oben = gegner.global_position.y + 1.0
	var h: Dictionary = spielerin.strahl(Vector3(x, oben, z), Vector3(x, oben - 60.0, z))
	var fest: bool = not h.is_empty() and h.position.y > -6.0
	var y := mitte.y + HOCH + (randf() * 5.0 if gross < 3.0 else 0.0)
	if gegner:
		y = gegner.global_position.y + HOCH * 0.6 # gezielte kommen etwas schneller an
	pfeile.append({"p": Vector3(x, y, z), "ziel": h.position.y if fest else -40.0, "fest": fest, "gegner": gegner, "gross": gross, "steckt": -1.0,
		"dreh": randf() * TAU, "neig": Vector3(randf_range(-0.05, 0.05), 1.0, randf_range(-0.05, 0.05)).normalized() if gegner == null and gross == 1.0 else Vector3.UP})
	return true

func _schiessen(t: float) -> void:
	# Lichtregen im Bannkreis (nur zum Ansehen)
	while naechster < t and naechster < HAGEL_ENDE:
		naechster += 0.05
		var o: Vector2 = plaetze[platz % plaetze.size()]
		platz += 1
		_pfeil(mitte.x + o.x, mitte.z + o.y, null)
	# Ploetzlich: die erste Salve stuerzt in Kurven auf den Gegner
	if not salve_los and t >= HAGEL:
		salve_los = true
		_salve()
	# Danach gezielte Pfeile, solange er im Kreis steht (der Rest bis Q_MAX_SCHADEN bleibt fuer das Finale)
	while ziel_naechster < t and ziel_naechster < HAGEL_ENDE:
		ziel_naechster += REGEN_ABSTAND
		var g = ziel
		if is_instance_valid(g) and g.lebt() and _im_kreis(g) and ziel_schaden + (unterwegs + 1) * PFEIL_SCHADEN <= Q_MAX_SCHADEN - FINALE_SCHADEN:
			if _pfeil(g.global_position.x, g.global_position.z, g):
				pfeile[-1].schaden = true
				unterwegs += 1

func _q_ziel():
	var bester = null
	var w := Q_REICHWEITE
	for g in spielerin.gegner_liste():
		if g == spielerin or not g.lebt() or (g.has_method("sichtbar") and not g.sichtbar()):
			continue
		var d: float = g.global_position.distance_to(spielerin.global_position)
		if d < w:
			w = d
			bester = g
	return bester

## Erste Salve: aus dem Himmelskreis ueber dem Gegner, schnell und zielsuchend in Kurven
func _salve() -> void:
	TON.spiel("q_grosser_pfeil", -8.0, 1.6, 0.0)
	var g = ziel if is_instance_valid(ziel) and ziel.lebt() else null
	var w0 := randf() * TAU
	for i in SALVE:
		var w := w0 + TAU * i / SALVE
		var a := mitte + Vector3(cos(w) * 3.5, 15.0 + randf_range(-1.5, 2.0), sin(w) * 3.5)
		var b: Vector3 = g.global_position + Vector3.UP if g else mitte + Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0))
		_kurven_pfeil(g, a, b, SALVE_ZEIT * randf_range(0.85, 1.1), -0.035 * i)

func _kurven_pfeil(g, a: Vector3, b: Vector3, dauer: float, verzug: float) -> void:
	var seite := (b - a).cross(Vector3.UP).normalized() * randf_range(-5.0, 5.0)
	var c := (a + b) * 0.5 + seite + Vector3.UP * randf_range(2.0, 5.0)
	pfeile.append({"p": a, "a": a, "c": c, "b": b, "t": verzug / dauer, "dauer": dauer, "jagt": g, "v": Vector3.ZERO, "frei": -1.0,
		"gross": 1.2, "steckt": -1.0, "dreh": randf() * TAU, "neig": (a - b).normalized(), "gegner": null, "fest": false, "ziel": -40.0})

## Salven-Pfeil: Kurve zum Gegner, folgt ihm bis zuletzt und trifft sicher
func _kurve(q: Dictionary, delta: float) -> bool:
	var vorher: Vector3 = q.p
	var g = q.jagt
	var da: bool = is_instance_valid(g) and g.lebt()
	if q.frei < 0.0:
		q.t += delta / q.dauer
		if q.t <= 0.0:
			return true
		if da:
			q.b = g.global_position + Vector3.UP
		var t := minf(q.t, 1.0)
		var p: Vector3 = q.a.lerp(q.c, t).lerp(q.c.lerp(q.b, t), t)
		q.v = (p - vorher) / maxf(delta, 0.0001)
		q.p = p
		if q.t >= 1.0:
			q.frei = 0.0
	else:
		q.frei += delta
		q.p += q.v * delta
		if q.frei > 1.0:
			return false
	if q.v.length() > 0.01:
		q.neig = -q.v.normalized()
	if da:
		var n := Geometry3D.get_closest_points_between_segments(vorher, q.p, g.global_position + Vector3.UP * 0.15, g.global_position + Vector3.UP * 1.65)
		if n[0].distance_to(n[1]) < 0.42 or q.frei >= 0.0:
			if ziel_schaden + PFEIL_SCHADEN <= Q_MAX_SCHADEN and spielerin.schlag(g, q.p, PFEIL_SCHADEN, 0.0) == "getroffen":
				ziel_schaden += PFEIL_SCHADEN
			_stern(n[1], 1.8, 0.2)
			EFFEKTE.funken(spielerin.get_parent(), n[1], -q.v.normalized(), GOLD, 14, 7.0, 60.0)
			EFFEKTE.stoss(spielerin.get_parent(), n[1], FARBE.c(Color(1.0, 0.85, 0.55)), 10, 3.0, 0.05)
			return false
	# Mit Ziel fliegen die magischen Pfeile durch die Ruinen. Ohne Ziel schlagen sie in den Boden und bleiben stecken
	var h: Dictionary = spielerin.strahl(vorher, q.p) if q.t > 0.5 and not da else {}
	if h:
		q.p = h.position
		q.steckt = 0.0
		_einschlag(q.p, 1.0)
		_stecken(q.p, q.neig)
	return true

func _fliegen(delta: float) -> void:
	var bleibt := []
	for q in pfeile:
		if q.steckt >= 0.0:
			q.steckt += delta
			if q.steckt < 0.42:
				bleibt.append(q)
			continue
		if q.has("a"):
			if _kurve(q, delta):
				bleibt.append(q)
			continue
		if q.gegner != null:
			var g = q.gegner
			if is_instance_valid(g) and g.lebt() and _im_kreis(g):
				q.p.x = g.global_position.x
				q.p.z = g.global_position.z
				# Trifft ihn von oben
				if q.get("schaden", false) and q.p.y - TEMPO * delta <= g.global_position.y + 1.7:
					unterwegs -= 1
					var p: Vector3 = g.global_position + Vector3.UP * 1.3
					if ziel_schaden + PFEIL_SCHADEN <= Q_MAX_SCHADEN - FINALE_SCHADEN and spielerin.schlag(g, p + Vector3.UP, PFEIL_SCHADEN, 0.0) == "getroffen":
						ziel_schaden += PFEIL_SCHADEN
					_stern(p, 1.8, 0.2)
					EFFEKTE.funken(spielerin.get_parent(), p, Vector3.UP, GOLD, 14, 7.0, 70.0)
					EFFEKTE.ring(spielerin.get_parent(), g.global_position + Vector3.UP * 0.08, 1.6, GOLD, 0.3)
					continue
			else:
				# Er ist aus dem Kreis: der Pfeil faellt an der letzten Stelle in den Boden
				if q.get("schaden", false):
					q.schaden = false
					unterwegs -= 1
				q.gegner = null
				var h: Dictionary = spielerin.strahl(Vector3(q.p.x, q.p.y, q.p.z), Vector3(q.p.x, q.p.y - 80.0, q.p.z))
				q.fest = not h.is_empty() and h.position.y > -6.0
				q.ziel = h.position.y if q.fest else -40.0
		q.p.y -= TEMPO * delta
		if q.p.y <= q.ziel:
			q.p.y = q.ziel
			if q.fest:
				q.steckt = 0.0 if q.gross < 3.0 else 0.28 # der grosse verschwindet sofort
				_einschlag(q.p, q.gross)
				if q.gross < 3.0:
					_stecken(q.p, q.neig)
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
		var sichtbar := 0.0 if q.has("a") and q.t <= 0.0 else 1.0
		schwarm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(s * (1.0 - 0.6 * weg), minf(s, 2.6) * (1.0 - 0.5 * weg), s * (1.0 - 0.6 * weg))), q.p))
		schwarm.set_instance_custom_data(i, Color((1.0 - weg * weg) * sichtbar, 0, 0, 0))

func _einschlag(p: Vector3, gross: float) -> void:
	var w := spielerin.get_parent()
	if gross < 3.0:
		TON.ort("q_pfeil", p, -5.0, 1.0, 0.12)
	EFFEKTE.ring(w, p + Vector3.UP * 0.08, (1.5 if gross < 3.0 else 2.0) * gross, GOLD, 0.36)
	EFFEKTE.funken(w, p + Vector3.UP * 0.1, Vector3.UP, FARBE.c(Color(1.0, 0.72, 0.32)), 10, 9.0, 60.0)
	if gross < 3.0:
		_stern(p + Vector3.UP * 0.25, 1.7 * gross, 0.20)
	if randf() < 0.35:
		EFFEKTE.risse(w, p + Vector3.UP * 0.05, 1.1 * gross)
	spielerin.wucht = maxf(spielerin.wucht, 0.9)
	puls = maxf(puls, 0.35)

# ---------------------------------------------------------------- Steckende Pfeile (nur Optik)
## Lichtpfeile, die nach dem Einschlag im Boden stecken bleiben, sich ansammeln und nach einigen Sekunden versinken.
## Keine Kollision, kein Schaden. Ein Netz fuer alle (MultiMesh), bleibt auch nach dem Ende der Ult sichtbar.
func _stecken_bauen() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Schaft: drei gekreuzte Streifen, Spitze unten bei 0, Ende oben bei 0.9 (COLOR.r = 0)
	for k in 3:
		var r := Vector3(cos(PI * k / 3.0), 0, sin(PI * k / 3.0)) * 0.05
		var e := [[-r, Vector2(0, 0)], [r, Vector2(1, 0)], [r + Vector3.UP * 0.9, Vector2(1, 1)], [-r + Vector3.UP * 0.9, Vector2(0, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(0, 0, 0))
			st.set_uv(e[i][1])
			st.add_vertex(e[i][0])
	# Federn: drei schraeg nach hinten gezogene Flaechen am oberen Ende (COLOR.r = 1)
	for k in 3:
		var o := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0))
		var e := [[Vector3.UP * 0.60, Vector2(0, 0)], [o * 0.085 + Vector3.UP * 0.68, Vector2(1, 0)], [o * 0.085 + Vector3.UP * 0.88, Vector2(1, 1)], [Vector3.UP * 0.86, Vector2(0, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 0, 0))
			st.set_uv(e[i][1])
			st.add_vertex(e[i][0])
	stecken = MultiMesh.new()
	stecken.transform_format = MultiMesh.TRANSFORM_3D
	stecken.use_custom_data = true
	stecken.mesh = st.commit()
	stecken.instance_count = STECKEN
	stecken.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = stecken
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.custom_aabb = AABB(Vector3(-200, -100, -200), Vector3(400, 300, 400))
	mi.material_override = _mat("""varying float a; varying float glut; varying float saat;
void vertex() { a = INSTANCE_CUSTOM.x; glut = INSTANCE_CUSTOM.y; saat = INSTANCE_CUSTOM.z; }
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; float y = UV.y;
	float fl = 0.85 + 0.15 * sin(TIME * 7.0 + saat * 40.0 + y * 6.0);
	vec3 farbe; float al;
	if (COLOR.r < 0.5) {
		// Schaft: heller Kern mit weichem Schein, Spitze und Ende leuchten etwas staerker
		float kern = smoothstep(0.32, 0.08, x); float schein = exp(-x * 3.5) * 0.45;
		float enden = exp(-y * 18.0) * 0.8 + exp(-(1.0 - y) * 25.0) * 0.4;
		farbe = mix(vec3(1.0, 0.55, 0.12) * 1.8, vec3(1.0, 0.95, 0.82) * 3.0, clamp(kern + enden * 0.5, 0.0, 1.0));
		al = clamp(kern + schein + enden * 0.4, 0.0, 1.0);
	} else {
		// Federn: Lichtflaeche mit heller Aussenkante und feinen Rippen
		float u = UV.x; float v = UV.y;
		float kante = exp(-(1.0 - u) * 14.0) + exp(-v * 16.0) * 0.5;
		float rippen = pow(abs(sin((u * 0.6 + v) * 34.0)), 6.0) * 0.35;
		farbe = mix(vec3(1.0, 0.50, 0.10) * 1.5, vec3(1.0, 0.92, 0.72) * 2.6, clamp(kante, 0.0, 1.0));
		al = clamp(0.20 + kante * 0.9 + rippen, 0.0, 1.0) * smoothstep(1.0, 0.86, v + u * 0.1);
	}
	ALBEDO = farbe * (1.05 + glut) * fl;
	ALPHA = al * a;
}""")
	add_child(mi)

## Neuer steckender Pfeil: Spitze etwas im Boden, leicht schraeg ("neig" zeigt von der Spitze zum Ende)
func _stecken(p: Vector3, neig: Vector3) -> void:
	var r := neig.normalized()
	if r.y < 0.45:
		r = Vector3(r.x, 0.45, r.z).normalized()
	r = (r + Vector3(randf_range(-0.28, 0.28), 0.0, randf_range(-0.28, 0.28))).normalized()
	if steckende.size() >= STECKEN:
		steckende.pop_front()
	var b := Basis(Quaternion(Vector3.UP, r)) * Basis(Vector3.UP, randf() * TAU)
	steckende.append({"p": p - r * randf_range(0.10, 0.22), "b": b.scaled_local(Vector3.ONE * randf_range(0.9, 1.15)), "r": r, "zeit": 0.0, "dauer": randf_range(5.0, 8.0), "saat": randf()})

## Jedes Bild, auch wenn die Ult vorbei ist: aufleuchten, stecken, dann langsam versinken und verblassen
func _stecken_takt(delta: float) -> void:
	if steckende.is_empty():
		if stecken.visible_instance_count != 0:
			stecken.visible_instance_count = 0
		return
	var bleibt := []
	for s in steckende:
		s.zeit += delta
		if s.zeit < s.dauer + 1.8:
			bleibt.append(s)
	steckende = bleibt
	stecken.visible_instance_count = steckende.size()
	for i in steckende.size():
		var s: Dictionary = steckende[i]
		var sinkt := smoothstep(s.dauer, s.dauer + 1.8, s.zeit)
		var p: Vector3 = s.p - s.r * 0.95 * sinkt
		stecken.set_instance_transform(i, Transform3D(s.b, p))
		var glut := 1.4 * exp(-s.zeit * 5.0) + 0.25 * (1.0 - sinkt)
		stecken.set_instance_custom_data(i, Color(minf(s.zeit * 12.0, 1.0) * (1.0 - smoothstep(0.35, 1.0, sinkt)), glut, s.saat, 0))
func _grosser_einschlag() -> void:
	var w := spielerin.get_parent()
	finale.visible = true
	create_tween().tween_method(func(x): finale.material_override.set_shader_parameter("t", x), 0.0, 1.0, 0.75)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.10, RADIUS * 2.0, GOLD, 0.85)
	EFFEKTE.ring(w, mitte + Vector3.UP * 0.13, RADIUS * 1.3, BLAU, 0.65)
	EFFEKTE.risse(w, mitte + Vector3.UP * 0.05, RADIUS * 1.4)
	_wellen(4, RADIUS * 1.8, 0.12, mitte)
	EFFEKTE.funken(w, mitte + Vector3.UP * 0.3, Vector3.UP, GOLD, 110, 20.0, 78.0)
	_staub(64, 8.0, 1.9, mitte, RADIUS * 0.75)
	_stern(mitte + Vector3.UP * 1.2, 11.0, 0.45, true)
	spielerin.wucht = 4.4
	spielerin.ult_blitz = 0.35
	spielerin.halt(0.12, 0.06)
	puls = 1.0
	# Wer noch im Bannkreis steht, bekommt den Rest ab (zaehlt zu den hoechstens Q_MAX_SCHADEN)
	for g in spielerin.gegner_liste():
		if g != spielerin and g.lebt() and _im_kreis(g):
			var rest_ := mini(FINALE_SCHADEN, Q_MAX_SCHADEN - ziel_schaden)
			if rest_ > 0 and spielerin.schlag(g, mitte, rest_, 0.5) == "getroffen":
				ziel_schaden += rest_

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
		var u := mitte + _hinter_ihr(RADIUS * randf_range(0.45, 1.0), mitte, k)
		_blitz(u + Vector3(randf_range(-3, 3), 24.0, randf_range(-3, 3)), u, 0.055, k.global_position)
	for i in int(4 * staerke):
		_blitz(sie + _hinter_ihr(randf_range(1.6, 4.2), p, k) + Vector3.UP * 0.1, s, 0.035, k.global_position)
	blitz_netz.surface_end()

# ---------------------------------------------------------------- Jedes Bild
## Online-Duell: Kreismitte von der echten Figur uebernehmen, danach folgt der Kreis nicht mehr
func mitte_festlegen(p: Vector3) -> void:
	mitte = p
	mitte_fest = true
	_kreis_setzen()

func _process(delta: float) -> void:
	if spielerin:
		FARBE.fuer(spielerin)
	_stecken_takt(delta)
	if not laeuft:
		return
	var t: float = spielerin.ult_zeit
	if t <= 0.0:
		return
	var fuss: float = spielerin.modell.global_position.y
	puls = maxf(0.0, puls - delta * 3.0)
	# --- Der Bannkreis folgt dem Gegner, bis die Pfeile kommen; sie wendet sich ihm zu
	var ziel_da: bool = is_instance_valid(ziel) and ziel.lebt()
	if ziel_da and t < HAGEL and not mitte_fest:
		mitte = mitte.lerp(_boden(ziel.global_position), 1.0 - exp(-12.0 * delta))
		_kreis_setzen()
	if alt < HAGEL and t >= HAGEL:
		# Ab hier steht der Kreis: im Online-Duell bekommt die andere Seite genau diese Mitte
		spielerin._melde("q_mitte", [mitte])
	# Die Netz-Gegnerin dreht sich nicht selbst (ihre Blickrichtung kommt aus dem Netz)
	if ziel_da and t < FINALE and not spielerin.netz:
		var zu: Vector3 = ziel.global_position - spielerin.global_position
		if Vector2(zu.x, zu.z).length() > 0.5:
			spielerin.modell.rotation.y = lerp_angle(spielerin.modell.rotation.y, atan2(zu.x, zu.z), 1.0 - exp(-5.0 * delta))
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
	licht.global_position = mitte + Vector3.UP * 2.6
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
	if verwandlung and alt < RUECK and t >= RUECK:
		TON.spiel("q_ruestung", -2.0, 1.0, 0.0)
	if alt < FINALE and t >= FINALE:
		TON.spiel("q_finale", 2.0, 1.0, 0.0)
		_grosser_einschlag()
	if verwandlung and t >= RUECK and t < RUECK_ENDE:
		var s := lerpf(-0.10, 2.05, smoothstep(RUECK, RUECK_ENDE, t))
		if alt < RUECK:
			for x in huelle:
				x.visible = true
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
		if schild and not schild.visible and s > 1.15:
			schild.visible = true
			_stern(schild.global_transform * schild.get_aabb().get_center() if schild is VisualInstance3D else reif.global_position, 1.6, 0.25)
	elif verwandlung and t >= RUECK_ENDE and alt < RUECK_ENDE:
		koerper.visible = false
		rest.visible = false
		reif.visible = false
		_setz("kante", 0.0)
		for x in huelle:
			for i in x.mesh.get_surface_count():
				x.set_surface_override_material(i, null)
		_stern(reif.global_position, 4.0, 0.35, true)
		EFFEKTE.ring(spielerin.get_parent(), Vector3(reif.global_position.x, fuss + 0.08, reif.global_position.z), 3.0, GOLD, 0.5)
	alt = t
