extends SkeletonModifier3D
## Wipp-Physik fuer die zwei Brustknochen brustL/brustR (nur Haut des Ult-Koerpers).
## Zwei getrennte Federn schwingen bei Beschleunigung nach: kraeftig beim Sprinten, Springen und Landen.

const FEDER_R := 118.0 # Rueckstellkraft rechts
const FEDER_L := 106.0 # links etwas weicher, damit beide nicht exakt gleich wippen
const DAEMPFUNG_R := 5.2
const DAEMPFUNG_L := 4.7
const ANTRIEB := 3.4 # wie stark Beschleunigung auslenkt
const SPRINT_SCHUB := 0.65 # zusaetzlicher Antrieb beim Sprinten
const MAX_WINKEL := 0.62 # rad (ca. 35 Grad)
const MAX_BESCHL := 55.0

var koerper: CharacterBody3D
var ids: Array[int] = []
var achse := -1
var winkel_r := Vector2.ZERO # x: vor/zurueck, y: seitlich
var winkel_l := Vector2.ZERO
var tempo_r := Vector2.ZERO
var tempo_l := Vector2.ZERO
var letzte_pos := Vector3.ZERO
var letzte_vel := Vector3.ZERO
var startklar := false
var fuell_t := 0.0
var spike := 0.0 # groesster Wert seit letztem Print (nur fuer Tests)

func einrichten(k: CharacterBody3D, s: Skeleton3D) -> void:
	koerper = k
	s.add_child(self)
	achse = s.find_bone("chest")
	for q in ["R", "L"]:
		ids.append(s.find_bone("brust" + q))

func zuruecksetzen() -> void:
	winkel_r = Vector2.ZERO
	winkel_l = Vector2.ZERO
	tempo_r = Vector2.ZERO
	tempo_l = Vector2.ZERO
	letzte_vel = Vector3.ZERO
	startklar = false
	spike = 0.0

func _feder(x: Vector2, v: Vector2, antrieb: Vector2, k: float, c: float, dt: float) -> Array:
	v += (antrieb - x * k - v * c) * dt
	x += v * dt
	var laenge := x.length()
	if laenge > MAX_WINKEL:
		x = x / laenge * MAX_WINKEL
		v *= 0.5
	return [x, v]

func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null or koerper == null or achse < 0 or ids[0] < 0 or ids[1] < 0:
		return
	var dt := clampf(delta, 0.0005, 0.04)
	var welt := s.global_transform
	var brust_k: Transform3D = welt * s.get_bone_global_pose(achse)
	var p := brust_k.origin
	if not startklar:
		letzte_pos = p
		letzte_vel = Vector3.ZERO
		startklar = true
		return
	# Beschleunigung des Brustkorbs (aus der Knochenbewegung, enthaelt auch das Wippen der Laufanimation)
	var vel := (p - letzte_pos) / dt
	var a := ((vel - letzte_vel) / dt).limit_length(MAX_BESCHL)
	letzte_pos = p
	letzte_vel = vel
	# Koerperachsen aus dem Modell (es dreht sich mit der Blickrichtung), Modell schaut lokal nach +Z
	var mod: Node3D = koerper.get("modell")
	var kb: Basis = mod.global_transform.basis if mod else welt.basis
	var vor := kb.z; vor.y = 0.0
	if vor.length() < 0.01: vor = Vector3(0, 0, 1)
	vor = vor.normalized()
	var seit := Vector3.UP.cross(vor).normalized()
	var oben := Vector3.UP
	var achse_seit := brust_k.basis.inverse() * seit
	var achse_hoch := brust_k.basis.inverse() * oben
	var a_seit := a.dot(seit)
	var a_vorn := a.dot(vor)
	var a_hoch := a.dot(oben)
	# Sprint-Anteil: flotte Bewegung am Boden bringt zusaetzlichen Schub
	var flach := Vector3(koerper.velocity.x, 0, koerper.velocity.z).length()
	var schnell := clampf((flach - 1.8) / 2.4, 0.0, 1.0)
	if koerper is Object and koerper.get("boden") == false:
		schnell *= 0.35
	fuell_t += dt * (9.0 + 5.0 * schnell)
	var schub := sin(fuell_t) * SPRINT_SCHUB * schnell
	# Traegheit wirkt der Beschleunigung entgegen: nach oben beschleunigt -> wippt nach unten (positive Neigung)
	var vor_zur := (a_hoch * 0.9 + a_vorn * 1.15) * ANTRIEB + schub * 5.0
	var seitlich := -a_seit * ANTRIEB * 0.18
	var antrieb := Vector2(vor_zur, seitlich)
	var r := _feder(winkel_r, tempo_r, antrieb, FEDER_R, DAEMPFUNG_R, dt)
	winkel_r = r[0]; tempo_r = r[1]
	var l := _feder(winkel_l, tempo_l, antrieb * 1.04, FEDER_L, DAEMPFUNG_L, dt)
	winkel_l = l[0]; tempo_l = l[1]
	spike = maxf(spike, maxf(winkel_r.length(), winkel_l.length()))
	_anwenden(s, ids[0], winkel_r, achse_seit, achse_hoch)
	_anwenden(s, ids[1], winkel_l, achse_seit, achse_hoch)

func _anwenden(s: Skeleton3D, knochen: int, w: Vector2, seit: Vector3, hoch: Vector3) -> void:
	var q := s.get_bone_pose_rotation(knochen)
	var dreh := Quaternion(seit, w.x) * Quaternion(hoch, w.y)
	s.set_bone_pose_rotation(knochen, (dreh * q).normalized())
