extends Node3D
## Eis- und Feuerpfeil auf der Getroffenen (PLAN_BOGEN.md 4.4), fuer alle vier Figuren.
## Eis: Eis waechst in 0,6 s von unten nach oben. Wo es ist, verschwindet die Kleidung, darunter der zweite Skin.
## 3 s eingefroren (ab dem Treffer): Haltung und Animation stehen still, in der Luft haengt sie fest. Dann zerspringt
## das Eis mit Fluegeln bzw. Umhang, die Kleidung waechst in 4 s von unten nach oben nach (leuchtende Naht in ihrer
## Farbe), Fluegel bzw. Umhang zuletzt.
## Feuer: Die Kleidung brennt von der Trefferstelle aus in 2 s weg (verkohlte, gluehende Raender), 10 s Flammen mit
## 8 Schaden pro Sekunde, danach waechst sie nach wie beim Eis. Solange etwas fehlt, kann sie nicht fliegen.
## Wie power.gd: eigene Kopien der Ult-Materialien, am Ende kommen die vorherigen Override-Materialien exakt zurueck.
## Online entscheidet die Getroffene (spielerin.gd treffer) und meldet "zustand"; die Netz-Kopie zeigt nur die Bilder.

const ULT := preload("res://ult.gd")
const EFFEKTE := preload("res://effekte.gd")

const WACHSEN := 0.6 # Eis waechst so lange
const EIS := 3.0 # so lange eingefroren (ab dem Treffer)
const BRENNEN := 2.0 # so lange frisst sich das Feuer ueber die Kleidung
const FEUER := 10.0 # so lange brennt sie
const FEUER_SCHADEN := 8 # pro Sekunde
const NACH := 4.0 # Kleidung waechst nach
const ZURUECK := 0.45 # danach kommen Fluegel bzw. Umhang zurueck
const OBEN := 2.0 # ueber dieser Hoehe (ueber den Fuessen) ist alles erfasst
const AUS := 9.0 # Kante "aus" (weit weg)
const EIS_FARBE := Color(0.50, 0.80, 1.0)
const GLUT := Color(1.0, 0.42, 0.08)
# Knochenpaare fuer Kristalle und Flammen: [von, bis, Radius des Koerperteils]
const TEILE := [["hips", "spine", 0.15], ["spine", "chest", 0.14], ["chest", "neck", 0.15], ["neck", "head", 0.06], ["head", "", 0.10],
	["upperarmL", "forearmL", 0.055], ["forearmL", "handL", 0.045], ["upperarmR", "forearmR", 0.055], ["forearmR", "handR", 0.045],
	["thighL", "shinL", 0.085], ["shinL", "footL", 0.06], ["thighR", "shinR", 0.085], ["shinR", "footR", 0.06]]
const FLAMMEN_AN := ["hips", "spine", "chest", "upperarmL", "upperarmR", "forearmL", "forearmR", "thighL", "thighR", "shinL", "shinR"]

## Zusatz fuer den Ruestungs-Shader der Ult (wie power.gd): drei Kanten, jede > 0 heisst "Kleidung ist hier weg".
## Eis: unter z_eis weg. Nachwachsen: ueber z_nach weg. Feuer: im Kreis z_radius um z_mitte weg.
const ZUSATZ := """uniform float z_an = 0.0; uniform float z_teil = 1.0; uniform float z_boden = 0.0;
uniform float z_eis = -9.0; uniform float z_nach = 9.0; uniform vec3 z_mitte = vec3(0.0); uniform float z_radius = -9.0;
uniform vec4 z_naht : source_color = vec4(0.5, 0.85, 1.0, 1.0); uniform float z_naht_an = 0.0;
uniform vec4 z_glut : source_color = vec4(1.0, 0.42, 0.08, 1.0); uniform float z_glut_an = 0.0;
float z_rand(vec3 w) { return (rauschen(w * 11.0) - 0.5) * 0.07 + (rauschen(w * 31.0) - 0.5) * 0.03; }
"""
const ZUSATZ_ANFANG := """	float z_d1 = -9.0; float z_d2 = -9.0; float z_d3 = -9.0;
	if (z_an > 0.5) {
		float fr = z_rand(ort); float hh = ort.y - z_boden;
		z_d1 = z_eis - hh + fr; z_d2 = hh - z_nach - fr; z_d3 = z_radius - distance(ort, z_mitte) + fr * 2.2;
		float zl = max(z_d1, max(z_d2, z_d3));
		if (z_teil > 0.0) { if (zl > 0.0) discard; } else { if (zl <= 0.0) discard; }
	}
"""
const ZUSATZ_ENDE := """	vec3 z_licht = vec3(0.0);
	if (z_an > 0.5) {
		z_licht += z_naht.rgb * exp(-abs(z_d2) * 38.0) * z_naht_an * 3.0;
		if (z_teil > 0.0 && z_glut_an > 0.0) {
			float verkohlt = clamp(exp(z_d3 * 20.0) * 1.3, 0.0, 1.0);
			ALBEDO *= 1.0 - 0.9 * verkohlt * z_glut_an;
			float fl = 0.6 + 0.8 * rauschen(ort * 27.0 + vec3(0.0, TIME * 6.0, 0.0));
			z_licht += z_glut.rgb * exp(z_d3 * 55.0) * 2.4 * fl * z_glut_an;
		}
	}
	EMISSION = licht + z_licht;"""

## Eishuelle: leicht aufgeblaehte Kopie der Netze, blau und durchscheinend, mit Rissen, waechst mit der Eiskante
const EIS_SHADER := """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float dicke = 0.014; uniform float hoehe = -9.0; uniform float boden = 0.0; uniform float staerke = 1.0;
uniform vec4 farbe : source_color = vec4(0.50, 0.80, 1.0, 1.0);
varying vec3 ort; varying vec3 lokal;
vec3 h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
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
void vertex() {
	VERTEX += NORMAL * dicke * (0.6 + 0.9 * rauschen(VERTEX * 9.0));
	lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float fr = (rauschen(ort * 11.0) - 0.5) * 0.07 + (rauschen(ort * 31.0) - 0.5) * 0.03;
	float d = hoehe - (ort.y - boden) + fr;
	if (d < 0.0) discard;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float riss = smoothstep(0.07, 0.015, spalt(lokal * 8.0));
	ALBEDO = mix(farbe.rgb * 0.45, vec3(0.90, 0.97, 1.0), clamp(fres * 0.6 + riss * 0.5, 0.0, 1.0));
	ROUGHNESS = 0.06 + 0.22 * rauschen(lokal * 40.0);
	SPECULAR = 0.9;
	EMISSION = farbe.rgb * (0.10 + fres * 0.50) + vec3(0.80, 0.95, 1.0) * riss * 0.30 + farbe.rgb * exp(-d * 40.0) * 1.6;
	ALPHA = clamp((0.36 + fres * 0.50 + riss * 0.30) * staerke, 0.0, 1.0);
}"""

const KRISTALL_SHADER := """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 farbe : source_color = vec4(0.50, 0.80, 1.0, 1.0);
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = mix(farbe.rgb * 0.55, vec3(0.92, 0.98, 1.0), fres);
	ROUGHNESS = 0.05; SPECULAR = 1.0;
	EMISSION = farbe.rgb * (0.25 + fres * 0.9);
	ALPHA = 0.55 + 0.4 * fres;
}"""

var s: Node3D # die Figur (spielerin.gd)
var ult: Node3D
var sk: Skeleton3D
var geht := false # Kleidung und zweiter Skin vorhanden (ult.verwandlung)
var netze: Array = [] # [MeshInstance3D, eigene Materialien]
var vorher: Array = [] # [MeshInstance3D, Override-Materialien davor]
var mats: Array = [] # alle eigenen ShaderMaterialien
var kleidung := false # eigene Materialien liegen gerade auf
var huelle_ids: Array = [] # instance ids der Kleidungsnetze
var umhang_netze: Array[MeshInstance3D] = [] # Daemonin: Umhang (aus, bis alles nachgewachsen ist)
var fluegel_knochen: Array[int] = [] # Ritterin: Fluegelwurzeln (werden auf 0 skaliert)
var naht := Color(1.0, 0.72, 0.30) # Farbe der Naht beim Nachwachsen (Farbe der Getroffenen)

var phase := "" # "", "eis", "brennt", "nach", "fluegel"
var zeit := 0.0
var feuer_zeit := 0.0 # seit dem letzten Feuerpfeil
var feuer_schlaege := 0 # so oft hat das Feuer seitdem geschadet
var eis_kante := -AUS # aktuelle Kanten (siehe ZUSATZ)
var nach_kante := AUS
var radius := -AUS
var brand_knochen := -1
var brand_lokal := Vector3.ZERO
var fluegel := 1.0 # 1 = Fluegel/Umhang da
var ansehen := false # Netz-Kopie: nur Bilder, kein Schaden

var halter: SkeletonModifier3D # haelt die Haltung beim Eis und blendet die Fluegel aus
var halten := false
var posen: Array[Transform3D] = []
var schalen: Array[MeshInstance3D] = [] # Eishuelle
var eis_mat: ShaderMaterial
var kristall_mm: MultiMesh
var kristall_mi: MultiMeshInstance3D
var kristalle: Array = [] # [Transform3D voll, Hoehe ueber den Fuessen]
var flammen: Array = [] # [CPUParticles3D, Knochen, BoneAttachment3D]
var asche: CPUParticles3D # dunkle Flocken
var glut: CPUParticles3D # kleine Funken, die aufsteigen
var licht: OmniLight3D

class Halter extends SkeletonModifier3D:
	var z: Node
	func _process_modification_with_delta(_d: float) -> void:
		if z:
			z.halter_takt(get_skeleton())

func einrichten(figur: Node3D) -> void:
	s = figur
	ult = s.ult_effekt
	sk = s.skelett
	geht = ult != null and ult.verwandlung
	var d: Dictionary = s.FIGUREN[s.art]
	naht = d.get("effekt", Color(0.70, 0.42, 1.0) if d.get("violett", false) else Color(1.0, 0.72, 0.30))
	if geht:
		var sh := _geteilt("kleid")
		for x: MeshInstance3D in ult.huelle:
			netze.append([x, _kopien(x.get_meta("ult"), sh, 1.0)])
			huelle_ids.append(x.get_instance_id())
		for x: MeshInstance3D in [ult.koerper, ult.rest]:
			var l := []
			for i in x.mesh.get_surface_count():
				l.append(x.get_surface_override_material(i))
			netze.append([x, _kopien(l, sh, -1.0)])
	for n in ["UmhangL", "UmhangR"]:
		var u := s.modell.find_child(n, true, false) as MeshInstance3D
		if u:
			umhang_netze.append(u)
	if umhang_netze.is_empty():
		for n in ["wingL1", "wingR1"]:
			var k := sk.find_bone(n)
			if k >= 0 and sk.get_bone_name(sk.get_bone_parent(k)) == "chest":
				fluegel_knochen.append(k)
	eis_mat = ShaderMaterial.new()
	eis_mat.shader = _geteilt("eis")
	eis_mat.set_shader_parameter("farbe", EIS_FARBE)
	# Kristalle (in der Welt, sie stehen ja still)
	kristall_mm = MultiMesh.new()
	kristall_mm.transform_format = MultiMesh.TRANSFORM_3D
	kristall_mm.mesh = _kristall_netz()
	kristall_mi = MultiMeshInstance3D.new()
	kristall_mi.multimesh = kristall_mm
	kristall_mi.top_level = true
	kristall_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kristall_mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	kristall_mi.visible = false
	add_child(kristall_mi)
	licht = OmniLight3D.new()
	licht.light_color = GLUT
	licht.omni_range = 2.8
	licht.top_level = true
	licht.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	licht.shadow_enabled = false
	licht.visible = false
	add_child(licht)
	halter = Halter.new()
	halter.z = self
	halter.name = "ZustandHalter"
	sk.add_child(halter) # als letzter Modifier: nach Animation, Physik und IK

## Ein Shader-Objekt je Art fuer alle Figuren (der Code ist bei allen gleich): so kennt Godot ihn nach dem
## Vorwaermen schon und muss beim ersten Eis- oder Feuerpfeil nichts mehr uebersetzen
static var _shader_je_art := {}
static func _geteilt(art: String) -> Shader:
	if not _shader_je_art.has(art):
		var sh := Shader.new()
		sh.code = _shader_code() if art == "kleid" else (EIS_SHADER if art == "eis" else KRISTALL_SHADER)
		_shader_je_art[art] = sh
	return _shader_je_art[art]

## Shader-Code: Ruestungs-Shader der Ult plus Kanten fuer Eis, Feuer und Nachwachsen
static func _shader_code() -> String:
	var c: String = ULT.RUESTUNG
	var frag := "void fragment() {\n"
	if not frag in c or not "EMISSION = licht;" in c:
		push_error("zustand.gd: Ruestungs-Shader der Ult hat sich geaendert")
	c = c.replace(frag, ZUSATZ + frag + ZUSATZ_ANFANG)
	c = c.replace("EMISSION = licht;", ZUSATZ_ENDE)
	return c

func _kopien(l: Array, sh: Shader, teil: float) -> Array:
	var neu := []
	for a in l:
		if a is ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = sh
			for u in a.shader.get_shader_uniform_list():
				var v = a.get_shader_parameter(u.name)
				if v != null:
					m.set_shader_parameter(u.name, v)
			m.set_shader_parameter("kante", 0.0)
			m.set_shader_parameter("risse", 0.0)
			m.set_shader_parameter("glanz", 0.0)
			m.set_shader_parameter("z_teil", teil)
			m.set_shader_parameter("z_naht", naht)
			m.set_shader_parameter("z_glut", GLUT)
			mats.append(m)
			neu.append(m)
		else:
			neu.append(a) # z. B. das unsichtbare Material fuer Top und Hose
	return neu

## Kristall: sechseckige Doppelpyramide, Fuss im Ursprung, Spitze bei y = 1
static func _kristall_netz() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector3] = []
	for i in 6:
		var w := TAU * i / 6.0
		ring.append(Vector3(cos(w) * 0.32, 0.22, sin(w) * 0.32))
	for i in 6:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 6]
		for tri in [[Vector3.ZERO, b, a], [a, b, Vector3(0, 1, 0)]]:
			var n: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
			for p: Vector3 in tri:
				st.set_normal(n)
				st.add_vertex(p)
	var m := ShaderMaterial.new()
	m.shader = _geteilt("kristall")
	m.set_shader_parameter("farbe", EIS_FARBE)
	st.set_material(m)
	return st.commit()

# ---------------------------------------------------------------- Abfragen (spielerin.gd)
func eingefroren() -> bool:
	return phase == "eis"

func brennt() -> bool:
	return phase == "brennt"

func flug_gesperrt() -> bool:
	return phase != ""

# ---------------------------------------------------------------- Treffer
## art "eis" oder "feuer", punkt: Trefferstelle (Welt). nur_bild: Netz-Kopie (kein Schaden, keine Meldung)
func treffer(art: String, punkt: Vector3, nur_bild := false) -> void:
	if not s.lebt() or s.im_finisher or s.ult_zeit > 0.0 or (ult and ult.laeuft):
		return # waehrend der Ult und im Finisher nur der Einschlag
	ansehen = nur_bild or s.netz
	if not ansehen:
		s._melde("zustand", [art, punkt])
	if art == "eis":
		_eis_start()
	elif art == "feuer":
		_feuer_start(punkt)

func _kleidung_an() -> void:
	# Nicht waehrend Power-up (es benutzt dieselben Netze) oder ohne zweiten Skin
	if kleidung or not geht or s.power_zeit > 0.0 or (s.power_effekt and s.power_effekt.zustand != ""):
		return
	kleidung = true
	vorher.clear()
	for n in netze:
		var x: MeshInstance3D = n[0]
		var alt := []
		for i in x.mesh.get_surface_count():
			alt.append(x.get_surface_override_material(i))
			x.set_surface_override_material(i, n[1][i])
		vorher.append([x, alt])
		x.visible = true
	_setz("z_an", 1.0)

func _kleidung_aus() -> void:
	if not kleidung:
		return
	kleidung = false
	for v in vorher:
		var x: MeshInstance3D = v[0]
		for i in v[1].size():
			x.set_surface_override_material(i, v[1][i])
	vorher.clear()
	for x: MeshInstance3D in ult.huelle:
		x.visible = true
	ult.koerper.visible = false
	ult.rest.visible = false

func _setz(n: String, w) -> void:
	for m: ShaderMaterial in mats:
		m.set_shader_parameter(n, w)

func _eis_start() -> void:
	if phase == "eis":
		return # schon eingefroren: das Eis haelt nicht laenger
	if phase == "brennt":
		_flammen(false) # Eis loescht das Feuer, verbrannte Stellen bleiben frei
	var vorher_phase := phase
	phase = "eis"
	zeit = 0.0
	eis_kante = -0.05
	if vorher_phase != "nach" and vorher_phase != "brennt":
		nach_kante = AUS
	_kleidung_an()
	fluegel = minf(fluegel, 1.0)
	if not ansehen:
		s.eis_start()
	s.baum.active = false # Animation steht
	halten = true
	posen.clear() # der Halter merkt sich im naechsten Bild die fertige Haltung
	sk.move_child(halter, -1)
	_schalen_an()
	s._ton("eis_wachsen", -2.0, 1.0, 0.04)
	EFFEKTE.stoss(s.get_parent(), s.global_position + Vector3.UP * 0.2, EIS_FARBE, 24, 2.0, 0.035)

func _feuer_start(punkt: Vector3) -> void:
	if phase == "eis":
		_zerspringen() # Feuer sprengt das Eis
	if phase != "brennt":
		phase = "brennt"
		zeit = 0.0
		radius = 0.0
		_kleidung_an()
		_setz("z_glut_an", 1.0)
		_setz("z_naht_an", 0.0)
		_brandstelle(punkt)
		s._ton("feuer_an", -3.0, 1.0, 0.05)
	feuer_zeit = 0.0 # ein neuer Feuerpfeil faengt die 10 s von vorn an
	feuer_schlaege = 0
	if not ansehen:
		s.brand_start()
	EFFEKTE.funken(s.get_parent(), punkt, Vector3.UP, GLUT, 30, 5.0, 70.0)

## Brandstelle haengt am naechsten Knochen und bewegt sich mit
func _brandstelle(p: Vector3) -> void:
	brand_knochen = -1
	var weit := INF
	for t in TEILE:
		var k := sk.find_bone(t[0])
		if k < 0:
			continue
		var g := sk.global_transform * sk.get_bone_global_pose(k)
		var dd := g.origin.distance_to(p)
		if dd < weit:
			weit = dd
			brand_knochen = k
			brand_lokal = g.affine_inverse() * p

func _brand_mitte() -> Vector3:
	if brand_knochen < 0:
		return s.global_position + Vector3.UP
	return sk.global_transform * sk.get_bone_global_pose(brand_knochen) * brand_lokal

# ---------------------------------------------------------------- Ablauf
## Zeiten, Schaden und Phasen im Physik-Takt (wie die Bewegung der Figur), die Bilder in _process
func _physics_process(delta: float) -> void:
	if phase == "":
		return
	if not s.lebt() or s.im_finisher:
		if phase == "eis":
			_splitter(s.global_position + Vector3.UP * 0.95)
			s._ton("eis_bersten", -2.0, 1.0, 0.05)
		zuruecksetzen()
		return
	zeit += delta
	match phase:
		"eis":
			if zeit >= EIS:
				_zerspringen()
		"brennt":
			feuer_zeit += delta
			# genau ein Schaden je volle Sekunde: 10 in 10 s (ein neuer Feuerpfeil faengt von vorn an)
			var soll := mini(int(floor(feuer_zeit + 0.0001)), int(FEUER))
			while feuer_schlaege < soll:
				feuer_schlaege += 1
				s._ton("feuer_knistern", -9.0, 1.0, 0.08) # je Sekunde ein Stueck Knistern (1,15 s, gehen ineinander ueber)
				if not ansehen:
					s.brand_schaden(FEUER_SCHADEN)
				if not s.lebt():
					return
			if zeit > BRENNEN * 0.4 and fluegel > 0.0:
				# Fluegel bzw. Umhang verbrennen in einer knappen Sekunde
				var vor := fluegel
				fluegel = maxf(0.0, fluegel - delta / 0.8)
				if fluegel <= 0.0:
					_fluegel_weg(false)
				elif int(vor * 8.0) != int(fluegel * 8.0):
					EFFEKTE.funken(s.get_parent(), s.global_position + Vector3.UP * 1.3 - s.modell.global_basis.z * 0.25, Vector3.UP, GLUT, 8, 2.5, 90.0)
				for u in umhang_netze:
					u.visible = fluegel > 0.4
			if feuer_zeit >= FEUER - 0.0001:
				_flammen(false)
				_nachwachsen()
		"nach":
			if zeit >= NACH:
				_kleidung_aus()
				phase = "fluegel"
				zeit = 0.0
				s._ton("q_ruestung", -12.0, 1.4, 0.05)
		"fluegel":
			fluegel = clampf(zeit / ZURUECK, 0.0, 1.0)
			for u in umhang_netze:
				u.visible = fluegel > 0.5
			if fluegel >= 1.0:
				phase = ""

## Kanten, Kristalle und Flammen in jedem Bild (zwischen zwei Physik-Takten weich weiter)
func _process(_delta: float) -> void:
	if phase == "":
		return
	var z := zeit + Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
	# Unsichtbar (Taste X der Daemonin): Eis und Flammen verschwinden mit
	var tarn: float = s.tarn * (1.0 if s.puppe or s.netz else 0.85)
	for e in schalen:
		e.transparency = tarn
	kristall_mi.transparency = tarn
	var boden: float = s.get_global_transform_interpolated().origin.y
	_setz("z_boden", boden)
	match phase:
		"eis":
			var k := clampf(z / WACHSEN, 0.0, 1.0)
			eis_kante = lerpf(-0.05, OBEN, 1.0 - pow(1.0 - k, 2.0))
			_kristalle_wachsen()
		"brennt":
			radius = lerpf(0.0, 2.3, smoothstep(0.0, 1.0, z / BRENNEN)) + 0.04
			_setz("z_mitte", _brand_mitte())
			_flammen_takt()
		"nach":
			nach_kante = lerpf(-0.05, OBEN, smoothstep(0.0, 1.0, clampf(z / NACH, 0.0, 1.0)))
	_setz("z_eis", eis_kante)
	_setz("z_nach", nach_kante)
	_setz("z_radius", radius)
	eis_mat.set_shader_parameter("hoehe", eis_kante if phase == "eis" else -AUS)
	eis_mat.set_shader_parameter("boden", boden)
func _nachwachsen() -> void:
	phase = "nach"
	zeit = 0.0
	nach_kante = -0.05 # ab hier fehlt alles darueber, Eis- und Brandkante sind ueberholt
	eis_kante = -AUS
	radius = -AUS
	_setz("z_glut_an", 0.0)
	_fluegel_weg(true)
	_setz("z_naht_an", 1.0)
	s._ton("q_ruestung", -9.0, 1.2, 0.05)

func _fluegel_weg(still: bool) -> void:
	if fluegel <= 0.0 and still:
		return
	fluegel = 0.0
	var mitte: Vector3 = s.global_position + Vector3.UP * 1.25
	for u in umhang_netze:
		u.visible = false
	if not still and (not umhang_netze.is_empty() or not fluegel_knochen.is_empty()):
		EFFEKTE.funken(s.get_parent(), mitte, Vector3.UP, GLUT, 26, 3.0, 120.0)

## Eis zerspringt: Splitter, Klang, Fluegel bzw. Umhang mit, dann waechst die Kleidung nach
func _zerspringen() -> void:
	halten = false
	posen.clear()
	s.baum.active = true
	_schalen_aus()
	var p: Vector3 = s.global_position + Vector3.UP * 0.95
	_splitter(p)
	EFFEKTE.stoss(s.get_parent(), p, EIS_FARBE, 40, 4.5, 0.04)
	s._ton("eis_bersten", -2.0, 1.0, 0.05)
	_fluegel_weg(true)
	_nachwachsen()

func _splitter(p: Vector3) -> void:
	var c := _splitter_teilchen()
	s.get_parent().add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)

## Eissplitter (einmal, alle zugleich), noch nicht gestartet
func _splitter_teilchen() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = 90
	c.lifetime = 1.3
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.22, 0.75, 0.18)
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = 1.5
	c.initial_velocity_max = 6.5
	c.gravity = Vector3(0, -9.0, 0)
	c.damping_min = 1.0
	c.damping_max = 3.0
	c.angular_velocity_min = -720.0
	c.angular_velocity_max = 720.0
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(0.7, 0.8)); ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.3
	var b := PrismMesh.new()
	b.size = Vector3(0.06, 0.11, 0.02)
	b.material = kristall_mm.mesh.surface_get_material(0)
	c.mesh = b
	return c

## Flammen an einem Knochen (wie die Flammen des Adlers: halb durchsichtig, nur so hell, dass nichts ueberstrahlt)
func _flamme_teilchen() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 9
	c.lifetime = 0.55
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.08
	c.direction = Vector3.UP
	c.spread = 25.0
	c.initial_velocity_min = 0.4
	c.initial_velocity_max = 1.2
	c.gravity = Vector3(0, 2.2, 0)
	c.damping_min = 0.5
	c.damping_max = 1.5
	var ku := Curve.new()
	ku.add_point(Vector2(0, 0.5)); ku.add_point(Vector2(0.25, 1.0)); ku.add_point(Vector2(1, 0.0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(1.3, 0.95, 0.4, 0.50))
	g.add_point(0.35, Color(1.2, 0.5, 0.08, 0.40))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.1, 0.0, 0.0))
	c.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	q.material = _flammen_material()
	c.mesh = q
	c.emitting = false
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

# ---------------------------------------------------------------- Eishuelle und Kristalle
## Sichtbar ist am Ende: zweiter Skin und Rest (ohne Kleidung), dazu Haende, Schild, Umhang
func _schalen_an() -> void:
	_schalen_aus()
	for x in sk.get_children():
		var m := x as MeshInstance3D
		if m == null or not (m.mesh is ArrayMesh):
			continue
		var dabei := m.visible
		if kleidung:
			if m.get_instance_id() in huelle_ids:
				dabei = false
			elif m == ult.koerper or m == ult.rest:
				dabei = true
		if not dabei:
			continue
		var e := MeshInstance3D.new()
		e.mesh = m.mesh
		e.skin = m.skin
		for i in m.mesh.get_surface_count():
			var a := m.get_active_material(i) as BaseMaterial3D
			var weg := a != null and a.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and a.albedo_color.a < 0.01
			e.set_surface_override_material(i, a if weg else eis_mat)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.add_child(e)
		e.skeleton = NodePath("..")
		schalen.append(e)
	sk.move_child(halter, -1)

func _schalen_aus() -> void:
	for e in schalen:
		if is_instance_valid(e):
			e.queue_free()
	schalen.clear()
	kristall_mi.visible = false

## Halter (letzter Modifier): Haltung beim Eis festhalten, Fluegel ausblenden
func halter_takt(skel: Skeleton3D) -> void:
	if halten:
		if posen.is_empty():
			posen.resize(skel.get_bone_count())
			for i in skel.get_bone_count():
				posen[i] = skel.get_bone_pose(i)
			_kristalle_setzen(skel)
		else:
			for i in mini(posen.size(), skel.get_bone_count()):
				skel.set_bone_pose(i, posen[i])
	if fluegel < 0.999:
		var f := maxf(smoothstep(0.0, 1.0, fluegel), 0.001)
		for k in fluegel_knochen:
			skel.set_bone_pose_scale(k, skel.get_bone_pose_scale(k) * f)

## Kristalle rund um die Koerperteile verteilen (in der fertigen Haltung, Welt)
func _kristalle_setzen(skel: Skeleton3D) -> void:
	kristalle.clear()
	var w := skel.global_transform
	var teile: Array = []
	var summe := 0.0
	for t in TEILE:
		var a := skel.find_bone(t[0])
		if a < 0:
			continue
		var pa := w * skel.get_bone_global_pose(a).origin
		var b := skel.find_bone(t[1]) if t[1] != "" else -1
		var pb := (w * skel.get_bone_global_pose(b).origin) if b >= 0 else (w * (skel.get_bone_global_pose(a) * Vector3(0, 0.22, 0)))
		var l := pa.distance_to(pb)
		teile.append([pa, pb, float(t[2]), l])
		summe += l * float(t[2])
	if teile.is_empty():
		return
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 7
	var boden: float = s.global_position.y
	for i in 70:
		var r := zufall.randf() * summe
		var t: Array = teile[0]
		for e in teile:
			r -= e[3] * e[2]
			if r <= 0.0:
				t = e
				break
		var pa: Vector3 = t[0]
		var pb: Vector3 = t[1]
		var achse := (pb - pa).normalized() if pa.distance_to(pb) > 0.01 else Vector3.UP
		var quer := achse.cross(Vector3.UP if absf(achse.y) < 0.9 else Vector3.RIGHT).normalized().rotated(achse, zufall.randf() * TAU)
		var p := pa.lerp(pb, zufall.randf()) + quer * float(t[2]) * 0.85
		var lang := zufall.randf_range(0.07, 0.19)
		var breit := lang * zufall.randf_range(0.35, 0.55)
		var y := (quer + achse * zufall.randf_range(-0.5, 0.5) + Vector3.UP * 0.25).normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		var z := x.cross(y).normalized()
		kristalle.append([Transform3D(Basis(x * breit, y * lang, z * breit), p), p.y - boden])
	kristall_mm.instance_count = kristalle.size()
	_kristalle_wachsen()
	kristall_mi.visible = true

func _kristalle_wachsen() -> void:
	if kristalle.is_empty() or kristall_mm.instance_count != kristalle.size():
		return
	for i in kristalle.size():
		var t: Transform3D = kristalle[i][0]
		var k := clampf((eis_kante - float(kristalle[i][1])) / 0.18, 0.0, 1.0)
		var f := maxf(smoothstep(0.0, 1.0, k), 0.001)
		kristall_mm.set_instance_transform(i, Transform3D(t.basis * f, t.origin))

# ---------------------------------------------------------------- Flammen
func _flammen(an: bool) -> void:
	if an and flammen.is_empty():
		for n: String in FLAMMEN_AN:
			var k := sk.find_bone(n)
			if k < 0:
				continue
			var h := BoneAttachment3D.new()
			sk.add_child(h)
			h.bone_idx = k
			var c := _flamme_teilchen()
			h.add_child(c)
			c.position = Vector3(0, 0.1, 0)
			flammen.append([c, k, h])
		var k_mitte := sk.find_bone("spine")
		if k_mitte >= 0:
			var h := BoneAttachment3D.new()
			sk.add_child(h)
			h.bone_idx = k_mitte
			asche = _asche_teilchen(false)
			glut = _asche_teilchen(true)
			h.add_child(asche)
			h.add_child(glut)
			flammen.append([asche, k_mitte, h])
	if not an:
		for f in flammen:
			if is_instance_valid(f[2]):
				f[2].queue_free()
		flammen.clear()
		asche = null
		glut = null
		licht.visible = false
		_setz("z_glut_an", 0.0)
		radius = -AUS if phase != "brennt" else radius

func _flammen_takt() -> void:
	if flammen.is_empty():
		_flammen(true)
	var mitte := _brand_mitte()
	var w := sk.global_transform
	var an := 0
	for f in flammen:
		var c: CPUParticles3D = f[0]
		var p := w * sk.get_bone_global_pose(f[1]).origin
		c.emitting = p.distance_to(mitte) < radius + 0.05 and feuer_zeit < FEUER - 0.3 and s.tarn < 0.5
		if c.emitting:
			an += 1
	if asche:
		# Asche und Glut fliegen vor allem, solange sich das Feuer ueber die Kleidung frisst
		asche.emitting = zeit < BRENNEN + 0.6 and s.tarn < 0.5
		glut.emitting = feuer_zeit < FEUER - 0.3 and s.tarn < 0.5
	licht.visible = an > 0
	if licht.visible:
		licht.global_position = s.global_position + Vector3.UP * 1.25 + s.modell.global_basis.z * 0.7
		licht.light_energy = (0.75 + 0.25 * sin(zeit * 23.0) * sin(zeit * 7.0)) * clampf(an / 4.0, 0.3, 1.0) * 0.9

## Asche (dunkle Flocken) bzw. Glut (kleine helle Funken) rund um den Oberkoerper
func _asche_teilchen(hell: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 26 if hell else 34
	c.lifetime = 1.1 if hell else 1.8
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.22, 0.55, 0.16)
	c.direction = Vector3.UP
	c.spread = 60.0
	c.initial_velocity_min = 0.2
	c.initial_velocity_max = 0.9 if hell else 0.6
	c.gravity = Vector3(0, 1.6 if hell else 0.5, 0)
	c.damping_min = 0.3
	c.damping_max = 1.0
	c.angular_velocity_min = -300.0
	c.angular_velocity_max = 300.0
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.2
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(0.7, 0.8)); ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	var g := Gradient.new()
	if hell:
		g.set_color(0, Color(1.6, 1.1, 0.5, 0.9))
		g.set_color(1, Color(0.9, 0.2, 0.02, 0.0))
	else:
		g.set_color(0, Color(0.10, 0.08, 0.07, 0.95))
		g.set_color(1, Color(0.30, 0.28, 0.27, 0.0))
	c.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035) if hell else Vector2(0.03, 0.022)
	q.material = _flammen_material() if hell else _asche_material()
	c.mesh = q
	c.emitting = false
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c

static var _asche_mat: StandardMaterial3D
static func _asche_material() -> StandardMaterial3D:
	if _asche_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_asche_mat = m
	return _asche_mat

static var _flamme_mat: StandardMaterial3D
static func _flammen_material() -> StandardMaterial3D:
	if _flamme_mat == null:
		var t := GradientTexture2D.new()
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		t.gradient = g
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = t
		m.disable_fog = true
		_flamme_mat = m
	return _flamme_mat

# ---------------------------------------------------------------- Zuruecksetzen
## Die Figur verlaesst die Szene (Menue, Figurwechsel): vorher alles zurueck, damit keine eigenen Materialien an
## Netzen haengen, die gleich mit freigegeben werden
func _exit_tree() -> void:
	zuruecksetzen()

## Sofort alles wie vorher (neue Runde, Tod, Finisher, Ult oder Power-up beginnt)
func zuruecksetzen() -> void:
	if phase == "" and not kleidung and fluegel >= 1.0 and not halten:
		return
	phase = ""
	zeit = 0.0
	halten = false
	posen.clear()
	if s.baum:
		s.baum.active = true
	_schalen_aus()
	_flammen(false)
	_kleidung_aus()
	_setz("z_an", 0.0)
	_setz("z_naht_an", 0.0)
	eis_kante = -AUS
	nach_kante = AUS
	radius = -AUS
	fluegel = 1.0
	for u in umhang_netze:
		u.visible = true

## Vorwaermen (vorwaermen.gd): Teilchen und Kristalle, wie sie im Kampf entstehen (das Lager zeigt Kopien davon)
func vorwaermen_teilchen() -> Array[GeometryInstance3D]:
	var l: Array[GeometryInstance3D] = [_flamme_teilchen(), _asche_teilchen(false), _asche_teilchen(true), _splitter_teilchen()]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kristall_mm.mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 0.1), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	l.append(mi)
	return l

## Vorwaermen (vorwaermen.gd): Netze mit allen Materialien, die hier vorkommen
func vorwaermen_liste() -> Array:
	var l := []
	for n in netze:
		l.append([(n[0] as MeshInstance3D).mesh, n[1]])
	var eis_netze: Array[Mesh] = []
	for x in sk.get_children():
		if x is MeshInstance3D and (x as MeshInstance3D).mesh is ArrayMesh:
			eis_netze.append((x as MeshInstance3D).mesh)
	for m: Mesh in eis_netze:
		var e := []
		e.resize(m.get_surface_count())
		e.fill(eis_mat)
		l.append([m, e])
	l.append([kristall_mm.mesh, [null]])
	var q := QuadMesh.new()
	q.material = _flammen_material()
	l.append([q, [null]])
	var q2 := QuadMesh.new()
	q2.material = _asche_material()
	l.append([q2, [null]])
	return l