extends SkeletonModifier3D
## Setzt beide Fuesse auf den echten Boden (Treppen, Kanten, Schraegen) und
## senkt oder hebt die Huefte passend dazu.

var koerper: CharacterBody3D
var soll := 1.0
var kraft := 0.0
var hub := [0.0, 0.0]
var neigung := [Vector3.UP, Vector3.UP]
var becken := 0.0
var ids: Array = []
var huefte := -1

func einrichten(k: CharacterBody3D, s: Skeleton3D) -> void:
	koerper = k
	s.add_child(self)
	huefte = s.find_bone("hips")
	for q in ["R", "L"]:
		ids.append([s.find_bone("thigh" + q), s.find_bone("shin" + q), s.find_bone("foot" + q)])

func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null or koerper == null:
		return
	kraft = move_toward(kraft, soll, delta * 7.0)
	if kraft <= 0.001:
		hub = [0.0, 0.0]
		becken = 0.0
		return
	var g := s.global_transform
	var vor := g.basis.z.normalized()
	var knoechel: Array = []
	for i in 2:
		var a := s.get_bone_global_pose(ids[i][2])
		knoechel.append(a)
		var w := g * a.origin
		var hoehe := -INF
		var n := Vector3.UP
		for o in [0.0, 0.13]:
			var p: Vector3 = Vector3(w.x, g.origin.y, w.z) + vor * o
			var h: Dictionary = koerper.strahl(p + Vector3.UP * 0.7, p + Vector3.DOWN * 0.6)
			if h and h.normal.y > 0.5 and h.position.y > hoehe:
				hoehe = h.position.y
				n = h.normal
		var ziel := 0.0
		if hoehe > -INF:
			ziel = clampf(hoehe - g.origin.y, -0.42, 0.45)
		hub[i] = lerpf(hub[i], ziel, 1.0 - exp(-20.0 * delta))
		neigung[i] = neigung[i].lerp(n, 1.0 - exp(-12.0 * delta)).normalized()
	becken = lerpf(becken, clampf(minf(hub[0], hub[1]), -0.40, 0.2), 1.0 - exp(-16.0 * delta))
	var hp := s.get_bone_global_pose(huefte)
	hp.origin.y += becken * kraft
	s.set_bone_global_pose(huefte, hp)
	var drehung := g.basis.orthonormalized().inverse()
	for i in 2:
		var t := s.get_bone_global_pose(ids[i][0])
		var k := s.get_bone_global_pose(ids[i][1])
		var alt := s.get_bone_global_pose(ids[i][2]).origin
		var ziel: Vector3 = knoechel[i].origin + Vector3.UP * float(hub[i]) * kraft
		var l1 := t.origin.distance_to(k.origin)
		var l2 := k.origin.distance_to(alt)
		var d := ziel - t.origin
		var l := clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.999)
		var r := d.normalized()
		ziel = t.origin + r * l
		var pol := k.origin - t.origin
		pol -= r * pol.dot(r)
		if pol.length() < 0.02:
			pol = Vector3.BACK - r * r.z
		var a := acos(clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0))
		var knie := t.origin + r * cos(a) * l1 + pol.normalized() * sin(a) * l1
		var tb := Basis(Quaternion((k.origin - t.origin).normalized(), (knie - t.origin).normalized())) * t.basis
		var kb := Basis(Quaternion((alt - k.origin).normalized(), (ziel - knie).normalized())) * k.basis
		s.set_bone_global_pose(ids[i][0], Transform3D(tb, t.origin))
		s.set_bone_global_pose(ids[i][1], Transform3D(kb, knie))
		var kipp := Quaternion(Vector3.UP, (drehung * neigung[i]).normalized())
		var fb := Basis(Quaternion.IDENTITY.slerp(kipp, kraft * 0.8)) * (knoechel[i] as Transform3D).basis
		s.set_bone_global_pose(ids[i][2], Transform3D(fb, ziel))
