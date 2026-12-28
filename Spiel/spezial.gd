extends Node3D
## Alle Leuchteffekte der besonderen Attacke: Spirale um die Klinge, Bannkreis,
## Lichtlanze und Spur beim Vorstoss, Flammenring bei der Drehung.

const FARBE := preload("res://farbe.gd")
const EFFEKTE := preload("res://effekte.gd")
const LADEN := 0.20
const STOSS := 0.72
const STOSS_ENDE := 1.06
const DREH := 1.17
const DREH_ENDE := 1.54
const AUS := 1.95
const RADIUS := 2.2 # Drehung nach dem Stoss (Duell: nur ganz nah)

const RAUSCH := """
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
	return mix(mix(h(i), h(i+vec2(1,0)), f.x), mix(h(i+vec2(0,1)), h(i+vec2(1,1)), f.x), f.y); }
"""
const KOPF := "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\n"

var spielerin: Node3D
var halter: BoneAttachment3D
var klinge: Node3D
var spirale: MeshInstance3D
var glut: Array = []
var lanze: MeshInstance3D
var funken: CPUParticles3D
var licht: OmniLight3D
var kreis: MeshInstance3D
var bahn: Node3D
var bahn_teile: Array = []
var ring: MeshInstance3D
var welle: MeshInstance3D
var bahn_start := Vector3.ZERO
var bahn_kraft := 0.0
var ring_kraft := 0.0
var ring_weg := 0.0
var welle_zeit := 9.0
var alt := 0.0
var staub: CPUParticles3D

func _mat(code: String, deckend := false) -> ShaderMaterial:
	var s := Shader.new()
	s.code = (KOPF.replace("blend_add", "blend_mix") if deckend else KOPF) + RAUSCH + FARBE.code(code)
	var m := ShaderMaterial.new()
	m.shader = s
	return m

func _netz(mesh: Mesh, m: Material, eltern: Node) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.extra_cull_margin = 4.0
	i.visible = false
	eltern.add_child(i)
	return i

## Baender, die sich um die Y-Achse (0..laenge) winden
static func wendel(baender: int, umdrehungen: float, laenge: float, r0: float, r1: float, breite: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := int(umdrehungen * 28)
	for b in baender:
		for i in N:
			var e: Array = []
			for q in [[i, 0.0], [i + 1, 0.0], [i + 1, 1.0], [i, 1.0]]:
				var t := float(q[0]) / N
				var a := TAU * (t * umdrehungen + float(b) / baender)
				var r := lerpf(r0, r1, t) * (0.35 + 0.65 * smoothstep(0.0, 0.12, t))
				var w := breite * sin(PI * clampf(t * 0.96 + 0.03, 0.0, 1.0))
				e.append([Vector3(cos(a) * r, t * laenge + (float(q[1]) - 0.5) * w, sin(a) * r), Vector2(t, q[1])])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(float(b) / maxf(1.0, baender - 1), 0, 0))
				st.set_uv(e[k][1])
				st.add_vertex(e[k][0])
	return st.commit()

static func flaeche(r_innen: float, r_aussen: float) -> ArrayMesh:
	# Leicht gewoelbter Ring plus aufrechtes Band, damit er auch von der Seite wirkt
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 96
	var R := 8
	for i in N:
		for r in R + 1:
			var e: Array = []
			for q in [[i, r], [i + 1, r], [i + 1, r + 1], [i, r + 1]]:
				var a := TAU * float(q[0]) / N
				var t := minf(float(q[1]) / R, 1.0)
				var rr := lerpf(r_innen, r_aussen, t)
				var y := 0.20 * t * t
				if r == R:
					rr = r_aussen
					y = 0.20 + (0.42 if q[1] == R + 1 else -0.25)
					t = 0.98 if q[1] == R + 1 else 0.62
				e.append([Vector3(sin(a) * rr, y, cos(a) * rr), Vector2(float(q[0]) / N, t)])
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_uv(e[k][1])
				st.add_vertex(e[k][0])
	return st.commit()

func einrichten(s: Node3D, basis_klinge: Vector3, spitze: Vector3) -> void:
	spielerin = s
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	halter = BoneAttachment3D.new()
	s.skelett.add_child(halter)
	halter.bone_name = "handR"
	klinge = Node3D.new()
	halter.add_child(klinge)
	var y := (spitze - basis_klinge).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	klinge.transform = Transform3D(Basis(x, y, x.cross(y)), basis_klinge)

	var sm := _mat("""uniform float wachs = 0.0; uniform float kraft = 1.0;
void fragment() {
	float quer = clamp(1.0 - abs(UV.y - 0.5) * 2.0, 0.001, 1.0);
	float fluss = 0.45 + 1.4 * pow(fract(UV.x * 2.5 - TIME * 2.6 + COLOR.r * 0.5), 3.0);
	float da = smoothstep(wachs, wachs - 0.12, UV.x);
	vec3 gold = vec3(1.0, 0.40, 0.03), blau = vec3(0.08, 0.36, 1.0);
	ALBEDO = (mix(gold, blau, step(0.4, COLOR.r) * step(COLOR.r, 0.6)) * 1.9 + vec3(0.9, 0.75, 0.5) * pow(quer, 6.0)) * (0.7 + 0.5 * fluss) * kraft;
	ALPHA = smoothstep(0.0, 0.7, quer) * da * clamp(kraft, 0.0, 1.0);
}""", true)
	spirale = _netz(wendel(3, 3.6, 1.12, 0.17, 0.045, 0.085), sm, klinge)
	spirale.position.y = -0.02
	var gm := _mat("""uniform float kraft = 1.0; uniform float wachs = 0.0;
void fragment() {
	float x = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0); float y = 1.0 - UV.y;
	float form = exp(-x * x * 14.0) * smoothstep(0.0, 0.08, y) * smoothstep(1.0, 0.80, y) * smoothstep(wachs, wachs - 0.15, y);
	float fl = 0.75 + 0.5 * n(vec2(x * 3.0, y * 9.0 - TIME * 7.0));
	ALBEDO = mix(vec3(1.0, 0.42, 0.06), vec3(1.0, 0.85, 0.6), exp(-x * x * 60.0)) * fl * 1.5 * kraft;
	ALPHA = form * clamp(kraft, 0.0, 1.0) * 0.85;
}""")
	for k in 3:
		var q := QuadMesh.new()
		q.size = Vector2(0.42, 1.25)
		var g := _netz(q, gm, klinge)
		g.position.y = 0.52
		g.rotation.y = PI * k / 3.0
		glut.append(g)
	# Lichtlanze: Kegel, der von der Spitze nach hinten aufgeht
	var kegel := CylinderMesh.new()
	kegel.top_radius = 0.0
	kegel.bottom_radius = 0.62
	kegel.height = 2.3
	kegel.radial_segments = 40
	kegel.rings = 6
	kegel.cap_bottom = false
	lanze = _netz(kegel, _mat("""uniform float kraft = 0.0;
void fragment() {
	float y = 1.0 - UV.y * 2.0; y = clamp(UV.y * 2.0, 0.0, 1.0);
	float st = pow(n(vec2(UV.x * 34.0, y * 3.0 - TIME * 16.0)), 2.2);
	float rand = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.001, 1.0), 1.5);
	float a = (st * 1.1 + rand * 0.55) * (1.0 - y) * smoothstep(0.0, 0.06, y + 0.02);
	ALBEDO = mix(vec3(1.0, 0.85, 0.5), vec3(1.0, 0.38, 0.04), y) * 1.7;
	ALPHA = clamp(a * kraft, 0.0, 1.0);
}"""), klinge)
	lanze.position.y = 0.96 + 0.25 - 1.15
	funken = CPUParticles3D.new()
	funken.emitting = false
	funken.amount = 90
	funken.lifetime = 0.55
	funken.local_coords = false
	funken.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	funken.emission_box_extents = Vector3(0.09, 0.5, 0.09)
	funken.position.y = 0.5
	funken.direction = Vector3.UP
	funken.spread = 180.0
	funken.initial_velocity_min = 0.3
	funken.initial_velocity_max = 1.6
	funken.gravity = Vector3(0, 1.4, 0)
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(1, 0))
	funken.scale_amount_curve = ku
	funken.scale_amount_min = 0.4
	var km := SphereMesh.new()
	km.radius = 0.016; km.height = 0.032; km.radial_segments = 6; km.rings = 3
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = FARBE.c(Color(2.4, 1.5, 0.5))
	km.material = fm
	funken.mesh = km
	klinge.add_child(funken)
	licht = OmniLight3D.new()
	licht.light_color = FARBE.c(Color(1.0, 0.74, 0.38))
	licht.light_energy = 0.0
	licht.omni_range = 7.0
	licht.position.y = 0.5
	klinge.add_child(licht)

	# Bannkreis unter den Fuessen
	var pq := QuadMesh.new()
	pq.size = Vector2(3.6, 3.6)
	pq.orientation = PlaneMesh.FACE_Y
	kreis = _netz(pq, _mat("""uniform float auf = 0.0; uniform float kraft = 0.0;
float linie(float d, float b) { return smoothstep(b, 0.0, abs(d)); }
float stern(vec2 p, float n_, float r, float dreh) {
	float a = atan(p.y, p.x) + dreh; float s = TAU / n_; a = mod(a + s * 0.5, s) - s * 0.5;
	return length(p) * cos(a) - r;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 / max(auf, 0.01);
	float r = length(p); float a = atan(p.y, p.x);
	float f = linie(r - 0.92, 0.025) + linie(r - 0.80, 0.014) + linie(r - 0.40, 0.014);
	f += linie(stern(p, 3.0, 0.40, TIME * 1.6), 0.016) * step(r, 0.81);
	f += linie(stern(p, 3.0, 0.40, TIME * 1.6 + PI), 0.016) * step(r, 0.81);
	float z = floor((a + TIME * 0.9) / TAU * 28.0);
	f += step(0.825, r) * step(r, 0.895) * step(0.45, h(vec2(z, floor(r * 60.0)))) * 0.9;
	float schein = exp(-pow((r - 0.86) * 5.0, 2.0)) * 0.35 + exp(-r * r * 5.0) * 0.25;
	ALBEDO = mix(vec3(1.0, 0.42, 0.04), vec3(0.1, 0.4, 1.0), smoothstep(0.62, 0.45, r)) * (1.1 + f * 1.2);
	ALPHA = clamp((f + schein) * kraft, 0.0, 1.0) * step(r, 1.0);
}""", true), self)

	# Spur des Vorstosses: grosse Lichtspirale und Streifen entlang des Weges
	bahn = Node3D.new()
	add_child(bahn)
	var bm := _mat("""uniform float kraft = 0.0;
void fragment() {
	float quer = clamp(1.0 - abs(UV.y - 0.5) * 2.0, 0.001, 1.0);
	float vorn = smoothstep(0.0, 0.5, UV.x + kraft * 0.5);
	float r = n(vec2(UV.x * 30.0 - TIME * 6.0, UV.y * 3.0));
	vec3 gold = vec3(1.0, 0.40, 0.03), blau = vec3(0.08, 0.36, 1.0);
	ALBEDO = (mix(gold, blau, step(0.5, COLOR.r)) * 1.8 + vec3(0.8, 0.7, 0.5) * pow(quer, 6.0)) * (0.7 + r);
	ALPHA = pow(quer, 1.5) * vorn * clamp(kraft, 0.0, 1.0) * smoothstep(1.0 - kraft, 1.35 - kraft, r + 0.35);
}""", true)
	bahn_teile.append(_netz(wendel(2, 5.0, 1.0, 0.30, 0.20, 0.03), bm, bahn))
	var strm := _mat("""uniform float kraft = 0.0;
void fragment() {
	float x = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0); float y = 1.0 - UV.y;
	float s = pow(n(vec2(UV.x * 26.0, y * 2.0 - TIME * 5.0)), 2.6) * 1.6;
	float kern = exp(-x * x * 40.0) * 0.8;
	ALBEDO = mix(vec3(1.0, 0.40, 0.05), vec3(1.0, 0.80, 0.45), kern) * 1.3;
	ALPHA = clamp((s * exp(-x * x * 3.0) * (1.0 - x) + kern) * kraft * kraft * smoothstep(0.0, 0.35, y) * smoothstep(1.0, 0.96, y), 0.0, 1.0);
}""")
	for k in 3:
		var q := QuadMesh.new()
		q.size = Vector2(0.7, 1.0)
		var b := _netz(q, strm, bahn)
		b.position.y = 0.5
		b.rotation.y = PI * k / 3.0
		bahn_teile.append(b)

	# Ring der Drehung: hell an der Klinge, dahinter ausfransend wie Flammen
	ring = _netz(flaeche(0.75, RADIUS), _mat("""uniform float winkel = 0.0; uniform float weg = 0.0; uniform float kraft = 0.0;
void fragment() {
	float d = mod(winkel - UV.x * TAU, TAU);      // wie weit hinter der Klinge
	float da = step(d, weg);
	float k = d / max(weg, 0.01);
	float fl = n(vec2(UV.x * 26.0 + UV.y * 3.0, UV.y * 5.0 - TIME * 3.0)) * 0.6 + n(vec2(UV.x * 70.0, UV.y * 14.0)) * 0.4;
	float kante = exp(-d * d * 26.0);
	float bogen = smoothstep(0.10, 0.80, UV.y) * smoothstep(1.0, 0.93, UV.y);
	float linie = exp(-pow((UV.y - 0.90) * 22.0, 2.0)) + 0.5 * exp(-pow((UV.y - 0.62) * 26.0, 2.0));
	float a = bogen * (0.25 + fl) * (1.0 - 0.65 * k) * smoothstep(0.0, 0.35, fl + kraft - 0.55) + linie * (1.0 - 0.5 * k) + kante * bogen * 1.6;
	ALBEDO = mix(mix(vec3(1.0, 0.24, 0.01), vec3(1.0, 0.52, 0.07), fl), vec3(1.0, 0.85, 0.55), clamp(kante + linie * 0.45, 0.0, 1.0)) * (1.6 + kante * 1.6);
	ALPHA = clamp(a * da * kraft, 0.0, 0.92);
}""", true), self)
	var wq := QuadMesh.new()
	wq.size = Vector2(12, 12)
	wq.orientation = PlaneMesh.FACE_Y
	welle = _netz(wq, _mat("""uniform float t = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 12.0; float a = atan(UV.y - 0.5, UV.x - 0.5);
	float R = 5.6 * (1.0 - pow(1.0 - t, 2.5));
	float f = exp(-pow((r - R) * (3.0 - t), 2.0)) + 0.35 * smoothstep(R - 2.2, R, r) * step(r, R) * n(vec2(a * 9.0, r * 2.0));
	ALBEDO = vec3(1.0, 0.45, 0.08) * 1.2;
	ALPHA = clamp(f * pow(1.0 - t, 1.4) * smoothstep(0.4, 1.2, r), 0.0, 1.0);
}"""), self)
	staub = CPUParticles3D.new()
	staub.emitting = false
	staub.one_shot = true
	staub.explosiveness = 0.9
	staub.amount = 70
	staub.lifetime = 0.8
	staub.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	staub.emission_ring_axis = Vector3.UP
	staub.emission_ring_radius = 3.0
	staub.emission_ring_inner_radius = 1.6
	staub.emission_ring_height = 0.1
	staub.direction = Vector3.UP
	staub.spread = 50.0
	staub.initial_velocity_min = 1.0
	staub.initial_velocity_max = 4.2
	staub.gravity = Vector3(0, -3.0, 0)
	staub.scale_amount_curve = ku
	staub.scale_amount_min = 0.5
	staub.scale_amount_max = 1.4
	staub.mesh = km
	add_child(staub)

## Einschlag nach dem Sturz aus der Luft
func aufprall(p: Vector3) -> void:
	var w := spielerin.get_parent()
	EFFEKTE.ring(w, p + Vector3.UP * 0.08, 6.0, FARBE.c(Color(1.0, 0.55, 0.16)), 0.55)
	EFFEKTE.ring(w, p + Vector3.UP * 0.10, 3.2, FARBE.c(Color(0.45, 0.68, 1.0)), 0.38)
	EFFEKTE.risse(w, p + Vector3.UP * 0.05, 3.4)
	EFFEKTE.funken(w, p + Vector3.UP * 0.2, Vector3.UP, FARBE.c(Color(1.0, 0.65, 0.22)), 60, 13.0, 75.0)
	EFFEKTE.stoss(w, p + Vector3.UP * 0.2, Color(0.40, 0.38, 0.34), 50, 7.0, 0.13, false)
func _process(delta: float) -> void:
	if spielerin == null:
		return
	FARBE.violett = spielerin.violett
	var t: float = spielerin.spezial_zeit
	var p: Vector3 = spielerin.get_global_transform_interpolated().origin
	# --- Klinge
	var an := t > LADEN and t < AUS + 0.2
	var kraft := 0.0
	if an:
		kraft = smoothstep(LADEN, LADEN + 0.2, t) * (1.0 - smoothstep(AUS - 0.35, AUS, t))
		kraft *= 1.0 + 0.7 * smoothstep(STOSS - 0.08, STOSS, t) * (1.0 - smoothstep(DREH_ENDE, DREH_ENDE + 0.2, t))
	spirale.visible = an
	for g in glut:
		g.visible = an
	if an:
		var w := smoothstep(LADEN, LADEN + 0.34, t) * 1.2
		spirale.rotation.y += delta * (9.0 + 14.0 * smoothstep(0.3, STOSS, t))
		var weit := 1.0 + 0.9 * smoothstep(0.45, 0.68, t) - 0.5 * smoothstep(STOSS, STOSS + 0.1, t) + 0.5 * smoothstep(DREH - 0.05, DREH + 0.1, t)
		spirale.scale = Vector3(weit, 1.0 + 0.12 * (weit - 1.0), weit)
		for m in [spirale.material_override, glut[0].material_override]:
			m.set_shader_parameter("wachs", w)
			m.set_shader_parameter("kraft", kraft)
	funken.emitting = an and t < DREH_ENDE + 0.1
	licht.light_energy = 2.6 * kraft + randf() * 0.4 * kraft
	# --- Bannkreis beim Aufladen
	var kk := smoothstep(0.12, 0.34, t) * (1.0 - smoothstep(STOSS, STOSS + 0.3, t)) if t > 0.0 else 0.0
	kreis.visible = kk > 0.01
	if kreis.visible:
		if t < STOSS:
			kreis.global_position = Vector3(p.x, p.y + 0.04, p.z)
		kreis.material_override.set_shader_parameter("auf", 0.35 + 0.65 * smoothstep(0.12, 0.42, t))
		kreis.material_override.set_shader_parameter("kraft", kk)
	# --- Vorstoss
	if alt < STOSS and t >= STOSS:
		bahn_start = p
		bahn_kraft = 1.0
		EFFEKTE.stoss(spielerin.get_parent(), p + Vector3.UP * 0.3, FARBE.c(Color(1.0, 0.75, 0.35)), 34, 6.0, 0.05)
	var im_stoss := t >= STOSS and t < STOSS_ENDE + 0.05
	lanze.visible = im_stoss
	if im_stoss:
		lanze.material_override.set_shader_parameter("kraft", smoothstep(STOSS, STOSS + 0.05, t) * (1.0 - smoothstep(STOSS_ENDE - 0.04, STOSS_ENDE + 0.05, t)) * 1.5)
		var d := p - bahn_start
		if d.length() > 0.1:
			var yy := d.normalized()
			var xx := yy.cross(Vector3.UP if absf(yy.y) < 0.9 else Vector3.FORWARD).normalized()
			bahn.global_transform = Transform3D(Basis(xx, yy * (d.length() + 0.8), xx.cross(yy)), bahn_start + Vector3.UP * 1.08)
	elif bahn_kraft > 0.0:
		bahn_kraft = maxf(0.0, bahn_kraft - delta * 2.6)
	for b in bahn_teile:
		b.visible = bahn_kraft > 0.0 and t != 0.0 and bahn.global_position != Vector3.ZERO or bahn_kraft > 0.0
		b.material_override.set_shader_parameter("kraft", bahn_kraft)
	bahn_teile[0].rotation.y += delta * 5.0
	# --- Drehung
	if alt < DREH and t >= DREH:
		ring_kraft = 1.0
		ring.scale = Vector3.ONE
		welle_zeit = 0.0
		welle.global_position = p + Vector3.UP * 0.06
		staub.global_position = p + Vector3.UP * 0.1
		staub.restart()
		staub.emitting = true
	if t >= DREH and t < DREH_ENDE:
		ring.global_position = p + Vector3.UP * 1.02
		var r := klinge.global_basis.y
		ring.material_override.set_shader_parameter("winkel", atan2(r.x, r.z))
		ring_weg = TAU * spielerin.dreh_fortschritt(t)
		ring.material_override.set_shader_parameter("weg", minf(ring_weg + 0.25, TAU - 0.01))
	elif ring_kraft > 0.0:
		ring_kraft = maxf(0.0, ring_kraft - delta * 2.4)
		ring.scale += Vector3(0.6, 0.0, 0.6) * delta
	ring.visible = ring_kraft > 0.0
	ring.material_override.set_shader_parameter("kraft", ring_kraft)
	welle_zeit += delta / 0.55
	welle.visible = welle_zeit < 1.0
	welle.material_override.set_shader_parameter("t", clampf(welle_zeit, 0.0, 1.0))
	alt = t
