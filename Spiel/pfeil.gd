extends Node3D
## Pfeil der Bogenschuetzinnen (bogen.gd, PLAN_BOGEN.md 4.1): fliegt mit leichter Schwerkraft, trifft die Karte,
## Gegner (Kopf zaehlt mehr) und Orbs der eigenen Farbe (sammelt sie ein) und bleibt stecken.
## Nur der "echte" Pfeil auf der Seite der Schuetzin macht Schaden. Online fliegt beim Gegner eine Kopie zum Ansehen.

const EFFEKTE := preload("res://effekte.gd")
const TON := preload("res://ton.gd")
const LAENGE := 0.78
const SCHWERE := 2.6 # m/s² (viel weniger als die echte Schwerkraft: der Bogen faellt erst auf grosse Entfernung ab)
const WEITE := 95.0 # danach verschwindet er
const STECKEN := 8.0 # so lange steckt er in Wand und Boden
const STECKEN_AN := 3.0 # so lange steckt er in einer Getroffenen
const KOPF_RADIUS := 0.13
const KNOCHEN := ["head", "neck", "chest", "spine", "hips", "upperarmL", "upperarmR", "forearmL", "forearmR", "thighL", "thighR", "shinL", "shinR"]
const MAX_STECKEN := 40
const FARBEN := {"": Color(0.95, 0.93, 0.88), "eis": Color(0.45, 0.85, 1.0), "feuer": Color(1.0, 0.42, 0.10), "gold": Color(1.0, 0.78, 0.30)}

static var _netze := {}
static var _streif_shader: Shader
static var _aura_shader: Shader
static var steckende: Array = []

var schuetzin: Node3D
var v := Vector3.ZERO
var art := "" # "" normaler Pfeil, "eis", "feuer", "gold"
var schaden := 10
var kopf_schaden := 25
var echt := true
var weg := 0.0
var steckt := 0.0
var ziel: Node3D = null # Goldpfeil (Q): verfolgt diese Gegnerin, solange sie frei zu sehen ist
var lenkung := 0.0 # rad/s, wie stark er zum Ziel lenkt
var koerper: MeshInstance3D
var streif: MeshInstance3D
var streif_mat: ShaderMaterial
var licht: OmniLight3D
var getroffen_cb: Callable # bogen.gd: Trefferzeichen und X-Ladung
var einschlag_cb: Callable # Goldpfeil (bogen_ult.gd): grosser Einschlag (Punkt, Normale, in einer Kaempferin?)
var aura_mat: ShaderMaterial # Goldpfeil: Leuchten um den Pfeil
var glitzer: CPUParticles3D # Goldpfeil: goldene Funken entlang der Bahn
var _vorbei := false # Zischen beim Vorbeifliegen schon gespielt
var _durch: Array = [] # geschuetzte Kaempferinnen (Startschutz, Dash): durch sie fliegt er hindurch
var _durch_rids: Array[RID] = []
var orbs: Node = null
var adler: Node = null # adler.gd: ein echter Pfeil holt einen angreifenden Adler herunter

## Pfeil-Netz je Figur (Schaft, Spitze, Federn), mit der Spitze im Ursprung, Schaft entlang +Z
static func netz(schaft: Color, federn: Color, glut := 0.0, glut_farbe := Color.WHITE) -> Mesh:
	var key := "%s_%s_%.2f_%s" % [schaft.to_html(), federn.to_html(), glut, glut_farbe.to_html()]
	if _netze.has(key):
		return _netze[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seiten := 6
	# Schaft
	for i in seiten:
		var w0 := TAU * i / seiten
		var w1 := TAU * (i + 1) / seiten
		var a := Vector3(cos(w0), sin(w0), 0.0) * 0.0042
		var b := Vector3(cos(w1), sin(w1), 0.0) * 0.0042
		for q in [[a, 0.045], [b, 0.045], [b, LAENGE], [a, 0.045], [b, LAENGE], [a, LAENGE]]:
			var p: Vector3 = q[0]
			st.set_color(schaft)
			st.set_normal(Vector3(p.x, p.y, 0.0).normalized())
			st.add_vertex(Vector3(p.x, p.y, q[1]))
	# Spitze (Kegel)
	var spitze := schaft.darkened(0.25).lerp(Color(0.75, 0.75, 0.78), 0.6)
	for i in seiten:
		var w0 := TAU * i / seiten
		var w1 := TAU * (i + 1) / seiten
		var a := Vector3(cos(w0) * 0.011, sin(w0) * 0.011, 0.055)
		var b := Vector3(cos(w1) * 0.011, sin(w1) * 0.011, 0.055)
		for p: Vector3 in [Vector3.ZERO, b, a]:
			st.set_color(spitze)
			st.set_normal((Vector3(p.x, p.y, 0.0) + Vector3(0, 0, -0.2)).normalized())
			st.add_vertex(p)
		for p: Vector3 in [a, b, Vector3(0, 0, 0.055)]:
			st.set_color(spitze)
			st.set_normal(Vector3.BACK)
			st.add_vertex(p)
	# Drei Federn
	for i in 3:
		var w := TAU * i / 3.0
		var r := Vector3(cos(w), sin(w), 0.0)
		var e := [Vector3.ZERO + r * 0.004 + Vector3(0, 0, LAENGE - 0.15), r * 0.026 + Vector3(0, 0, LAENGE - 0.07), r * 0.024 + Vector3(0, 0, LAENGE - 0.01), r * 0.004 + Vector3(0, 0, LAENGE - 0.01)]
		var n := Vector3(-sin(w), cos(w), 0.0)
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_color(federn)
			st.set_normal(n)
			st.add_vertex(e[idx])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glut > 0.0:
		m.emission_enabled = true
		m.emission = glut_farbe
		m.emission_energy_multiplier = glut
	st.set_material(m)
	var mesh := st.commit()
	_netze[key] = mesh
	return mesh

## Leuchtstreifen hinter dem Pfeil: immer quer zur Kamera, entlang der Flugbahn
static func streif_shader() -> Shader:
	if _streif_shader == null:
		_streif_shader = Shader.new()
		_streif_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float laenge = 1.0;
uniform float breite = 0.02;
uniform float staerke = 1.0;
void vertex() {
	vec3 kopf = MODEL_MATRIX[3].xyz;
	vec3 achse = normalize(MODEL_MATRIX[2].xyz);
	vec3 zur_kamera = normalize(CAMERA_POSITION_WORLD - kopf);
	vec3 quer = normalize(cross(achse, zur_kamera));
	VERTEX = kopf + achse * (UV.y * laenge) + quer * (UV.x - 0.5) * 2.0 * breite * (1.0 - UV.y * 0.7);
}
void fragment() {
	float quer = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = farbe.rgb * 1.8;
	ALPHA = clamp(pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.7, quer) * staerke, 0.0, 1.0);
}"""
	return _streif_shader

## Leuchten (Goldpfeil): immer zur Kamera, Groesse aus dem Massstab des Knotens, Kern hell, langsam drehende Strahlen
static func aura_shader() -> Shader:
	if _aura_shader == null:
		_aura_shader = Shader.new()
		_aura_shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 farbe : source_color = vec4(1.0, 0.78, 0.30, 1.0);
uniform float staerke = 1.0;
uniform float strahlen = 1.0;
void vertex() {
	float g = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * g, INV_VIEW_MATRIX[1] * g, INV_VIEW_MATRIX[2] * g, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q); float a = atan(q.y, q.x);
	float st = pow(0.5 + 0.5 * sin(a * 6.0 + TIME * 1.7), 10.0) + 0.7 * pow(0.5 + 0.5 * sin(a * 9.0 - TIME * 2.6 + 1.3), 14.0);
	float kern = exp(-r * r * 30.0);
	float f = kern * 1.6 + exp(-r * r * 6.0) * 0.55 + exp(-r * 2.6) * 0.25 + st * strahlen * exp(-r * 2.2) * 0.45;
	ALBEDO = mix(farbe.rgb * 1.8, vec3(1.0, 0.96, 0.86) * 2.4, clamp(kern, 0.0, 1.0));
	ALPHA = clamp(f * staerke, 0.0, 1.0) * smoothstep(1.0, 0.7, r);
}"""
	return _aura_shader

func starten(s: Node3D, p: Vector3, geschw: Vector3, a: String, sk: int, kk: int, ist_echt: bool, mesh: Mesh) -> void:
	schuetzin = s
	art = a
	v = geschw
	schaden = sk
	kopf_schaden = kk
	echt = ist_echt
	if echt and is_instance_valid(s) and s.get_parent():
		adler = s.get_parent().get_node_or_null("Adler")
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	koerper = MeshInstance3D.new()
	koerper.mesh = mesh
	koerper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(koerper)
	streif = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	streif.mesh = q
	streif.extra_cull_margin = 6.0
	streif.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streif_mat = ShaderMaterial.new()
	streif_mat.shader = streif_shader()
	var f: Color = FARBEN.get(art, FARBEN[""])
	streif_mat.set_shader_parameter("farbe", f if art != "" else Color(0.75, 0.80, 0.95))
	streif_mat.set_shader_parameter("breite", (0.07 if art == "gold" else 0.035) if art != "" else 0.012)
	streif_mat.set_shader_parameter("staerke", 1.0 if art != "" else 0.45)
	streif.material_override = streif_mat
	add_child(streif)
	if art != "":
		licht = OmniLight3D.new()
		licht.light_color = f
		licht.light_energy = 1.6 if art != "gold" else 3.0
		licht.omni_range = 3.5 if art != "gold" else 6.0
		licht.shadow_enabled = false
		add_child(licht)
	if art == "gold":
		_gold_bauen()
	global_position = p
	_ausrichten()

## Goldpfeil: Leuchten um die vordere Haelfte und goldene Funken, die hinter ihm zurueckbleiben
func _gold_bauen() -> void:
	var au := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	au.mesh = q
	aura_mat = ShaderMaterial.new()
	aura_mat.shader = aura_shader()
	aura_mat.set_shader_parameter("staerke", 1.0)
	au.material_override = aura_mat
	au.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	au.extra_cull_margin = 1.0
	au.scale = Vector3.ONE * 0.6
	au.position = Vector3(0, 0, LAENGE * 0.3)
	add_child(au)
	glitzer = CPUParticles3D.new()
	glitzer.local_coords = false
	glitzer.amount = 48
	glitzer.lifetime = 0.5
	glitzer.direction = Vector3.UP
	glitzer.spread = 180.0
	glitzer.initial_velocity_min = 0.2
	glitzer.initial_velocity_max = 1.2
	glitzer.gravity = Vector3(0, -0.6, 0)
	glitzer.damping_min = 1.0
	glitzer.damping_max = 2.0
	glitzer.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	glitzer.emission_sphere_radius = 0.04
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(1, 0))
	glitzer.scale_amount_curve = ku
	var fa := Gradient.new()
	fa.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	fa.set_color(1, Color(1.0, 0.62, 0.15, 0.0))
	glitzer.color_ramp = fa
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	var k := SphereMesh.new()
	k.radius = 0.01
	k.height = 0.02
	k.radial_segments = 6
	k.rings = 3
	k.material = m
	glitzer.mesh = k
	glitzer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glitzer.position = Vector3(0, 0, LAENGE * 0.5)
	add_child(glitzer)
	glitzer.emitting = true

func _ausrichten() -> void:
	if v.length() < 0.01:
		return
	var d := v.normalized()
	global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.FORWARD)

## Pfeil der Gegnerin fliegt dicht an der Kamera (den Ohren) vorbei: kurzes Zischen
func _vorbei_pruefen(a: Vector3, b: Vector3) -> void:
	if not is_instance_valid(schuetzin) or not (schuetzin.get("puppe") or schuetzin.get("netz")):
		return
	var k := get_viewport().get_camera_3d()
	if k == null:
		return
	var c := k.global_position
	var ab := b - a
	var t := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	var p := a + ab * t
	if t < 1.0 and p.distance_to(c) < 2.4:
		_vorbei = true
		TON.ort("pfeil_vorbei", p, -4.0, 1.0, 0.08)

func _physics_process(delta: float) -> void:
	if steckt > 0.0:
		steckt -= delta
		if steckt < 0.6 and koerper:
			koerper.transparency = 1.0 - steckt / 0.6
		if steckt <= 0.0:
			steckende.erase(self)
			queue_free()
		return
	var a := global_position
	if art == "gold":
		# Goldpfeil: keine Schwerkraft, lenkt zur eingerasteten Gegnerin (ohne Ziel fliegt er geradeaus)
		if is_instance_valid(ziel):
			_lenken(delta)
	else:
		v.y -= SCHWERE * delta
	var b := a + v * delta
	if not _vorbei:
		_vorbei_pruefen(a, b)
	# Orbs sammeln nur die normalen Pfeile (der Goldpfeil soll nicht an einem Orb verpuffen)
	if echt and art != "gold" and orbs and is_instance_valid(orbs) and orbs.has_method("pfeil") and orbs.pfeil(a, b, schuetzin):
		_verpuffen(b)
		return
	# Angreifender Adler: ein Treffer holt ihn herunter. Der Pfeil bleibt in ihm, der Goldpfeil fliegt weiter.
	if echt and adler and is_instance_valid(adler) and adler.pfeil(a, b, schuetzin) and art != "gold":
		_verpuffen(b)
		return
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 2)
	var aus_liste: Array[RID] = _durch_rids.duplicate()
	if is_instance_valid(schuetzin):
		aus_liste.append(schuetzin.get_rid())
	q.exclude = aus_liste
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var laenge := (b - a).length()
	var dir := (b - a) / maxf(laenge, 0.0001)
	var weg_h: float = (h.position - a).length() if h else INF
	# Kopf: eigene Kugel um den Schaedel. Die Koerperkapsel ist breiter als der Kopf: trifft der Pfeil sie, zaehlt
	# trotzdem der Kopf, wenn er auf dem weiteren Weg durch den Koerper (bis 0,6 m) den Schaedel traefe.
	var koerper_g: Object = h.collider if h and h.collider is CharacterBody3D and h.collider.has_method("kopf_mitte") else null
	var bis := (weg_h + 0.6) if koerper_g else laenge
	var kopf_g: Node3D = null
	var t_kopf := INF # Weg (m) bis zur Kopfkugel
	if is_instance_valid(schuetzin):
		for g in schuetzin.gegner_liste():
			if not is_instance_valid(g) or g == schuetzin or not g.lebt() or g.get("im_finisher") or g in _durch:
				continue
			var c: Vector3 = g.kopf_mitte()
			var t := _kugel(a, a + dir * bis, c, KOPF_RADIUS)
			if t >= 0.0 and t * bis < t_kopf:
				t_kopf = t * bis
				kopf_g = g
	if kopf_g and (t_kopf <= weg_h + 0.05 or koerper_g == kopf_g):
		if not _treffen(kopf_g, a + dir * t_kopf, true):
			_durchlassen(kopf_g) # geschuetzt: im naechsten Takt geht es weiter
		return
	if h:
		var c: Object = h.collider
		if c is CharacterBody3D and c.has_method("treffer"):
			# Kaempferin: treffen. Geschuetzt, tot, im Finisher oder keine Gegnerin: der Pfeil fliegt durch
			var gegnerin: bool = is_instance_valid(schuetzin) and c in schuetzin.gegner_liste()
			if not (gegnerin and c.lebt() and not c.get("im_finisher") and _treffen(c, h.position, false)):
				_durchlassen(c)
			return
		_stecken(h.position, h.normal)
		return
	global_position = b
	_ausrichten()
	weg += laenge
	var tempo := v.length()
	streif_mat.set_shader_parameter("laenge", clampf(weg, 0.0, 1.0) * clampf(tempo * 0.035, 0.3, 2.4))
	if weg > WEITE:
		queue_free()

## Strecke a-b gegen Kugel: Anteil 0..1 des ersten Schnittpunkts, sonst -1
static func _kugel(a: Vector3, b: Vector3, c: Vector3, r: float) -> float:
	var d := b - a
	var f := a - c
	var aa := d.dot(d)
	if aa < 1e-8:
		return -1.0
	var bb := 2.0 * f.dot(d)
	var cc := f.dot(f) - r * r
	var disk := bb * bb - 4.0 * aa * cc
	if disk < 0.0:
		return -1.0
	var w := sqrt(disk)
	var t := (-bb - w) / (2.0 * aa)
	if t < 0.0 and cc <= 0.0:
		return 0.0
	return t if t >= 0.0 and t <= 1.0 else -1.0

## Goldpfeil: lenkt zum Ziel, aber nur solange es frei zu sehen ist (nicht um Ecken)
func _lenken(delta: float) -> void:
	if float(ziel.get("unsichtbar_zeit")) > 0.0 or float(ziel.get("tarn")) > 0.3:
		ziel = null # unsichtbar geworden: er fliegt geradeaus weiter
		return
	var c: Vector3 = ziel.global_position + Vector3.UP * 1.15
	var frei := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, c, 1)).is_empty()
	if not frei or not ziel.lebt():
		return
	var d := v.normalized()
	var soll := (c - global_position).normalized()
	var w := d.angle_to(soll)
	if w > 0.0001:
		var achse := d.cross(soll).normalized()
		if achse.length() > 0.5:
			d = d.rotated(achse, minf(w, lenkung * delta))
	v = d * v.length()

func _durchlassen(g: Object) -> void:
	_durch.append(g)
	_durch_rids.append((g as CollisionObject3D).get_rid())
	if art == "gold" and g == ziel:
		ziel = null # der Goldpfeil kehrt nicht um

## Pfeil trifft eine Kaempferin. false: sie ist gerade geschuetzt (Startschutz, Dash), der Pfeil fliegt durch
func _treffen(g: Node3D, p: Vector3, kopf: bool) -> bool:
	var aus := global_position - v.normalized() * 3.0
	var r := "nichts"
	if echt:
		if not is_instance_valid(schuetzin):
			queue_free() # die Schuetzin ist weg (Menue, Figurwechsel)
			return true
		var sch := kopf_schaden if kopf else schaden
		var a := art if art != "" else ("kopf" if kopf else "pfeil")
		r = schuetzin.schlag(g, aus, sch, 0.6 if art == "gold" else 0.0, false, a, p)
		if r == "nichts":
			return false
		if r == "getroffen" or r == "gesendet":
			if getroffen_cb.is_valid():
				# Der Goldpfeil (Q) laedt X nicht auf (wie die Ult der Ritterin)
				getroffen_cb.call(kopf, sch, not g.netz and r == "getroffen" and art != "gold")
	elif float(g.get("schutz")) > 0.0:
		return false # nur zum Ansehen (Pfeil der Netz-Gegnerin): die eigene Figur ist gerade geschuetzt
	if r == "geblockt":
		EFFEKTE.funken(get_parent(), p, -v.normalized(), Color(1.0, 0.85, 0.5), 10, 5.0, 60.0)
		queue_free()
		return true
	TON.ort("pfeil_kopf" if kopf else "pfeil_koerper", p, -5.0 if kopf else -7.0, 1.0, 0.06)
	EFFEKTE.funken(get_parent(), p, -v.normalized(), FARBEN.get(art, FARBEN[""]) if art != "" else Color(1.0, 0.92, 0.8), 8 if art == "" else 18, 3.0, 50.0)
	if art == "gold":
		if einschlag_cb.is_valid():
			einschlag_cb.call(p, -v.normalized(), true)
		queue_free() # der Goldpfeil zerfaellt im Ziel (bogen_ult.gd macht den grossen Einschlag)
		return true
	# in der Getroffenen stecken bleiben, am naechsten Knochen (bewegt sich mit ihr)
	var an := _knochen_halter(g, p)
	if an == null:
		queue_free()
		return true
	var gt := global_transform
	gt.origin = p + v.normalized() * 0.10
	get_parent().remove_child(self)
	an.add_child(self)
	top_level = false
	global_transform = gt
	if an is BoneAttachment3D:
		tree_exiting.connect(func() -> void:
			if is_instance_valid(an) and not an.is_queued_for_deletion():
				an.queue_free()) # der Halter geht mit dem Pfeil
	streif.visible = false
	if licht:
		licht.visible = false
	steckt = STECKEN_AN
	set_physics_process(true)
	return true

## Halter am Knochen, der dem Treffpunkt am naechsten liegt (BoneAttachment3D im Skelett der Getroffenen)
func _knochen_halter(g: Node3D, p: Vector3) -> Node3D:
	var sk: Skeleton3D = g.get("skelett")
	if sk == null:
		return g.get("modell")
	var bester := -1
	var weit := INF
	for n: String in KNOCHEN:
		var k := sk.find_bone(n)
		if k < 0:
			continue
		var gp := sk.global_transform * sk.get_bone_global_pose(k)
		# Mitte des Knochens: etwas entlang seiner Richtung
		var m := gp.origin + gp.basis.y.normalized() * (0.09 if n != "hips" else 0.0)
		var dd := m.distance_to(p)
		if dd < weit:
			weit = dd
			bester = k
	if bester < 0:
		return g.get("modell")
	var h := BoneAttachment3D.new()
	sk.add_child(h)
	h.bone_idx = bester
	h.global_transform = sk.global_transform * sk.get_bone_global_pose(bester) # sofort richtig, nicht erst im naechsten Bild
	return h

func _stecken(p: Vector3, n: Vector3) -> void:
	global_position = p + v.normalized() * 0.12
	_ausrichten()
	streif.visible = false
	steckt = STECKEN
	EFFEKTE.funken(get_parent(), p, n, Color(0.75, 0.70, 0.62), 6, 2.5, 45.0)
	TON.ort("pfeil_wand", p, -7.0, 1.0, 0.08)
	if art != "":
		EFFEKTE.stoss(get_parent(), p + n * 0.05, FARBEN[art], 14, 2.2, 0.035)
		if licht:
			var tw := create_tween()
			tw.tween_property(licht, "light_energy", 0.0, 0.8)
	if art == "gold":
		# Steckt in Wand oder Boden: goldene Funken und Risse, das Leuchten klingt ab
		if einschlag_cb.is_valid():
			einschlag_cb.call(p, n, false)
		if glitzer:
			glitzer.emitting = false
		if aura_mat:
			var tw2 := create_tween()
			tw2.tween_method(func(w: float) -> void: aura_mat.set_shader_parameter("staerke", w), 1.0, 0.2, 1.2)
	steckende.append(self)
	while steckende.size() > MAX_STECKEN:
		var alt = steckende.pop_front()
		if is_instance_valid(alt):
			alt.queue_free()

func _verpuffen(p: Vector3) -> void:
	global_position = p
	queue_free()