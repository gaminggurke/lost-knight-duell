extends RefCounted
## Kleine einmalige Partikel: Funken beim Blocken, dunkler Staub bei Treffern.

static func stoss(wo: Node, p: Vector3, farbe: Color, menge := 16, tempo := 3.5, groesse := 0.05, leuchten := true) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.95
	c.amount = menge
	c.lifetime = 0.45 if leuchten else 0.9
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = tempo * 0.4
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -7.0 if leuchten else 0.6, 0)
	c.damping_min = 1.0
	c.damping_max = 3.0
	var kurve := Curve.new()
	kurve.add_point(Vector2(0, 1))
	kurve.add_point(Vector2(1, 0))
	c.scale_amount_curve = kurve
	c.scale_amount_min = 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if leuchten else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.albedo_color = farbe
	if leuchten:
		m.emission_enabled = true
		m.emission = farbe
		m.emission_energy_multiplier = 2.0
	var k := SphereMesh.new()
	k.radius = groesse * 0.5
	k.height = groesse
	k.radial_segments = 6
	k.rings = 3
	k.material = m
	c.mesh = k
	wo.add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)

static var _lager := {}
const _KOPF := "shader_type spatial;\nrender_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\n"

static func _shader(name: String, code: String) -> ShaderMaterial:
	var FARBE = load("res://farbe.gd")
	name += FARBE.schluessel()
	if not _lager.has(name):
		var s := Shader.new()
		s.code = _KOPF + FARBE.code(code)
		_lager[name] = s
	var m := ShaderMaterial.new()
	m.shader = _lager[name]
	return m

static func _platte(wo: Node, groesse: Vector2, m: ShaderMaterial, liegend: bool) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = groesse
	if liegend:
		q.orientation = PlaneMesh.FACE_Y
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wo.add_child(i)
	return i

static func _ablauf(i: MeshInstance3D, m: ShaderMaterial, dauer: float) -> void:
	m.set_shader_parameter("t", 0.0)
	var tw := i.create_tween()
	tw.tween_method(func(x): m.set_shader_parameter("t", x), 0.0, 1.0, dauer)
	tw.tween_callback(i.queue_free)

## Druckwelle am Boden
static func ring(wo: Node, p: Vector3, radius: float, farbe: Color, dauer := 0.4) -> void:
	var m := _shader("ring", """uniform float t = 0.0; uniform vec4 farbe : source_color;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float R = 1.0 - pow(1.0 - t, 2.6);
	float f = exp(-pow((r - R * 0.93) * (16.0 - 8.0 * t), 2.0)) + 0.35 * smoothstep(R - 0.5, R, r) * step(r, R);
	ALBEDO = farbe.rgb * 1.5;
	ALPHA = clamp(f * pow(clamp(1.0 - t, 0.0, 1.0), 1.3) * step(r, 1.0), 0.0, 1.0);
}""")
	m.set_shader_parameter("farbe", farbe)
	var i := _platte(wo, Vector2.ONE * radius * 2.0, m, true)
	i.global_position = p
	_ablauf(i, m, dauer)

## Glühende Risse im Boden nach dem Aufprall (normal: an einer Wand, z. B. beim Goldpfeil)
static func risse(wo: Node, p: Vector3, radius: float, normal := Vector3.UP) -> void:
	var m := _shader("risse", """uniform float t = 0.0; uniform float saat = 0.0;
float h(float x) { return fract(sin(x * 91.7 + saat) * 4375.5); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q); float a = atan(q.y, q.x) / TAU + 0.5;
	float N = 11.0; float d = 1.0;
	for (int k = -1; k <= 1; k++) {
		float id = mod(floor(a * N) + float(k), N);
		float mitte = (floor(a * N) + float(k) + 0.25 + 0.5 * h(id)) / N;
		// Riss laeuft in geraden Stuecken mit Knicken nach aussen
		float s = r * 6.0; float i0 = floor(s); float kn = mix(h(id * 7.0 + i0), h(id * 7.0 + i0 + 1.0), fract(s)) - 0.5;
		float ab = abs(a - mitte + kn * 0.045) * TAU * r;
		float lang = 0.45 + 0.55 * h(id + 3.0);
		float breit = 0.011 * (1.0 - r / lang) + 0.0005;
		d = min(d, ab / max(breit, 0.001) * 0.026 + step(lang, r));
	}
	float w = 0.026;
	float linie = smoothstep(w, w * 0.3, d) * smoothstep(0.0, 0.08, t + 0.1);
	float glut = clamp(1.0 - t * 1.8, 0.0, 1.0);
	ALBEDO = mix(vec3(0.02, 0.018, 0.015), vec3(2.6, 1.0, 0.18), glut);
	ALPHA = clamp(linie * clamp((1.0 - t) * 2.5, 0.0, 1.0) + exp(-r * r * 9.0) * 0.35 * glut, 0.0, 1.0) * step(r, 1.0);
}""")
	m.set_shader_parameter("saat", randf() * 50.0)
	var i := _platte(wo, Vector2.ONE * radius * 2.0, m, true)
	i.global_position = p
	if normal.is_equal_approx(Vector3.UP) or normal.length() < 0.5:
		i.rotation.y = randf() * TAU
	else:
		# liegende Platte (Flaeche +Y) so drehen, dass +Y entlang der Normale zeigt
		var y := normal.normalized()
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		i.global_basis = Basis(x, y, x.cross(y)).rotated(y, randf() * TAU)
	_ablauf(i, m, 2.4)

## Kleiner Krater ohne Leuchten: dunkle Mulde mit Rissen, Steinkranz und etwas Staub
static func krater(wo: Node, p: Vector3) -> void:
	var m := _shader("krater", """uniform float t = 0.0; uniform float saat = 0.0;
float h(float x) { return fract(sin(x * 91.7 + saat) * 4375.5); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q); float a = atan(q.y, q.x) / TAU + 0.5; float N = 9.0; float l = 0.0;
	for (int k = -1; k <= 1; k++) {
		float id = mod(floor(a * N) + float(k), N); float mi = (floor(a * N) + float(k) + 0.25 + 0.5 * h(id)) / N;
		float s = r * 6.0; float i0 = floor(s); float kn = mix(h(id * 7.0 + i0), h(id * 7.0 + i0 + 1.0), fract(s)) - 0.5;
		float lang = 0.55 + 0.45 * h(id + 3.0);
		l = max(l, smoothstep(0.030 * max(0.0, 1.0 - r / lang) + 0.002, 0.0, abs(a - mi + kn * 0.05) * TAU * r) * step(r, lang));
	}
	float rand_ = 0.36 + 0.05 * (h(floor(a * 23.0)) - 0.5);
	float mulde = smoothstep(rand_ + 0.05, rand_ - 0.12, r) * 0.62;
	ALBEDO = vec3(0.045, 0.036, 0.026);
	ALPHA = clamp(max(l * 0.9, mulde), 0.0, 1.0) * clamp((1.0 - t) * 4.0, 0.0, 1.0);
}""")
	m.set_shader_parameter("saat", randf() * 50.0)
	var i := _platte(wo, Vector2.ONE * 2.6, m, true)
	i.global_position = p + Vector3.UP * 0.035
	_ablauf(i, m, 3.2)
	# Aufgeworfene Brocken rundherum, sinken am Ende in den Boden
	var stein := StandardMaterial3D.new()
	stein.albedo_color = Color(0.66, 0.60, 0.48)
	stein.roughness = 0.95
	var bm := SphereMesh.new() # wenige Ecken, sieht dadurch wie ein Brocken aus
	bm.radius = 0.075
	bm.height = 0.13
	bm.radial_segments = 5
	bm.rings = 2
	bm.material = stein
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = 20
	for k in 20:
		var w := TAU * (k + randf_range(-0.4, 0.4)) / 20.0
		var b := Basis(Vector3.UP, -w + PI * 0.5) * Basis(Vector3.RIGHT, randf_range(-0.7, -0.2)) * Basis(Vector3.BACK, randf_range(-0.3, 0.3))
		mm.set_instance_transform(k, Transform3D(b.scaled(Vector3(randf_range(0.7, 1.3), randf_range(0.5, 1.0), randf_range(0.6, 1.2)) * randf_range(0.45, 1.25)), Vector3(cos(w), 0.0, sin(w)) * randf_range(0.42, 0.70) + Vector3.UP * 0.02))
	var kranz := MultiMeshInstance3D.new()
	kranz.multimesh = mm
	kranz.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wo.add_child(kranz)
	kranz.global_position = p + Vector3.DOWN * 0.12
	var tw := kranz.create_tween()
	tw.tween_property(kranz, "global_position", p, 0.05)
	tw.tween_interval(2.3)
	tw.tween_property(kranz, "global_position", p + Vector3.DOWN * 0.25, 0.8)
	tw.tween_callback(kranz.queue_free)
	stoss(wo, p + Vector3.UP * 0.1, Color(0.52, 0.47, 0.38), 24, 3.2, 0.08, false)
## Leuchtender Schnitt quer durch den Gegner, in Richtung der Klinge
static func schnitt(wo: Node, p: Vector3, zug: Vector3, laenge: float, dauer := 0.20) -> void:
	var k := wo.get_viewport().get_camera_3d()
	if k == null:
		return
	var m := _shader("schnitt", """uniform float t = 0.0;
void fragment() {
	float x = UV.x * 2.0 - 1.0; float y = UV.y * 2.0 - 1.0;
	// Der Strich schiesst durch und wird dann hinten duenner
	float vorn = mix(-1.0, 1.05, clamp(t * 4.5, 0.0, 1.0)); float hinten = mix(-1.05, 0.7, clamp((t - 0.25) * 1.35, 0.0, 1.0));
	float form = clamp(1.0 - x * x, 0.0, 1.0) * step(x, vorn) * smoothstep(hinten - 0.05, hinten + 0.35, x);
	float b = 0.20 * form * (1.0 - 0.6 * t) + 0.0001;
	float kern = smoothstep(b, b * 0.35, abs(y));
	float schein = exp(-abs(y) / (b * 2.2 + 0.001)) * form;
	ALBEDO = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.93, 0.80), kern) * (1.6 + kern * 1.6);
	ALPHA = clamp(kern + schein * 0.7, 0.0, 1.0) * clamp((1.0 - t) * 3.0, 0.0, 1.0) * step(0.001, form);
}""")
	var i := _platte(wo, Vector2(laenge, laenge * 0.30), m, false)
	var z := (k.global_position - p).normalized()
	var x := (zug - z * zug.dot(z))
	x = x.normalized() if x.length() > 0.15 else k.global_basis.x
	i.global_transform = Transform3D(Basis(x, z.cross(x), z), p + z * 0.35)
	_ablauf(i, m, dauer)

## Funkenstriche, die in eine Richtung davonspritzen
static func funken(wo: Node, p: Vector3, r: Vector3, farbe: Color, menge := 16, tempo := 8.0, streuung := 32.0) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = menge
	c.lifetime = 0.38
	c.direction = r
	c.spread = streuung
	c.initial_velocity_min = tempo * 0.35
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -12.0, 0)
	c.damping_min = 4.0
	c.damping_max = 9.0
	c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(farbe.r * 2.2, farbe.g * 2.2, farbe.b * 2.2)
	var b := BoxMesh.new()
	b.size = Vector3(0.014, 0.26, 0.014)
	b.material = m
	c.mesh = b
	wo.add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)

## Dunkle Tropfen, die der Klinge hinterherfliegen
static func spritzer(wo: Node, p: Vector3, r: Vector3, menge := 22, tempo := 5.0) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = menge
	c.lifetime = 0.75
	c.direction = (r + Vector3.UP * 0.35).normalized()
	c.spread = 26.0
	c.initial_velocity_min = tempo * 0.25
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -11.0, 0)
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(0.7, 0.8))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.35
	c.scale_amount_max = 1.2
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.012, 0.018)
	m.roughness = 0.35
	var k := SphereMesh.new()
	k.radius = 0.035
	k.height = 0.07
	k.radial_segments = 6
	k.rings = 3
	k.material = m
	c.mesh = k
	wo.add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)