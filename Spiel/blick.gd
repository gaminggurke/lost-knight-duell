extends SkeletonModifier3D
## Oberkoerper folgt dem Blick nach oben und unten (waehrend des Power-ups der Ritterin).
## Dreht spine, chest und neck um die Rechts-Achse des Modells, weich ein- und ausgeblendet.

const ANTEILE := {"spine": 0.30, "chest": 0.38, "neck": 0.32} # so verteilt sich die Neigung
const OBEN := 0.85 # hoechstens so weit nach hinten (rad)
const UNTEN := -0.75 # hoechstens so weit nach vorn
const NEUTRAL := -0.15 # bei diesem Kamerawinkel steht sie gerade

var koerper: Node3D
var knochen: Array = [] # [id, anteil]
var staerke := 0.0 # 0 aus, 1 voll
var winkel := 0.0 # aktuelle Neigung (geglaettet)

func einrichten(k: Node3D, s: Skeleton3D) -> void:
	koerper = k
	s.add_child(self)
	for n in ANTEILE:
		var id := s.find_bone(n)
		if id >= 0:
			knochen.append([id, ANTEILE[n]])

func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null or koerper == null or knochen.is_empty():
		return
	var dt := clampf(delta, 0.0005, 0.05)
	var an := false # Nutzerwunsch: beim Power-up kein Mitneigen mehr, die Staebe fliegen in ihre Blickrichtung
	staerke = move_toward(staerke, 1.0 if an else 0.0, dt * (5.0 if an else 3.0))
	var soll := clampf(koerper.kamera_pitch - NEUTRAL, UNTEN, OBEN) * smoothstep(0.0, 1.0, staerke)
	winkel = lerpf(winkel, soll, 1.0 - exp(-14.0 * dt))
	if absf(winkel) < 0.001:
		return
	var mod: Node3D = koerper.modell
	# Modell schaut nach +Z, seine linke Seite ist +X: Drehung um +X mit negativem Winkel hebt den Oberkoerper
	var achse_welt: Vector3 = mod.global_basis.x.normalized()
	var welt := s.global_basis.orthonormalized()
	for e in knochen:
		var id: int = e[0]
		var eltern := s.get_bone_parent(id)
		var eb: Basis = welt * (s.get_bone_global_pose(eltern).basis if eltern >= 0 else Basis.IDENTITY)
		var achse := (eb.orthonormalized().inverse() * achse_welt).normalized()
		var q := s.get_bone_pose_rotation(id)
		s.set_bone_pose_rotation(id, (Quaternion(achse, -winkel * e[1]) * q).normalized())