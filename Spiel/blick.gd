extends SkeletonModifier3D
## Oberkoerper folgt dem Blick nach oben und unten (Bogenschuetzinnen beim Zielen, bogen.gd).
## Dreht spine, chest und neck um die Rechts-Achse des Modells, weich ein- und ausgeblendet.

const ANTEILE := {"spine": 0.30, "chest": 0.38, "neck": 0.32} # so verteilt sich die Neigung
const OBEN := 0.85 # hoechstens so weit nach hinten (rad)
const UNTEN := -0.75 # hoechstens so weit nach vorn
const NEUTRAL := -0.15 # bei diesem Kamerawinkel steht sie gerade

var koerper: Node3D
var knochen: Array = [] # [id, anteil]
var staerke := 0.0 # 0 aus, 1 voll
var winkel := 0.0 # aktuelle Neigung (geglaettet)
var ziel_staerke := 0.0 # Bogen (bogen.gd): so stark folgt der Oberkoerper der Schussrichtung (0..1)
var vorgabe := INF # Bogen: Neigung der Schussrichtung (rad, + = nach oben), INF = keine
const BOGEN_ANTEIL := 0.6 # so viel der Schussneigung macht der Oberkoerper, den Rest die Arme (IK)
# Bogen: Beim Spannen drehen sich die Schultern weiter seitlich zum Ziel (zusaetzlich zur Drehung des ganzen Modells),
# Hals und Kopf drehen zurueck, damit sie zum Ziel schaut
const DREH := 0.45 # rad
const DREH_ANTEILE := {"spine": 0.35, "chest": 0.65}
const KOPF_ANTEILE := {"neck": 0.45, "head": 0.55}
var dreh_knochen: Array = [] # [id, anteil]
var kopf_knochen: Array = []
var dreh_staerke := 0.0 # bogen.gd: 0..1
var ziel_richtung := Vector3.ZERO # bogen.gd: Schussrichtung (Welt)

func einrichten(k: Node3D, s: Skeleton3D) -> void:
	koerper = k
	s.add_child(self)
	for n in ANTEILE:
		var id := s.find_bone(n)
		if id >= 0:
			knochen.append([id, ANTEILE[n]])
	for n in DREH_ANTEILE:
		var id := s.find_bone(n)
		if id >= 0:
			dreh_knochen.append([id, DREH_ANTEILE[n]])
	for n in KOPF_ANTEILE:
		var id := s.find_bone(n)
		if id >= 0:
			kopf_knochen.append([id, KOPF_ANTEILE[n]])

## Knochen um eine Welt-Achse drehen (um seinen eigenen Ursprung)
static func _drehen(s: Skeleton3D, welt: Basis, id: int, achse_welt: Vector3, w: float) -> void:
	var eltern := s.get_bone_parent(id)
	var eb: Basis = welt * (s.get_bone_global_pose(eltern).basis if eltern >= 0 else Basis.IDENTITY)
	var achse := (eb.orthonormalized().inverse() * achse_welt).normalized()
	s.set_bone_pose_rotation(id, (Quaternion(achse, w) * s.get_bone_pose_rotation(id)).normalized())

func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null or koerper == null or knochen.is_empty():
		return
	var dt := clampf(delta, 0.0005, 0.05)
	var an := false # Nutzerwunsch: beim Power-up kein Mitneigen mehr, die Staebe fliegen in ihre Blickrichtung
	staerke = move_toward(staerke, 1.0 if an else 0.0, dt * (5.0 if an else 3.0))
	var soll := clampf(koerper.kamera_pitch - NEUTRAL, UNTEN, OBEN) * smoothstep(0.0, 1.0, staerke)
	if vorgabe != INF and ziel_staerke > 0.0:
		soll = lerpf(soll, clampf(vorgabe * BOGEN_ANTEIL, UNTEN, OBEN), smoothstep(0.0, 1.0, ziel_staerke))
	winkel = lerpf(winkel, soll, 1.0 - exp(-14.0 * dt))
	var mod: Node3D = koerper.modell
	var welt := s.global_basis.orthonormalized()
	var kd := smoothstep(0.0, 1.0, dreh_staerke)
	if kd > 0.001 and ziel_richtung != Vector3.ZERO:
		var hoch: Vector3 = mod.global_basis.y.normalized()
		var vor: Vector3 = mod.global_basis.z
		vor.y = 0.0
		var zr := ziel_richtung
		zr.y = 0.0
		# so weit ist das ganze Modell vom Ziel weg nach rechts gedreht (+ = Ziel liegt links)
		var modell_dreh := clampf(vor.signed_angle_to(zr, Vector3.UP), -1.2, 1.2) if vor.length() > 0.01 and zr.length() > 0.01 else 0.0
		for e in dreh_knochen:
			_drehen(s, welt, e[0], hoch, -DREH * kd * e[1])
		for e in kopf_knochen:
			_drehen(s, welt, e[0], hoch, (DREH * kd + modell_dreh * kd) * e[1])
	if absf(winkel) < 0.001:
		return
	# Modell schaut nach +Z, seine linke Seite ist +X: Drehung um +X mit negativem Winkel hebt den Oberkoerper
	var achse_welt: Vector3 = mod.global_basis.x.normalized()
	for e in knochen:
		var id: int = e[0]
		var eltern := s.get_bone_parent(id)
		var eb: Basis = welt * (s.get_bone_global_pose(eltern).basis if eltern >= 0 else Basis.IDENTITY)
		var achse := (eb.orthonormalized().inverse() * achse_welt).normalized()
		var q := s.get_bone_pose_rotation(id)
		s.set_bone_pose_rotation(id, (Quaternion(achse, -winkel * e[1]) * q).normalized())