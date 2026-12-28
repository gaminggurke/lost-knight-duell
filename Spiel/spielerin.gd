extends "res://laeufer.gd"
## Steuerung, Kamera, Animation, Angriff, Schild, Flug und Haar-/Stoffphysik der Figur.

signal verletzt
signal gestorben

const EFFEKTE := preload("res://effekte.gd")
const SPEZIAL := preload("res://spezial.gd")
const ULT := preload("res://ult.gd")
const TON := preload("res://ton.gd")
const ULT_KILLS := 10 # so viele Gegner laden die Ult auf
const SPEZIAL_ABKLINGZEIT := 25.0
const STURZ_AB := 0.40 # so lange holt sie in der Luft aus
const STURZ_TEMPO := 36.0
const HIEBSTURZ_AB := 0.17 # kurzes Ausholen beim Sturzhieb, danach zeigt das Schwert nach unten
# Dreier-Kombination: von/bis = Klinge trifft, schritt = Ausfallschritt, weiter = ab hier geht der naechste Hieb los
const HIEBE := [
	{"dauer": 0.70, "weiter": 0.46, "von": 0.215, "bis": 0.38, "schritt": Vector2(0.19, 0.33), "tempo": 6.5, "schaden": 1, "kraft": 4.6},
	{"dauer": 0.68, "weiter": 0.43, "von": 0.175, "bis": 0.33, "schritt": Vector2(0.14, 0.28), "tempo": 7.5, "schaden": 1, "kraft": 5.0},
	{"dauer": 0.96, "weiter": 0.72, "von": 0.355, "bis": 0.50, "schritt": Vector2(0.26, 0.43), "tempo": 8.0, "schaden": 2, "kraft": 8.0},
]
const SPEZIAL_DAUER := 2.12
const STOSS_TEMPO := 25.0
const FUSS := preload("res://fussik.gd")
const WIPPE := preload("res://wippe.gd")
const MAX_LEBEN := 100 # Duell: lange Lebensleiste statt Herzen
const BLOCK_ABKLINGZEIT := 1.5
const FLUG := 4.2
const FLUG_SCHNELL := 7.0
const STEIGEN := 3.4
const DECKE := 24.0
const FLUGZEIT := 10.0 # so lange tragen die Fluegel insgesamt
const FLUG_RUHE := 10.0 # danach bleiben sie so lange eingeklappt
const EINKLAPPEN := 0.95
const AUSKLAPPEN := 1.05
const FELD_MIN := Vector3(-5, 0, -41)
const FELD_MAX := Vector3(34, 0, 20.5)

const GEHEN := 1.45
const RENNEN := 4.4
const SPRUNG := 5.9
const MAUS := 0.0025
const OBERKOERPER := ["spine", "chest", "neck", "head", "clav", "upperarm", "forearm", "hand", "wing"]

var modell: Node3D
var skelett: Skeleton3D
var baum: AnimationTree
var arm: SpringArm3D
var kamera: Camera3D
var zustand := ""
var leben := MAX_LEBEN
var schutz := 0.0 # kurz unverwundbar nach einem Treffer
var stoss := Vector3.ZERO
var blockt := false
var block_kraft := 0.0
var block_pause := 0.0
var fliegt := false
var flug_rest := FLUGZEIT
var flug_ruhe := 0.0
var klappe := 0.0
var faellt := false # nach dem Loslassen geht es schnell nach unten
var spezial_zeit := 0.0
var spezial_pause := 0.0
var spezial_richtung := Vector3.FORWARD
var spezial_boden := true
var gebremst := false
var aufgespiesst: Array = []
var effekt: Node3D
var hand_alt: Node3D
var hand_neu: Node3D
var abgestuerzt := false
var steuerbar := false # aus, solange das Hauptmenue offen ist
var hoch_vorher := false
var luft_zeit := 0.0
var zeit_tot := 0.0
var ziel_gegner = null
var getroffene: Array = []
var fluegel_spuren: Array = []
var fuesse: SkeletonModifier3D
var wippe: SkeletonModifier3D
var traegheit: Node3D
var klinge_0 := Vector3.ZERO
var zoom := 3.6
var kamera_yaw := 0.0
var kamera_pitch := -0.15
var angriff_zeit := 0.0
var naechster_angriff := 1
var hieb: Dictionary = HIEBE[0]
var hieb_nr := 1
var letzter_hieb := 0
var aufgeschlagen := false
var spitze_alt := Vector3.ZERO
var halt_bis := 0
var sturz := false
var sturz_ziel := Vector3.ZERO
var sturz_weg := 0.0
var kamera_y := 0.0
var vorgemerkt := false
var startpunkt := Vector3.ZERO
var spur: MeshInstance3D
var spur_punkte: Array = []
var hand := -1
var wucht := 0.0
var klinge_a := Vector3.ZERO
var klinge_b := Vector3.ZERO
var rock_sim: SpringBoneSimulator3D
var rock_ketten: PackedInt32Array = []
var rock_faktor: PackedFloat32Array = []
var rock_hoch := 0.0
var hieb_ton := true
var gerufen := false
var schritt_weg := 0.0
var fluegel_knochen := -1
var fluegel_y := 0.0
var fluegel_oben := false
var falt_alt := 0.0
var hieb_sturz := 0.0 # laeuft gerade ein Sturzhieb?
var hieb_unten := false
var hieb_weg := 0.0
var hieb_ziel: Node3D
var ult_zeit := 0.0
var ult_ladung := 0
var ult_blitz := 0.0
var ult_effekt: Node3D

func start(p: Vector3) -> void:
	startpunkt = p
	_versetzen(p)

func _ready() -> void:
	_form(0.27, 1.72)

	modell = load("res://modelle/ritterin.glb").instantiate()
	add_child(modell)
	skelett = modell.find_children("*", "Skeleton3D", true, false)[0]

	arm = SpringArm3D.new()
	arm.top_level = true
	arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	arm.spring_length = zoom
	arm.margin = 0.15
	var kugel := SphereShape3D.new()
	kugel.radius = 0.18
	arm.shape = kugel
	arm.add_excluded_object(get_rid())
	add_child(arm)
	kamera = Camera3D.new()
	kamera.fov = 65
	kamera.near = 0.08
	kamera.far = 1500
	arm.add_child(kamera)
	kamera.make_current()

	_animationen()
	skelett.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	fuesse = FUSS.new()
	fuesse.einrichten(self, skelett)
	_physik_knochen()
	wippe = WIPPE.new()
	wippe.einrichten(self, skelett)
	_schwertspur()
	hand_alt = modell.find_child("HandL", true, false)
	hand_neu = modell.find_child("FaustL", true, false)
	hand_neu.visible = false
	effekt = SPEZIAL.new()
	add_child(effekt)
	effekt.einrichten(self, klinge_0, klinge_b)
	ult_effekt = ULT.new()
	add_child(ult_effekt)
	ult_effekt.einrichten(self, klinge_0, klinge_b)
# ---------------------------------------------------------------- Animation
const LAGEN := ["idle", "walk", "run", "air", "fly", "glide", "death"]

func _animationen() -> void:
	var ap: AnimationPlayer = modell.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["idle", "walk", "run", "air", "fly", "glide", "block"]:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var bt := AnimationNodeBlendTree.new()
	var tr := AnimationNodeTransition.new()
	tr.xfade_time = 0.2
	tr.input_count = LAGEN.size()
	for i in LAGEN.size():
		var n: String = LAGEN[i]
		tr.set_input_name(i, n)
		var a := AnimationNodeAnimation.new()
		a.animation = n
		bt.add_node(n, a)
	bt.add_node("bewegung", tr)
	for i in LAGEN.size():
		var n: String = LAGEN[i]
		if n in ["walk", "run", "fly"]:
			# Abspieltempo passt sich der echten Geschwindigkeit an
			bt.add_node("tempo_" + n, AnimationNodeTimeScale.new())
			bt.connect_node("tempo_" + n, 0, n)
			bt.connect_node("bewegung", i, "tempo_" + n)
		else:
			bt.connect_node("bewegung", i, n)
	var bl := AnimationNodeBlend2.new()
	var ba := AnimationNodeAnimation.new()
	ba.animation = "block"
	bt.add_node("a_block", ba)
	_filter(bl, ap.get_animation("block"), false)
	bl.filter_enabled = true
	bt.add_node("block", bl)
	bt.connect_node("block", 0, "bewegung")
	bt.connect_node("block", 1, "a_block")
	var vorher := "block"
	for n in ["attack1", "attack2", "attack3", "blockhit", "hit"]:
		var an := AnimationNodeAnimation.new()
		an.animation = n
		bt.add_node("a_" + n, an)
		var os := AnimationNodeOneShot.new()
		os.fadein_time = 0.04
		os.fadeout_time = 0.14
		_filter(os, ap.get_animation(n), true)
		bt.add_node(n, os)
		bt.connect_node(n, 0, vorher)
		bt.connect_node(n, 1, "a_" + n)
		vorher = n
	# Besondere Attacke: ganzer Koerper
	for n in ["spezial", "sturz", "aufprall", "ult"]:
		var sa := AnimationNodeAnimation.new()
		sa.animation = n
		bt.add_node("a_" + n, sa)
		var so := AnimationNodeOneShot.new()
		so.fadein_time = 0.03 if n == "aufprall" else 0.07
		so.fadeout_time = 0.16
		bt.add_node(n, so)
		bt.connect_node(n, 0, vorher)
		bt.connect_node(n, 1, "a_" + n)
		vorher = n
	# Sturzhieb: gleiche Bewegung, aber der linke Arm behaelt den Schild
	for n in [["hsturz", "sturz", 0.05, 0.10], ["haufprall", "aufprall", 0.03, 0.22]]:
		var ha := AnimationNodeAnimation.new()
		ha.animation = n[1]
		bt.add_node("a_" + n[0], ha)
		bt.add_node(n[0] + "_tempo", AnimationNodeTimeScale.new())
		bt.connect_node(n[0] + "_tempo", 0, "a_" + n[0])
		var ho := AnimationNodeOneShot.new()
		ho.fadein_time = n[2]
		ho.fadeout_time = n[3]
		ho.filter_enabled = true
		var han := ap.get_animation(n[1])
		for t in han.get_track_count():
			var kn := String(han.track_get_path(t).get_concatenated_subnames())
			if not (kn == "schild" or kn in ["clavL", "upperarmL", "forearmL", "handL"]):
				ho.set_filter_path(han.track_get_path(t), true)
		bt.add_node(n[0], ho)
		bt.connect_node(n[0], 0, vorher)
		bt.connect_node(n[0], 1, n[0] + "_tempo")
		vorher = n[0]
	# Eingeklappte Fluegel liegen ueber allen anderen Bewegungen
	var fa := AnimationNodeAnimation.new()
	fa.animation = "fluegel"
	bt.add_node("a_fluegel", fa)
	bt.add_node("fluegel_zeit", AnimationNodeTimeSeek.new())
	bt.connect_node("fluegel_zeit", 0, "a_fluegel")
	var fb := AnimationNodeBlend2.new()
	fb.filter_enabled = true
	var fan := ap.get_animation("fluegel")
	for t in fan.get_track_count():
		if String(fan.track_get_path(t).get_concatenated_subnames()).begins_with("wing"):
			fb.set_filter_path(fan.track_get_path(t), true)
	bt.add_node("fluegel", fb)
	bt.connect_node("fluegel", 0, vorher)
	bt.connect_node("fluegel", 1, "fluegel_zeit")
	bt.connect_node("output", 0, "fluegel")
	baum = AnimationTree.new()
	baum.tree_root = bt
	modell.add_child(baum)
	baum.anim_player = baum.get_path_to(ap)
	baum.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	baum.active = true

func _filter(os: AnimationNode, an: Animation, merken: bool) -> void:
	# In Bewegung macht nur der Oberkoerper mit, die Beine laufen weiter.
	for t in an.get_track_count():
		var p := an.track_get_path(t)
		var knochen := String(p.get_concatenated_subnames())
		for o in OBERKOERPER:
			if knochen.begins_with(o):
				if o == "wing":
					if merken and not p in fluegel_spuren:
						fluegel_spuren.append(p)
					if not merken:
						continue
				os.set_filter_path(p, true)

func _einmal(n: String) -> void:
	var os: AnimationNode = baum.tree_root.get_node(n)
	# Hiebe am Boden macht der ganze Koerper mit, sonst wirken sie kraftlos
	os.filter_enabled = not boden if n.begins_with("attack") else (Vector2(velocity.x, velocity.z).length() > 0.6 or not boden)
	for p in fluegel_spuren: # im Flug schlagen die Fluegel weiter
		os.set_filter_path(p, not fliegt)
	baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _setze(z: String) -> void:
	if z != zustand:
		zustand = z
		baum.set("parameters/bewegung/transition_request", z)

# ---------------------------------------------------------------- Haare und Stoff
func _physik_knochen() -> void:
	var sim := SpringBoneSimulator3D.new()
	sim.name = "Physik"
	skelett.add_child(sim)
	traegheit = Node3D.new()
	traegheit.top_level = true
	traegheit.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(traegheit)
	var ketten: Array = []
	for b in skelett.get_bone_count():
		var n := skelett.get_bone_name(b)
		if (n.begins_with("haar") or n.begins_with("rock")) and n.ends_with("_0"):
			ketten.append(n.trim_suffix("_0"))
	sim.setting_count = ketten.size()
	for i in ketten.size():
		var k: String = ketten[i]
		var letzter := 0
		while skelett.find_bone("%s_%d" % [k, letzter + 1]) >= 0:
			letzter += 1
		sim.set_root_bone_name(i, k + "_0")
		sim.set_end_bone_name(i, "%s_%d" % [k, letzter])
		sim.set_extend_end_bone(i, true)
		sim.set_end_bone_length(i, 0.11)
		var haar := k.begins_with("haar")
		sim.set_stiffness(i, 1.1 if haar else 1.5)
		sim.set_drag(i, 0.30 if haar else 0.38)
		sim.set_gravity(i, 0.25 if haar else 0.35)
		sim.set_gravity_direction(i, Vector3.DOWN)
		sim.set_radius(i, 0.02)
		sim.set_enable_all_child_collisions(i, true)
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(traegheit))
		if not haar:
			rock_ketten.append(i)
			rock_faktor.append(0.4 if k in ["rock3", "rock9"] else 1.0)
	rock_sim = sim
	# Koerper als Kapseln, damit Haare und Rock nicht hindurchfallen
	_kapsel(sim, "chest", "neck", 0.105)
	_kapsel(sim, "spine", "chest", 0.10)
	_kapsel(sim, "thighR", "shinR", 0.075)
	_kapsel(sim, "thighL", "shinL", 0.075)
	_kapsel(sim, "shinR", "footR", 0.055)
	_kapsel(sim, "shinL", "footL", 0.055)

func _kapsel(sim: Node3D, von: String, bis: String, r: float) -> void:
	var a := skelett.find_bone(von)
	var ra := skelett.get_bone_global_rest(a)
	var ziel := ra.affine_inverse() * skelett.get_bone_global_rest(skelett.find_bone(bis)).origin
	var c := SpringBoneCollisionCapsule3D.new()
	c.radius = r
	c.height = ziel.length() + r
	sim.add_child(c)
	c.bone_name = von
	c.position_offset = ziel * 0.5
	c.rotation_offset = Quaternion(Vector3.UP, ziel.normalized())

# ---------------------------------------------------------------- Leuchtspur am Schwert
func _schwertspur() -> void:
	hand = skelett.find_bone("handR")
	var inv := skelett.get_bone_global_rest(hand).affine_inverse()
	klinge_a = inv * Vector3(-0.483, 0.105, 0.392) # nur die letzten 10 cm der Klinge
	klinge_0 = inv * Vector3(-0.335, 0.86, 0.185)
	klinge_b = inv * Vector3(-0.503, 0.012, 0.419)
	skelett.skeleton_updated.connect(_spur_messen)
	spur = MeshInstance3D.new()
	spur.top_level = true
	spur.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	spur.mesh = ImmediateMesh.new()
	spur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	// UV.x: 0 = altes Ende, 1 = an der Klinge.  UV.y: 0 = innen, 1 = Spitze
	float laengs = smoothstep(0.0, 1.0, UV.x);
	float quer = pow(smoothstep(0.0, 0.9, UV.y), 1.6) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	ALBEDO = mix(vec3(0.45, 0.68, 1.0), vec3(1.0), quer * laengs);
	ALPHA = laengs * laengs * quer * 0.85;
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	spur.material_override = m
	add_child(spur)

func _spur_messen() -> void:
	if angriff_zeit < hieb.von - 0.01 or angriff_zeit > hieb.bis + 0.03:
		return
	var g := skelett.global_transform * skelett.get_bone_global_pose(hand)
	var a := g * klinge_a
	var b := g * klinge_b
	if spur_punkte.is_empty() or b.distance_to(spur_punkte[-1][1]) > 0.02:
		spur_punkte.append([a, b, 1.0, g * klinge_0])

func _drehen_zu(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.normalized().slerp(b.normalized(), t) * lerpf(a.length(), b.length(), t)

func _spur_zeichnen(delta: float) -> void:
	for p in spur_punkte:
		p[2] -= delta / 0.075
	# Ein bereits unsichtbarer Punkt bleibt, damit das Ende weich auslaeuft
	while spur_punkte.size() > 1 and spur_punkte[1][2] <= 0.0:
		spur_punkte.pop_front()
	if spur_punkte.size() == 1 and spur_punkte[0][2] <= 0.0:
		spur_punkte.clear()
	spur.global_transform = Transform3D.IDENTITY
	var im: ImmediateMesh = spur.mesh
	im.clear_surfaces()
	var n := spur_punkte.size()
	if n < 3:
		return
	# Glatte Kurve durch alle Messpunkte, 8 Zwischenschritte je Abschnitt
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n - 1:
		var p1: Array = spur_punkte[i]
		var p2: Array = spur_punkte[i + 1]
		for k in (9 if i == n - 2 else 8):
			var t := k / 8.0
			var alter := clampf(lerpf(p1[2], p2[2], t), 0.0, 1.0)
			# Um den Griff herum drehen statt gerade verbinden, so bleibt der Bogen rund
			var griff: Vector3 = p1[3].lerp(p2[3], t)
			var innen := griff + _drehen_zu(p1[0] - p1[3], p2[0] - p2[3], t)
			var aussen := griff + _drehen_zu(p1[1] - p1[3], p2[1] - p2[3], t)
			# Nach hinten laeuft der Streifen spitz zu
			im.surface_set_uv(Vector2(alter, 0.0))
			im.surface_add_vertex(aussen.lerp(innen, alter * 0.22))
			im.surface_set_uv(Vector2(alter, 1.0))
			im.surface_add_vertex(aussen)
	im.surface_end()

# ---------------------------------------------------------------- Eingabe
func _unhandled_input(ev: InputEvent) -> void:
	if not steuerbar:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		kamera_yaw -= ev.relative.x * MAUS
		kamera_pitch = clampf(kamera_pitch - ev.relative.y * MAUS, -1.2, 0.9)
	elif ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					angreifen()
			MOUSE_BUTTON_WHEEL_UP:
				zoom = maxf(1.8, zoom - 0.3)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom = minf(7.0, zoom + 0.3)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.physical_keycode:
			KEY_E:
				besondere_attacke()
			KEY_Q:
				ulti()

## Taste E: Schild auf den Ruecken, Schwert beidhaendig, Vorstoss und Drehung
func besondere_attacke() -> void:
	if not lebt() or ult_zeit > 0.0 or spezial_zeit > 0.0 or hieb_sturz > 0.0 or spezial_pause > 0.0:
		return
	if angriff_zeit > 0.0:
		for k in [1, 2, 3]:
			baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	fliegt = false
	stoss = Vector3.ZERO
	spezial_zeit = 0.0001
	spezial_pause = SPEZIAL_ABKLINGZEIT
	TON.spiel("e_laden", -4.0, 1.0, 0.0)
	# Auch bei einem kleinen Huepfer gilt noch der Schutz vor dem Abgrund
	spezial_boden = boden or not strahl(global_position + Vector3.UP * 0.7, global_position + Vector3.DOWN * 2.5).is_empty()
	aufgespiesst.clear()
	getroffene.clear()
	gebremst = false
	# In der Luft geht es senkrecht nach unten. Liegt unten nur der Abgrund, zielt sie auf den naechsten Boden.
	sturz = false
	if not spezial_boden or (not boden and strahl(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 1.4).is_empty()):
		var unten := strahl(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 60.0)
		if unten and unten.position.y > -6.0:
			sturz = true
			sturz_ziel = unten.position
		else:
			var q := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + Vector3.DOWN * 2.0)
			var h := strahl(global_position + Vector3.UP * 0.9, q + Vector3.UP * 0.3)
			if h.is_empty() and q.distance_to(global_position) < 22.0:
				sturz = true
				sturz_ziel = q
	baum.set("parameters/%s/request" % ("sturz" if sturz else "spezial"), AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
func _spezial_ziel() -> Vector3:
	# Blickrichtung der Kamera, bei einem Gegner in der Naehe genau auf ihn zu
	var r := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var wert := 0.80
	var bestes := r
	for g in get_tree().get_nodes_in_group("gegner"):
		if not g.lebt():
			continue
		var d: Vector3 = g.global_position - global_position
		var f := Vector3(d.x, 0, d.z)
		if f.length() > 10.0 or f.length() < 0.3:
			continue
		var w := r.dot(f.normalized()) - f.length() * 0.01
		if w > wert:
			wert = w
			bestes = f.normalized()
			if absf(d.y) > 0.9:
				bestes = (f + Vector3.UP * clampf(d.y, -f.length() * 0.7, f.length() * 0.7)).normalized()
	return bestes

func dreh_fortschritt(t: float) -> float:
	var k := clampf((t - SPEZIAL.DREH) / (SPEZIAL.DREH_ENDE - SPEZIAL.DREH), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k) * 0.6 + k * 0.4

func _spezial_takt(delta: float) -> void:
	if sturz:
		_sturz_takt(delta)
		if not lebt():
			_spezial_ende()
		return
	var vorher_t := spezial_zeit
	spezial_zeit += delta
	var t := spezial_zeit
	if vorher_t < SPEZIAL.STOSS and t >= SPEZIAL.STOSS:
		TON.spiel("e_stoss", -1.0, 1.0, 0.03)
		TON.spiel("frau_e", -3.0, 1.0, 0.02)
	if t < 1.8:
		schutz = maxf(schutz, 0.15)
	if t < 0.68:
		spezial_richtung = _spezial_ziel()
	var flach := Vector3(spezial_richtung.x, 0, spezial_richtung.z).normalized()
	var winkel := atan2(flach.x, flach.z)
	var ruck := 0.0
	folge = 16.0
	if t < SPEZIAL.STOSS:
		modell.rotation.y = lerp_angle(modell.rotation.y, winkel, 1.0 - exp(-14.0 * delta))
		velocity = velocity.move_toward(Vector3.ZERO, 26.0 * delta)
	elif t < SPEZIAL.STOSS_ENDE and not gebremst:
		modell.rotation.y = winkel
		folge = 50.0
		var y_alt := velocity.y
		velocity = spezial_richtung * STOSS_TEMPO
		if spezial_richtung.y > 0.05:
			boden = false
			absprung = 0.1
		elif boden:
			velocity.y = y_alt
		ruck = 1.0
	else:
		velocity = velocity.move_toward(Vector3.ZERO, (190.0 if t < SPEZIAL.DREH else 30.0) * delta)
	if gebremst and t < SPEZIAL.DREH:
		velocity = Vector3.ZERO
	if t >= SPEZIAL.DREH:
		modell.rotation.y = winkel + TAU * dreh_fortschritt(t)
	# Vom Boden aus nie von allein in den Abgrund: vor der Kante anhalten
	if spezial_boden and t >= SPEZIAL.STOSS and velocity.length() > 0.1:
		var o := global_position + flach * 0.9 + Vector3.UP * 0.7
		if strahl(o, o + Vector3.DOWN * (8.0 if spezial_richtung.y > 0.05 else 3.2)).is_empty():
			gebremst = true
			velocity = Vector3(0, minf(velocity.y, 0.0), 0)
			ruck = 0.0
	if not boden:
		if t > 1.6:
			velocity.y -= schwerkraft * delta
		elif ruck == 0.0:
			velocity.y = move_toward(velocity.y, 0.0, 60.0 * delta)
	modell.rotation.x = lerpf(modell.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	var von := global_position
	laufen(delta)
	folge = 16.0
	_traegheit_folgen(global_position - von, false)
	if ruck > 0.0 and get_slide_collision_count() > 0 and get_slide_collision(0).get_normal().dot(spezial_richtung) < -0.7:
		gebremst = true

	# --- Aufspiessen: wer auf dem Weg steht, bleibt an der Klinge haengen
	if t >= SPEZIAL.STOSS and t < SPEZIAL.DREH:
		wucht = maxf(wucht, 0.8)
		if not gebremst or t < 0.955:
			_aufspiessen(von - flach * 0.3, spezial_richtung * 1.7, 1.25)
	# --- Drehung: alles im Umkreis
	if vorher_t < SPEZIAL.DREH and t >= SPEZIAL.DREH:
		wucht = 2.6
		halt(0.07, 0.3)
		TON.spiel("e_dreh", -2.0, 1.0, 0.03)
	if t >= SPEZIAL.DREH and t < SPEZIAL.DREH_ENDE + 0.05:
		var weit := TAU * dreh_fortschritt(t) + 0.5
		for g in get_tree().get_nodes_in_group("gegner"):
			if not g.lebt():
				continue
			var d: Vector3 = g.global_position - global_position
			var f := Vector3(d.x, 0, d.z)
			var hinter := fposmod(atan2(f.x, f.z) - winkel, TAU)
			if g in aufgespiesst:
				if dreh_fortschritt(t) > 0.35:
					g.toeten(modell.global_basis.z.rotated(Vector3.UP, 0.4 * aufgespiesst.find(g)), 7.5)
			elif f.length() < SPEZIAL.RADIUS + 0.7 and absf(d.y) < 2.4 and hinter < weit:
				g.toeten(f.normalized(), 6.5)
				wucht = maxf(wucht, 1.6)
		for x in get_tree().get_nodes_in_group("federn"):
			if x.global_position.distance_to(global_position + Vector3.UP) < SPEZIAL.RADIUS:
				x.weg()
	fuesse.soll = 1.0 if boden and (t < 0.66 or t > SPEZIAL.DREH_ENDE) else 0.0
	hand_neu.visible = t > 0.05 and t < 2.0
	hand_alt.visible = not hand_neu.visible
	if t >= SPEZIAL_DAUER or not lebt():
		_spezial_ende()

## In der Luft: senkrecht nach unten, Aufprall, dann die Drehung
func _sturz_takt(delta: float) -> void:
	if spezial_zeit < STURZ_AB:
		spezial_zeit += delta
		velocity = velocity.move_toward(Vector3.UP * 0.8, 24.0 * delta)
		spezial_richtung = Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
		if spezial_zeit >= STURZ_AB:
			spezial_zeit = SPEZIAL.STOSS + 0.001
			_sturz_zielen()
			sturz_weg = 0.0
			TON.spiel("e_stoss", -3.0, 1.0, 0.03)
			TON.spiel("frau_sturz", -3.0, 1.0, 0.02)
	else:
		# Der Effekt bleibt im Vorstoss stehen, bis der Boden da ist
		spezial_zeit = minf(spezial_zeit + delta, 0.95)
	schutz = maxf(schutz, 0.15)
	var winkel := atan2(spezial_richtung.x, spezial_richtung.z)
	modell.rotation.y = lerp_angle(modell.rotation.y, winkel, 1.0 - exp(-14.0 * delta))
	modell.rotation.x = lerpf(modell.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	fuesse.soll = 0.0
	hand_neu.visible = spezial_zeit > 0.05
	hand_alt.visible = not hand_neu.visible
	var von := global_position
	if spezial_zeit < SPEZIAL.STOSS:
		boden = false
		move_and_slide()
		_traegheit_folgen(global_position - von, false)
		return
	wucht = maxf(wucht, 0.9)
	var rest := sturz_ziel - global_position
	var schritt := minf(12.0 + sturz_weg * 6.0, STURZ_TEMPO) * delta
	velocity = rest.normalized() * STURZ_TEMPO
	global_position += rest.limit_length(schritt)
	sturz_weg += schritt
	_traegheit_folgen(global_position - von, false)
	_aufspiessen(von, Vector3.DOWN * 0.4, 1.7)
	if global_position.distance_to(sturz_ziel) < 0.02:
		_aufprall()

func _sturz_zielen() -> void:
	var h := strahl(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 60.0)
	if h and h.position.y > -6.0:
		sturz_ziel = h.position

func _aufprall() -> void:
	spezial_zeit = 0.96
	gebremst = true
	sturz = false
	spezial_boden = true
	boden = true
	boden_y = global_position.y
	velocity = Vector3.ZERO
	baum.set("parameters/aufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	baum.set("parameters/sturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	wucht = 3.6
	halt(0.09)
	effekt.aufprall(global_position)
	TON.spiel("e_aufprall", 0.0, 1.0, 0.03)
	for g in get_tree().get_nodes_in_group("gegner"):
		if g.lebt() and not g in aufgespiesst and g.global_position.distance_to(global_position) < 2.4:
			var r: Vector3 = g.global_position - global_position
			g.toeten(Vector3(r.x, 0, r.z).normalized(), 7.0)

func _aufspiessen(von: Vector3, nach: Vector3, weite: float) -> void:
	for g in get_tree().get_nodes_in_group("gegner"):
		if not g.lebt() or g in aufgespiesst:
			continue
		var m: Vector3 = g.global_position + Vector3.UP
		var n := Geometry3D.get_closest_point_to_segment(m, von + Vector3.UP, global_position + Vector3.UP + nach)
		if n.distance_to(m) < weite:
			if aufgespiesst.size() < 3:
				if g.aufspiessen(self, aufgespiesst.size()):
					aufgespiesst.append(g)
			else:
				g.toeten(Vector3(spezial_richtung.x, 0, spezial_richtung.z).normalized().rotated(Vector3.UP, randf_range(-0.9, 0.9)), 6.0)
			wucht = 2.0

func _spezial_ende() -> void:
	sturz = false
	spezial_zeit = 0.0
	Engine.time_scale = 1.0
	hand_neu.visible = false
	hand_alt.visible = true
	modell.rotation.y = wrapf(modell.rotation.y, -PI, PI)
	for g in aufgespiesst:
		if is_instance_valid(g) and g.lebt():
			g.toeten(modell.global_basis.z, 5.0)
	aufgespiesst.clear()

## Taste Q: Ult, laedt sich durch getoetete Gegner auf
func kill() -> void:
	if ult_zeit <= 0.0:
		if ult_ladung == ULT_KILLS - 1:
			TON.spiel("q_bereit", -5.0, 1.0, 0.0)
		ult_ladung = mini(ult_ladung + 1, ULT_KILLS)

func ulti() -> void:
	if not lebt() or not steuerbar or ult_zeit > 0.0 or spezial_zeit > 0.0 or hieb_sturz > 0.0 or ult_ladung < ULT_KILLS:
		return
	for k in [1, 2, 3]:
		baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	fliegt = false
	faellt = false
	stoss = Vector3.ZERO
	ult_ladung = 0
	ult_zeit = 0.0001
	ult_effekt.start()
	baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _ult_takt(delta: float) -> void:
	ult_zeit += delta
	var t := ult_zeit
	schutz = maxf(schutz, 0.25)
	block_kraft = 0.0
	baum.set("parameters/block/blend_amount", 0.0)
	velocity = velocity.move_toward(Vector3.ZERO, 40.0 * delta)
	folge = 16.0
	var von := global_position
	laufen(delta)
	_traegheit_folgen(global_position - von, false)
	# Sie schwebt waehrend der Ult ein Stueck ueber dem Boden
	modell.position.y = 0.6 * smoothstep(0.32, 1.0, t) * (1.0 - smoothstep(4.62, 5.12, t))
	modell.rotation.x = lerpf(modell.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	fuesse.soll = 1.0 if boden and (t < 0.28 or t > 5.2) else 0.0
	rock_hoch = lerpf(rock_hoch, 0.0, 1.0 - exp(-20.0 * delta))
	for i in rock_ketten:
		rock_sim.set_gravity(i, 0.35)
		rock_sim.set_gravity_direction(i, Vector3.DOWN)
	if t >= ULT.DAUER or not lebt():
		_ult_ende()

func _ult_ende() -> void:
	ult_zeit = 0.0
	Engine.time_scale = 1.0
	modell.position.y = 0.0
	ult_effekt.stopp()

func angreifen() -> void:
	if not lebt() or spezial_zeit > 0.0 or ult_zeit > 0.0 or hieb_sturz > 0.0:
		return
	if _sturzhieb_start():
		return
	if angriff_zeit > 0.0:
		vorgemerkt = angriff_zeit > 0.12
		return
	if Time.get_ticks_msec() - letzter_hieb > 900:
		naechster_angriff = 1
	hieb = HIEBE[naechster_angriff - 1]
	hieb_nr = naechster_angriff
	angriff_zeit = 0.0001
	aufgeschlagen = false
	hieb_ton = false
	spitze_alt = Vector3.ZERO
	spur_punkte.clear()
	getroffene.clear()
	vorgemerkt = false
	ziel_gegner = _naechster_gegner()
	_einmal("attack%d" % naechster_angriff)
	naechster_angriff = naechster_angriff % 3 + 1

# ---------------------------------------------------------------- Sturzhieb: Linksklick in der Luft
## Einfach mit dem Schwert nach unten, ohne Lichteffekte. Toetet nur, wen sie direkt trifft.
func _sturzhieb_start() -> bool:
	var p := global_position
	if boden or not strahl(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.45).is_empty():
		return false
	# Unter ihr muss fester Boden sein, sonst bleibt es beim normalen Hieb
	var unten := strahl(p + Vector3.UP * 0.5, p + Vector3.DOWN * 60.0)
	if unten.is_empty() or unten.position.y < -6.0:
		return false
	for k in [1, 2, 3]:
		baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	fliegt = false
	faellt = false
	stoss = Vector3.ZERO
	getroffene.clear()
	hieb_sturz = 0.0001
	hieb_unten = false
	hieb_weg = 0.0
	hieb_ziel = _sturzhieb_ziel()
	baum.set("parameters/hsturz_tempo/scale", 0.46 / HIEBSTURZ_AB)
	baum.set("parameters/hsturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	TON.spiel("schwung_schwer", -7.0, 0.95, 0.04)
	return true

## Kleine Zielhilfe: ein Gegner schraeg unter ihr, hoechstens 2,6 m daneben
func _sturzhieb_ziel() -> Node3D:
	var blick := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var bester: Node3D = null
	var wert := 2.6
	for g in get_tree().get_nodes_in_group("gegner"):
		var d: Vector3 = g.global_position - global_position
		var f := Vector3(d.x, 0, d.z)
		if not g.lebt() or d.y > 0.6 or f.length() > 2.6:
			continue
		var w := f.length() - 0.5 * blick.dot(f.normalized())
		if w < wert and _sturzhieb_frei(f):
			wert = w
			bester = g
	return bester

func _sturzhieb_frei(f: Vector3) -> bool:
	var o := global_position + Vector3.UP * 0.9
	if not strahl(o, o + f + f.normalized() * 0.35).is_empty():
		return false
	var h := strahl(o + f, o + f + Vector3.DOWN * 60.0)
	return not h.is_empty() and h.position.y > -6.0

func _sturzhieb_takt(delta: float) -> void:
	hieb_sturz += delta
	hoch_vorher = true # gehaltene Leertaste loest nach der Landung keinen Sprung aus
	schutz = maxf(schutz, 0.12)
	fuesse.soll = 0.0
	modell.rotation.x = lerpf(modell.rotation.x, 0.0, 1.0 - exp(-14.0 * delta))
	var von := global_position
	if hieb_unten:
		velocity = Vector3.ZERO
		laufen(delta)
		_traegheit_folgen(global_position - von, false)
		if hieb_sturz > 0.27:
			baum.set("parameters/haufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			fuesse.soll = 1.0
			letzter_hieb = Time.get_ticks_msec()
			hieb_sturz = 0.0
		return
	boden = false
	# Seitlich zum Gegner hin
	if is_instance_valid(hieb_ziel) and hieb_ziel.lebt():
		var f: Vector3 = hieb_ziel.global_position - global_position
		f.y = 0.0
		if f.length() > 0.05:
			modell.rotation.y = lerp_angle(modell.rotation.y, atan2(f.x, f.z), 1.0 - exp(-18.0 * delta))
			if _sturzhieb_frei(f):
				global_position += f.limit_length(15.0 * delta)
	if hieb_sturz < HIEBSTURZ_AB:
		velocity = velocity.move_toward(Vector3.UP * 0.6, 40.0 * delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_traegheit_folgen(global_position - von, false)
		return
	baum.set("parameters/hsturz_tempo/scale", 1.0)
	var schritt := minf(14.0 + hieb_weg * 6.0, 32.0) * delta
	var p := global_position
	var h := strahl(p + Vector3.UP * 0.7, p + Vector3.DOWN * (schritt + 0.02))
	global_position.y = h.position.y if h else p.y - schritt
	velocity = Vector3.DOWN * 20.0
	hieb_weg += schritt
	_traegheit_folgen(global_position - von, false)
	_sturzhieb_treffen(von)
	if h:
		_sturzhieb_aufprall()

## Nur wer wirklich in ihrer Bahn ist: Abstand zur Koerperachse unter 0,85 m
func _sturzhieb_treffen(von: Vector3) -> void:
	for g in get_tree().get_nodes_in_group("gegner"):
		if not g.lebt() or g in getroffene:
			continue
		var u: Vector3 = g.global_position + Vector3.UP * 0.3
		var n := Geometry3D.get_closest_points_between_segments(von + Vector3.UP * 1.3, global_position - Vector3.UP * 0.1, u, u + Vector3.UP * 1.3)
		if n[0].distance_to(n[1]) < 0.85:
			getroffene.append(g)
			var r: Vector3 = g.global_position - global_position
			r.y = 0.0
			TON.spiel("treffer_schwer", -2.0, 1.0, 0.07)
			g.toeten(r.normalized() if r.length() > 0.1 else modell.global_basis.z, 3.5)
			wucht = maxf(wucht, 1.8)

func _sturzhieb_aufprall() -> void:
	hieb_unten = true
	hieb_sturz = 0.0001
	boden = true
	boden_y = global_position.y
	velocity = Vector3.ZERO
	# Nur der Anfang der Bewegung: sie kniet, das Schwert steckt im Boden
	baum.set("parameters/haufprall_tempo/scale", 0.35)
	baum.set("parameters/haufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	baum.set("parameters/hsturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	wucht = maxf(wucht, 2.0)
	if not getroffene.is_empty():
		halt(0.06)
	TON.spiel("krach", -6.0)
	EFFEKTE.krater(get_parent(), global_position)

func _sturzhieb_ende() -> void:
	hieb_sturz = 0.0
	for n in ["hsturz", "haufprall"]:
		baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
## Kurzes Einfrieren im Moment des Treffers, das macht den Schlag schwer
func halt(sekunden: float, tempo := 0.05) -> void:
	Engine.time_scale = tempo
	halt_bis = Time.get_ticks_msec() + int(sekunden * 1000.0)
func _naechster_gegner() -> Node3D:
	# Hilft beim Zielen: der naechste Gegner ungefaehr in Blickrichtung
	var blick := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var bester: Node3D = null
	var wert := 3.4 if fliegt else 2.9
	for g in get_tree().get_nodes_in_group("gegner"):
		if not g.lebt():
			continue
		var d: Vector3 = g.global_position - global_position
		var w := d.length() - 0.7 * blick.dot(Vector3(d.x, 0, d.z).normalized())
		if absf(d.y) < 2.4 and w < wert:
			wert = w
			bester = g
	return bester

func _hieb_pruefen() -> void:
	# Trifft, wer der Klinge wirklich nahe kommt
	var g := skelett.global_transform * skelett.get_bone_global_pose(hand)
	var a := g * klinge_0
	var b := g * klinge_b
	var zug := (b - spitze_alt).normalized() if spitze_alt != Vector3.ZERO else modell.global_basis.z
	spitze_alt = b
	for f in get_tree().get_nodes_in_group("gegner"):
		if f in getroffene or not f.lebt():
			continue
		var u: Vector3 = f.global_position + Vector3.UP * 0.25
		var o: Vector3 = f.global_position + Vector3.UP * 1.65
		var n := Geometry3D.get_closest_points_between_segments(a, b, u, o)
		if n[0].distance_to(n[1]) < (0.80 if hieb_nr == 3 else 0.70):
			getroffene.append(f)
			TON.spiel("treffer_schwer" if hieb_nr == 3 else "treffer", -2.0 if hieb_nr == 3 else -4.0, 1.0, 0.07)
			f.getroffen(global_position, zug, n[1], hieb.schaden, hieb.kraft)
			wucht = 3.0 if hieb_nr == 3 else 2.0
			if getroffene.size() == 1:
				halt(0.10 if hieb_nr == 3 else 0.06)
	# Der dritte Hieb kracht auf den Boden
	if hieb_nr == 3 and boden and not aufgeschlagen and angriff_zeit > 0.42:
		aufgeschlagen = true
		wucht = maxf(wucht, 2.2)
		TON.spiel("krach", -10.0)
		var p := global_position + modell.global_basis.z * 1.45
		EFFEKTE.ring(get_parent(), p + Vector3.UP * 0.07, 2.4, Color(1.0, 0.86, 0.62), 0.38)
		EFFEKTE.stoss(get_parent(), p + Vector3.UP * 0.1, Color(0.42, 0.40, 0.36), 26, 4.0, 0.09, false)
		EFFEKTE.funken(get_parent(), p + Vector3.UP * 0.1, Vector3.UP, Color(1.0, 0.8, 0.45), 18, 6.0, 70.0)
# ---------------------------------------------------------------- Leben und Schild
func lebt() -> bool:
	return leben > 0

func heilen() -> bool:
	if not lebt() or leben >= MAX_LEBEN:
		return false
	leben += 1
	TON.spiel("herz", -3.0, 1.0, 0.0)
	return true

## Ein Gegner trifft. Antwort: "geblockt", "getroffen" oder "nichts"
func treffer(aus: Vector3, schaden := 10) -> String:
	if not lebt() or schutz > 0.0:
		return "nichts"
	var zu := aus - global_position
	zu.y = 0.0
	zu = zu.normalized()
	var vor := modell.global_basis.z
	vor.y = 0.0
	if blockt and block_kraft > 0.45 and vor.normalized().dot(zu) > 0.2:
		block_pause = BLOCK_ABKLINGZEIT
		blockt = false
		schutz = 0.35
		stoss = -zu * 2.6
		wucht = 1.3
		_einmal("blockhit")
		TON.spiel("block", -3.0)
		EFFEKTE.stoss(get_parent(), global_position + Vector3.UP * 1.15 + zu * 0.55, Color(1.0, 0.82, 0.4), 26, 5.0, 0.035)
		return "geblockt"
	leben = maxi(0, leben - schaden)
	schutz = 1.0
	stoss = -zu * 3.4
	wucht = 2.0
	verletzt.emit()
	if leben <= 0:
		_sterben()
	else:
		TON.spiel("treffer", -8.0, 0.85)
		TON.spiel("frau_schmerz", -6.0, 1.0, 0.04)
		if angriff_zeit <= 0.0:
			_einmal("hit")
	return "getroffen"

func _sterben() -> void:
	zeit_tot = 0.0
	angriff_zeit = 0.0
	if not abgestuerzt:
		TON.spiel("treffer", -7.0, 0.85)
	TON.spiel("frau_absturz" if abgestuerzt else "frau_tod", -5.0, 1.0, 0.0)
	blockt = false
	fliegt = false
	gestorben.emit()

func neu_anfangen() -> void:
	wippe.zuruecksetzen()
	leben = MAX_LEBEN
	schutz = 2.0
	block_pause = 0.0
	velocity = Vector3.ZERO
	fliegt = false
	flug_rest = FLUGZEIT
	flug_ruhe = 0.0
	abgestuerzt = false
	angriff_zeit = 0.0
	vorgemerkt = false
	stoss = Vector3.ZERO
	if spezial_zeit > 0.0:
		for n in ["spezial", "sturz", "aufprall"]:
			baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_spezial_ende()
	if hieb_sturz > 0.0:
		_sturzhieb_ende()
	if ult_zeit > 0.0:
		baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		_ult_ende()
	ult_ladung = 0
	ult_blitz = 0.0
	spezial_pause = 0.0
	faellt = false
	modell.rotation = Vector3.ZERO
	start(startpunkt)

## Fluegelschlag hoeren: immer wenn die Fluegelspitze nach unten schwingt
func _fluegel_ton(delta: float) -> void:
	if fluegel_knochen < 0:
		fluegel_knochen = skelett.find_bone("wingR2")
	var y := (skelett.get_bone_global_pose(fluegel_knochen) * Vector3(0, 0.35, 0)).y
	var v := (y - fluegel_y) / maxf(delta, 0.001)
	fluegel_y = y
	if v > 0.3:
		fluegel_oben = true
	elif v < -1.2 and fluegel_oben:
		fluegel_oben = false
		if fliegt or ult_zeit > 0.0:
			TON.spiel("fluegel", -9.0 if fliegt else -12.0, 1.0, 0.08)
	if flug_ruhe > 0.0 and falt_alt <= 0.0:
		TON.spiel("fluegel_falten", -12.0)
	elif falt_alt >= AUSKLAPPEN and flug_ruhe < AUSKLAPPEN:
		TON.spiel("fluegel", -12.0, 0.9)
	falt_alt = flug_ruhe

func _schritt_ton(weg: float, laenge: float, db: float) -> void:
	schritt_weg += weg
	if schritt_weg >= laenge:
		schritt_weg = fmod(schritt_weg, laenge)
		TON.spiel("schritt", db, 1.0, 0.08)
## Die Flugzeit laeuft nur in der Luft ab und fuellt sich beim Landen nicht auf.
## Ist sie leer, klappen die Fluegel ein und nach der Ruhezeit wieder aus.
func _fluegel(delta: float) -> void:
	if fliegt:
		flug_rest = maxf(0.0, flug_rest - delta)
		if flug_rest <= 0.0:
			fliegt = false
			flug_ruhe = FLUG_RUHE
	elif flug_ruhe > 0.0:
		flug_ruhe = maxf(0.0, flug_ruhe - delta)
		if flug_ruhe <= 0.0:
			flug_rest = FLUGZEIT
	if flug_ruhe > 0.0:
		var t := minf(FLUG_RUHE - flug_ruhe, EINKLAPPEN)
		if flug_ruhe < AUSKLAPPEN:
			t = EINKLAPPEN + AUSKLAPPEN - flug_ruhe
		baum.set("parameters/fluegel_zeit/seek_request", t)
	klappe = move_toward(klappe, 1.0 if flug_ruhe > 0.0 and ult_zeit <= 0.0 else 0.0, delta * 6.0)
	baum.set("parameters/fluegel/blend_amount", klappe)

func _taste(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

# ---------------------------------------------------------------- Bewegung
func _physics_process(delta: float) -> void:
	schutz = maxf(0.0, schutz - delta)
	block_pause = maxf(0.0, block_pause - delta)
	if angriff_zeit > 0.0:
		angriff_zeit += delta
		if not hieb_ton and angriff_zeit > hieb.von - 0.08:
			hieb_ton = true
			TON.spiel("schwung_schwer" if hieb_nr == 3 else "schwung", -8.0, 1.0, 0.04)
			# Sie ruft nur ab und zu, nie zweimal direkt hintereinander: sonst wird es eintoenig
			if not gerufen and randf() < (0.75 if hieb_nr == 3 else 0.35):
				gerufen = true
				TON.spiel("frau_schwer" if hieb_nr == 3 else "frau_hieb", -9.0, 1.0, 0.03)
			else:
				gerufen = false
		if angriff_zeit > (hieb.weiter if vorgemerkt else hieb.dauer):
			angriff_zeit = 0.0
			letzter_hieb = Time.get_ticks_msec()
			if vorgemerkt:
				angreifen()
	var ein := Vector3(_taste(KEY_D) - _taste(KEY_A), 0, _taste(KEY_S) - _taste(KEY_W)).limit_length(1.0)
	if not lebt() or not steuerbar:
		ein = Vector3.ZERO
	if not lebt():
		zeit_tot += delta
	_fluegel(delta)
	_fluegel_ton(delta)
	spezial_pause = maxf(0.0, spezial_pause - delta)
	if ult_zeit > 0.0:
		_ult_takt(delta)
		_grenzen()
		return
	if hieb_sturz > 0.0 and lebt():
		block_kraft = 0.0
		baum.set("parameters/block/blend_amount", 0.0)
		_sturzhieb_takt(delta)
		_grenzen()
		return
	if spezial_zeit > 0.0:
		block_kraft = 0.0
		baum.set("parameters/block/blend_amount", 0.0)
		_spezial_takt(delta)
		_grenzen()
		return
	var richtung := ein.rotated(Vector3.UP, kamera_yaw)
	var hoch := lebt() and steuerbar and Input.is_physical_key_pressed(KEY_SPACE)
	blockt = lebt() and steuerbar and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and block_pause <= 0.0 and angriff_zeit <= 0.0 \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	block_kraft = move_toward(block_kraft, 1.0 if blockt else 0.0, delta * (9.0 if blockt else 6.0))
	baum.set("parameters/block/blend_amount", smoothstep(0.0, 1.0, block_kraft))

	# --- Tempo
	var rennt := Input.is_physical_key_pressed(KEY_SHIFT)
	var tempo := RENNEN if rennt else GEHEN
	if fliegt:
		tempo = FLUG_SCHNELL if rennt else FLUG
	if blockt:
		tempo = minf(tempo, 2.6 if fliegt else GEHEN)
	var ziel := richtung * tempo
	var flach := Vector3(velocity.x, 0, velocity.z)
	var schlaegt_zu: bool = angriff_zeit > hieb.schritt.x and angriff_zeit < hieb.schritt.y
	var zum_gegner := Vector3.ZERO
	if angriff_zeit > 0.0 and is_instance_valid(ziel_gegner) and ziel_gegner.lebt():
		zum_gegner = ziel_gegner.global_position - global_position
	if schlaegt_zu:
		var fl := Vector3(zum_gegner.x, 0, zum_gegner.z)
		var r := fl.normalized() if zum_gegner != Vector3.ZERO else modell.global_basis.z
		if fl.length() > 1.2 or zum_gegner == Vector3.ZERO:
			# Ausfallschritt, aber nie ueber eine Kante
			ziel = r * float(hieb.tempo) * (0.8 if zum_gegner == Vector3.ZERO else 1.0)
			var o := global_position + r * 0.8 + Vector3.UP * 0.7
			if boden and strahl(o, o + Vector3.DOWN * 2.5).is_empty():
				ziel = Vector3.ZERO
		else:
			ziel = Vector3.ZERO
	elif angriff_zeit > 0.0 and boden:
		ziel *= 0.25 if angriff_zeit < hieb.weiter else 0.6
	flach = flach.move_toward(ziel, ((70.0 if schlaegt_zu or angriff_zeit > 0.0 else 18.0) if boden else (11.0 if fliegt else 6.0)) * delta)
	if stoss.length() > 0.05:
		flach = stoss
		stoss = stoss.move_toward(Vector3.ZERO, 14.0 * delta)
	velocity.x = flach.x
	velocity.z = flach.z

	# --- Springen, Fliegen, Fallen
	if boden:
		fliegt = false
		faellt = false
		if hoch and not hoch_vorher:
			velocity.y = SPRUNG
			boden = false
			absprung = 0.12
	elif fliegt:
		var steig := STEIGEN
		if schlaegt_zu and zum_gegner != Vector3.ZERO:
			steig = clampf(zum_gegner.y * 5.0, -4.0, 4.0)
		velocity.y = move_toward(velocity.y, steig, (13.0 if velocity.y > 0.0 else 32.0) * delta)
		velocity.y = minf(velocity.y, (DECKE - global_position.y) * 3.0)
		if not hoch:
			# Losgelassen: sofort fallen
			fliegt = false
			faellt = true
			velocity.y = minf(velocity.y, -1.5)
	else:
		velocity.y -= schwerkraft * (1.9 if faellt else 1.0) * delta
		if hoch and velocity.y < 2.6 and flug_ruhe <= 0.0:
			fliegt = true
	hoch_vorher = hoch
	# Unsichtbare Grenze rund um die Karte
	for a in [0, 2]:
		if global_position[a] < FELD_MIN[a]:
			velocity[a] = maxf(velocity[a], 0.0)
		elif global_position[a] > FELD_MAX[a]:
			velocity[a] = minf(velocity[a], 0.0)

	# --- Blickrichtung (das Modell schaut nach +Z)
	var blick := richtung
	if zum_gegner != Vector3.ZERO:
		blick = zum_gegner
	elif blockt:
		blick = Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	if Vector2(blick.x, blick.z).length() > 0.1 and lebt():
		modell.rotation.y = lerp_angle(modell.rotation.y, atan2(blick.x, blick.z), 1.0 - exp(-(16.0 if zum_gegner != Vector3.ZERO else 12.0) * delta))
	var neig := clampf(flach.length() / FLUG_SCHNELL, 0.0, 1.0) * 0.38 if fliegt else 0.0
	modell.rotation.x = lerpf(modell.rotation.x, neig, 1.0 - exp(-6.0 * delta))

	var vorher := global_position
	var in_luft := not boden
	var fall := velocity.y
	laufen(delta)
	if in_luft and boden and fall < -2.5 and lebt():
		TON.spiel("landung", clampf(-22.0 - fall, -17.0, -7.0))
	_traegheit_folgen(global_position - vorher, false)
	if angriff_zeit > hieb.von and angriff_zeit < hieb.bis:
		_hieb_pruefen()
	_grenzen()

	# --- Passende Bewegung waehlen
	var v := Vector2(velocity.x, velocity.z).length()
	fuesse.soll = 1.0 if boden and lebt() else 0.0
	if not lebt():
		_setze("death" if boden else "air")
	elif fliegt:
		_setze("fly")
		baum.set("parameters/tempo_fly/scale", 1.25 if velocity.y > 1.0 else 1.0)
	elif not boden:
		luft_zeit += delta
		if luft_zeit > 0.06:
			_setze("air")
	elif v < 0.25 or (ein.length() < 0.1 and angriff_zeit > 0.0):
		_setze("idle")
	elif v < 2.4:
		_setze("walk")
		_schritt_ton(v * delta, 0.57, -24.0)
		var rueck := -1.0 if Vector3(velocity.x, 0, velocity.z).dot(modell.global_basis.z) < -0.2 * v else 1.0
		baum.set("parameters/tempo_walk/scale", rueck * clampf(v / 1.133, 0.6, 1.7))
	else:
		_setze("run")
		_schritt_ton(v * delta, 1.08, -20.0)
		baum.set("parameters/tempo_run/scale", clampf(v / 3.61, 0.75, 1.4))
	if boden or fliegt:
		luft_zeit = 0.0
	# --- Rock: fliegt bei Hieben und im Fall etwas hoch
	var hoch_ziel := 0.0
	if angriff_zeit > 0.0:
		hoch_ziel = 1.0
	elif not boden and not fliegt and velocity.y < -1.0 and lebt():
		hoch_ziel = 1.0
	rock_hoch = lerpf(rock_hoch, hoch_ziel, 1.0 - exp(-(12.0 if hoch_ziel > rock_hoch else 26.0) * delta))
	if rock_sim:
		for j in rock_ketten.size():
			var h := rock_hoch * rock_faktor[j]
			rock_sim.set_gravity(rock_ketten[j], lerpf(0.35, 3.4, h))
			rock_sim.set_gravity_direction(rock_ketten[j], Vector3(0, lerpf(-1.0, 0.5, h), 0))

func _grenzen() -> void:
	if global_position.y < -7.0 and lebt():
		# Abgrund: alle Leben weg
		abgestuerzt = true
		leben = 0
		verletzt.emit()
		_sterben()
	if global_position.y < -60.0:
		velocity = Vector3.ZERO
		global_position.y = -60.0

func _versetzen(p: Vector3) -> void:
	var weg := p - global_position
	global_position = p
	kamera_y = p.y
	boden = false
	reset_physics_interpolation()
	_traegheit_folgen(weg, true)

## Haare und Rock spueren nur einen Teil der Bewegung, sonst peitschen sie beim Springen
func _traegheit_folgen(weg: Vector3, ganz: bool) -> void:
	if traegheit:
		traegheit.global_position += weg if ganz else weg * (Vector3(0.88, 0.95, 0.88) if spezial_zeit > 0.0 else Vector3(0.55, 0.86, 0.55))

func _process(delta: float) -> void:
	if halt_bis > 0 and Time.get_ticks_msec() >= halt_bis:
		halt_bis = 0
		Engine.time_scale = 1.0
	var p := get_global_transform_interpolated().origin
	kamera_y = lerpf(kamera_y, p.y, 1.0 - exp(-(16.0 if fliegt else 11.0) * delta))
	# Beim Sturz in den Abgrund bleibt die Kamera oben und schaut hinterher
	if not abgestuerzt:
		arm.global_position = Vector3(p.x, kamera_y + 1.45 + modell.position.y * 0.7, p.z)
	else:
		kamera_pitch = lerpf(kamera_pitch, -1.1, 1.0 - exp(-2.5 * delta))
	# Kurzer Kamerastoss im Moment des Treffers
	wucht = maxf(0.0, wucht - delta * 6.0)
	arm.rotation = Vector3(kamera_pitch - 0.012 * wucht * wucht, kamera_yaw, 0.008 * wucht * wucht)
	# Bei der Ult geht die Kamera zurueck, damit man den ganzen Kreis sieht
	var in_ult := ult_zeit > 0.25 and ult_zeit < 5.4
	# Bei der Verwandlung und beim Anlegen der Ruestung geht sie nah heran
	var nah := (ult_zeit > 0.7 and ult_zeit < 1.9) or ult_zeit > 4.55
	arm.spring_length = lerpf(arm.spring_length, zoom + ((-0.5 if nah else 2.8) if in_ult else (0.9 if fliegt else 0.0)), 1.0 - exp(-(3.0 if ult_zeit > 0.0 else 5.0) * delta))
	var im_stoss := spezial_zeit > SPEZIAL.STOSS and spezial_zeit < SPEZIAL.STOSS_ENDE
	kamera.fov = lerpf(kamera.fov, 84.0 if im_stoss else (56.0 if nah else 76.0) if in_ult else (58.0 if spezial_zeit > 0.25 and spezial_zeit < SPEZIAL.STOSS else 65.0), 1.0 - exp(-(16.0 if im_stoss else 7.0) * delta))
	# Steht die Kamera wegen einer Wand zu nah, wird die Figur kurz ausgeblendet
	modell.visible = arm.get_hit_length() > 0.75
	_spur_zeichnen(delta)
