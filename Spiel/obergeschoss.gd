extends RefCounted
## Boden der oberen Halle: Betonplatte ueber den hohen Rippen, damit man dort kaempfen kann.

const VON := Vector3(4.6, 15.4, 11.7)
const BIS := Vector3(24.4, 16.74, 19.6)

static func bauen(karte: Node3D) -> void:
	var b := BoxMesh.new()
	b.size = BIS - VON
	var m := MeshInstance3D.new()
	m.name = "Obergeschoss"
	m.mesh = b
	for x: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count():
			var s := x.mesh.surface_get_material(i) as BaseMaterial3D
			if s and s.resource_name.begins_with("Tiles_Concrete"):
				var k := s.duplicate() as BaseMaterial3D
				k.uv1_triplanar = true
				k.uv1_world_triplanar = true
				k.uv1_scale = Vector3.ONE * 0.22
				m.material_override = k
	karte.add_child(m)
	m.position = (VON + BIS) * 0.5
