extends Node3D
## Geworfene Knochenfeder der Zombie-Engel. Laesst sich blocken und mit der Drehattacke zerschlagen.

const EFFEKTE := preload("res://effekte.gd")
var spielerin: Node3D
var tempo := Vector3.ZERO
var zeit := 0.0

func _ready() -> void:
	add_to_group("federn")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector3(0.07, 0, 0), Vector3(-0.07, 0, 0), Vector3(0, 0.07, 0), Vector3(0, -0.07, 0)]:
		for v in [Vector3(0, 0, 0.34), Vector3(0, 0, -0.30), q]:
			st.add_vertex(v)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var a := StandardMaterial3D.new()
	a.albedo_color = Color(0.05, 0.04, 0.07)
	a.emission_enabled = true
	a.emission = Color(0.55, 0.12, 0.95)
	a.emission_energy_multiplier = 1.6
	a.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = a
	add_child(m)
	var c := CPUParticles3D.new()
	c.local_coords = false
	c.amount = 22
	c.lifetime = 0.35
	c.gravity = Vector3.ZERO
	c.initial_velocity_max = 0.3
	c.spread = 180.0
	var k := Curve.new()
	k.add_point(Vector2(0, 1)); k.add_point(Vector2(1, 0))
	c.scale_amount_curve = k
	var s := SphereMesh.new()
	s.radius = 0.045; s.height = 0.09; s.radial_segments = 6; s.rings = 3
	var b := StandardMaterial3D.new()
	b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.albedo_color = Color(0.7, 0.2, 1.3)
	s.material = b
	c.mesh = s
	add_child(c)
	look_at(global_position - tempo, Vector3.UP)

func _physics_process(delta: float) -> void:
	zeit += delta
	var nach := global_position + tempo * delta
	var p := spielerin.global_position
	var n := Geometry3D.get_closest_points_between_segments(global_position, nach, p + Vector3.UP * 0.3, p + Vector3.UP * 1.6)
	if n[0].distance_to(n[1]) < 0.36 and spielerin.lebt():
		if spielerin.treffer(p - tempo.normalized() * 2.0) != "nichts":
			weg()
			return
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, nach, 1))
	if h or zeit > 4.0:
		weg()
		return
	global_position = nach

func weg() -> void:
	EFFEKTE.stoss(get_parent(), global_position, Color(0.6, 0.2, 1.0), 10, 2.5, 0.04)
	queue_free()
