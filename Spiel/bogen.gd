extends Node3D
## Bogen der Bogenschuetzinnen (PLAN_BOGEN.md 4.1): Linksklick halten = spannen, loslassen = Schuss,
## Rechtsklick = genau zielen. Die Arme greifen per Zwei-Knochen-IK an Bogen und Sehne, der Oberkoerper neigt sich mit
## (blick.gd). Hat das Modell keinen eigenen Bogen (Platzhalter-Figuren), entsteht hier ein einfacher Bogen.
## Eigener Bogen (Knochen bogen, bogen_o1/o2, bogen_u1/u2): er wird beim Zielen quer zur Schussrichtung gedreht und biegt
## sich beim Spannen. Die Sehne entsteht hier aus zwei Staeben (Kerben aus der Modell-Sehne), den Pfeil zeigt pfeil_hand.
## Pfeile fliegen mit pfeil.gd. Trefferzeichen und Spannung liest hud.gd.

const PFEIL := preload("res://pfeil.gd")
const EFFEKTE := preload("res://effekte.gd")
const TON := preload("res://ton.gd")
const SPANN_ZEIT := 0.6 # so lange bis voll gespannt
const MIN_ZEIT := 0.15 # kuerzer geht kein Schuss los (Klicken: der Pfeil fliegt nach 0,15 s)
const NACHLEGEN := 0.25 # nach dem Schuss entsteht ein neuer Pfeil in der Hand
const TEMPO := Vector2(30.0, 55.0) # m/s: kurz gespannt, voll gespannt
const SCHADEN := Vector2(4, 10) # Koerper
const KOPF := Vector2(10, 25) # Kopftreffer
const X_SCHADEN := {"eis": 20, "feuer": 15}
const OBEN := 0.66 # halbe Bogenlaenge
const STAND := 0.17 # Abstand Griff-Sehne im Ruhezustand
const HAND := 0.075 # vom Handgelenk bis zur Mitte der Faust

var s: Node3D # die Figur (spielerin.gd)
var spann := 0.0 # 0 locker, 1 voll
var haelt := false # Linksklick gehalten (Puppe: ihre Entscheidung)
var los_gewollt := false # losgelassen, bevor MIN_ZEIT erreicht war: Schuss folgt gleich
var spann_zeit := 0.0
var zielt := false # Rechtsklick
var halt := 0.0 # 0..1: Arme in Schusshaltung (weich)
var nachlegen := 0.0
var x_pfeil := "" # X: der naechste Pfeil ist ein Eis- bzw. Feuerpfeil
var treffer_zeit := -10.0 # HUD: wann zuletzt getroffen (Sekunden, Time)
var treffer_kopf := false
var ziel := Vector3.ZERO # worauf gerade gezielt wird (Welt)
var ziel_von_aussen := false # Puppe/Netz: ziel kommt von aussen
var richtung := Vector3.FORWARD # Schussrichtung (aus der Brust)
var maus_pruefen := true # aus: Tests steuern spannen() und zielt selbst
var ult := false # Goldpfeil (bogen_ult.gd): Spannung und Schuss steuert die Ult, Linksklick spannt nicht
var ult_halt := false # Goldpfeil: Bogen in Schusshaltung, auch ohne Pfeil auf der Sehne

var ik: TwoBoneIK3D
var ziel_l: Node3D
var ziel_r: Node3D
var pol_l: Node3D
var pol_r: Node3D
var halter: Node3D # der Bogen (eigener aus dem Modell oder der Platzhalter)
var eigener := false
var sehne_o: MeshInstance3D
var sehne_u: MeshInstance3D
var ohr_o: MeshInstance3D # Recurve: Stueck der Sehne, das auf dem Ohr des Wurfarms liegt (Kerbe bis Knie)
var ohr_u: MeshInstance3D
var pfeil_hand: MeshInstance3D
var k_schulter_l := -1
var k_schulter_r := -1
var k_hand_l := -1
var k_hand_r := -1
var k_kopf := -1
var k_brust := -1
var pfeil_netz: Mesh
var x_netze := {}
var arm_l := -1.0 # linker Arm von der Schulter bis zur Faustmitte (m), beim ersten Takt aus dem Skelett
var mess := {} # Tests: anker, griff (Soll) und hl, hr (Faustmitten nach der IK)
# Eigener Bogen aus dem Modell
var k_bogen := -1
var k_o1 := -1
var k_o2 := -1
var k_u1 := -1
var k_u2 := -1
var kerbe_o := Vector3.ZERO # obere Kerbe im Raum von bogen_o2 (bzw. bogen)
var kerbe_u := Vector3.ZERO
var sehne_ruhe := Vector3.ZERO # Sehnenmitte in Ruhe im Raum von bogen
var ohren := false # Recurve (Frostschuetzin): die Sehne liegt an den Enden auf den Ohren und laeuft erst ab dem Knie gerade
var knie_o := Vector3.ZERO # oberes Knie im Raum von bogen_o2 (bzw. bogen)
var knie_u := Vector3.ZERO
var stand := STAND # Abstand Griff-Sehne in Ruhe
var vorn_lokal := Vector3.BACK # Schussrichtung im Raum von bogen (von der Sehne weg)
var hand_r: Node3D # offene rechte Hand (Modell)
var zug_r: Node3D # rechte Zugfaust (Modell), sichtbar solange sie die Sehne haelt
const BIEGEN := Vector2(0.10, 0.08) # so weit (rad) biegen sich die Wurfarme bei vollem Auszug (innen, aussen)
var flug_k := 0.0 # eigener Bogen: im Flug senkrecht in der ausgestreckten Hand (0..1, weich)

class Takt extends SkeletonModifier3D:
	var b: Node
	var nach := false
	func _process_modification_with_delta(delta: float) -> void:
		if b:
			if nach:
				b.nach_ik()
			else:
				b.vor_ik(delta)

func einrichten(figur: Node3D) -> void:
	s = figur
	var sk: Skeleton3D = s.skelett
	k_schulter_l = sk.find_bone("upperarmL")
	k_schulter_r = sk.find_bone("upperarmR")
	k_hand_l = sk.find_bone("handL")
	k_hand_r = sk.find_bone("handR")
	k_kopf = sk.find_bone("head")
	k_brust = sk.find_bone("chest")
	var d: Dictionary = s.FIGUREN[s.art]
	pfeil_netz = PFEIL.netz(d.get("pfeil_schaft", Color(0.9, 0.9, 0.92)), d.get("pfeil_feder", Color(0.4, 0.6, 1.0)))
	x_netze = {"eis": PFEIL.netz(Color(0.72, 0.92, 1.0), Color(0.85, 0.97, 1.0), 2.2, Color(0.35, 0.80, 1.0)),
		"feuer": PFEIL.netz(Color(0.30, 0.09, 0.04), Color(1.0, 0.45, 0.10), 2.6, Color(1.0, 0.35, 0.06))}
	# Ziele fuer die Arme
	for n in ["ziel_l", "ziel_r", "pol_l", "pol_r"]:
		var k := Node3D.new()
		k.top_level = true
		k.name = n
		add_child(k)
		set(n, k)
	var vor := Takt.new()
	vor.b = self
	sk.add_child(vor)
	ik = TwoBoneIK3D.new()
	sk.add_child(ik)
	ik.setting_count = 2
	for i in 2:
		var seite := "L" if i == 0 else "R"
		ik.set_root_bone_name(i, "upperarm" + seite)
		ik.set_middle_bone_name(i, "forearm" + seite)
		ik.set_end_bone_name(i, "hand" + seite)
		ik.set_target_node(i, ik.get_path_to(ziel_l if i == 0 else ziel_r))
		ik.set_pole_node(i, ik.get_path_to(pol_l if i == 0 else pol_r))
	ik.influence = 0.0
	var nach := Takt.new()
	nach.b = self
	nach.nach = true
	sk.add_child(nach)
	# Bogen: eigener aus dem Modell (Knoten "Bogen") oder ein einfacher Platzhalter
	var eig := s.modell.find_child("Bogen", true, false) as Node3D
	if eig:
		halter = eig
		eigener = true
		_eigener_bogen(sk)
	else:
		halter = _platzhalter(d)
		s.modell.add_child(halter)
		halter.top_level = true
	sehne_o = _stab(d.get("sehne", Color(0.92, 0.92, 0.95)))
	sehne_u = _stab(d.get("sehne", Color(0.92, 0.92, 0.95)))
	if ohren:
		ohr_o = _stab(d.get("sehne", Color(0.92, 0.92, 0.95)))
		ohr_u = _stab(d.get("sehne", Color(0.92, 0.92, 0.95)))
		for x in [ohr_o, ohr_u]:
			x.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	pfeil_hand = MeshInstance3D.new()
	pfeil_hand.mesh = pfeil_netz
	pfeil_hand.top_level = true
	pfeil_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pfeil_hand.visible = false
	s.modell.add_child(pfeil_hand)
	for x in [sehne_o, sehne_u, pfeil_hand]:
		x.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	halter.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## Eigener Bogen: Kerben aus der Modell-Sehne (oberste und unterste Punkte), Sehnenmitte am Knochen "sehne".
## Modell-Sehne und Modell-Pfeil werden ausgeblendet (die Staebe und pfeil_hand ersetzen sie).
func _eigener_bogen(sk: Skeleton3D) -> void:
	k_bogen = sk.find_bone("bogen")
	k_o1 = sk.find_bone("bogen_o1")
	k_o2 = sk.find_bone("bogen_o2")
	k_u1 = sk.find_bone("bogen_u1")
	k_u2 = sk.find_bone("bogen_u2")
	hand_r = s.modell.find_child("HandR", true, false) as Node3D
	zug_r = s.modell.find_child("ZugR", true, false) as Node3D
	if zug_r:
		zug_r.visible = false
	var mp := s.modell.find_child("Pfeil", true, false) as Node3D
	if mp:
		mp.visible = false
	var sn := s.modell.find_child("Sehne", true, false) as MeshInstance3D
	if k_bogen < 0 or sn == null:
		return
	sn.visible = false
	var rb := sk.get_bone_global_rest(k_bogen)
	var zu := rb.affine_inverse()
	var punkte: PackedVector3Array = sn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var y_max := -INF
	var y_min := INF
	for p in punkte:
		var l := zu * (sn.transform * p)
		y_max = maxf(y_max, l.y)
		y_min = minf(y_min, l.y)
	var oben := Vector3.ZERO
	var unten := Vector3.ZERO
	var n_o := 0
	var n_u := 0
	for p in punkte:
		var w := sn.transform * p
		var l := zu * w
		if l.y > y_max - 0.004:
			oben += w
			n_o += 1
		elif l.y < y_min + 0.004:
			unten += w
			n_u += 1
	oben /= maxf(n_o, 1)
	unten /= maxf(n_u, 1)
	kerbe_o = (sk.get_bone_global_rest(k_o2).affine_inverse() if k_o2 >= 0 else zu) * oben
	kerbe_u = (sk.get_bone_global_rest(k_u2).affine_inverse() if k_u2 >= 0 else zu) * unten
	var ks := sk.find_bone("sehne")
	sehne_ruhe = zu * (sk.get_bone_global_rest(ks).origin if ks >= 0 else (oben + unten) * 0.5)
	stand = sehne_ruhe.length()
	vorn_lokal = Vector3(-sehne_ruhe.x, 0.0, -sehne_ruhe.z).normalized()
	# Recurve: Knie = aeusserste Punkte der Modell-Sehne, die noch auf der Geraden durch die Sehnenmitte liegen. Beim geraden
	# Bogen (Flammenschuetzin) sind das die Kerben selbst, dann gibt es keine Ohren und die Sehne laeuft von Kerbe zu Kerbe.
	var ko := oben
	var ku := unten
	var yo := -INF
	var yu := INF
	for p in punkte:
		var w := sn.transform * p
		var l := zu * w
		if Vector2(l.x - sehne_ruhe.x, l.z - sehne_ruhe.z).length() < 0.003:
			if l.y > yo:
				yo = l.y
				ko = w
			if l.y < yu:
				yu = l.y
				ku = w
	ko = Vector3(sk.get_bone_global_rest(k_bogen) * Vector3(sehne_ruhe.x, (zu * ko).y, sehne_ruhe.z)) # genau auf der Geraden
	ku = Vector3(sk.get_bone_global_rest(k_bogen) * Vector3(sehne_ruhe.x, (zu * ku).y, sehne_ruhe.z))
	ohren = (zu * ko).distance_to(zu * oben) > 0.02 and (zu * ku).distance_to(zu * unten) > 0.02
	if ohren:
		knie_o = (sk.get_bone_global_rest(k_o2).affine_inverse() if k_o2 >= 0 else zu) * ko
		knie_u = (sk.get_bone_global_rest(k_u2).affine_inverse() if k_u2 >= 0 else zu) * ku
	mess.bogen = {"kerbe_o": zu * oben, "kerbe_u": zu * unten, "sehne": sehne_ruhe, "stand": stand, "ohren": ohren, "knie_o": zu * ko, "knie_u": zu * ku}

## Eigener Bogen in der Hand: beim Zielen quer zur Schussrichtung (Basis b wie beim Platzhalter: y oben, z zum Ziel),
## Wurfarme biegen sich mit der Spannung. Antwort: Lage des Knochens bogen in der Welt.
func _eigener_halten(sk: Skeleton3D, b: Basis, k: float) -> Transform3D:
	var jetzt := sk.get_bone_global_pose(k_bogen)
	var kf := flug_k * (1.0 - k)
	if k > 0.001 or kf > 0.001:
		var lokal := Basis(Vector3.UP.cross(vorn_lokal), Vector3.UP, vorn_lokal).transposed() # Bogenrahmen im Knochen
		var zu := sk.global_basis.orthonormalized().inverse()
		var q := jetzt.basis.orthonormalized().get_rotation_quaternion()
		if kf > 0.001:
			# im Flug: senkrecht, Bogen nach vorn (die Flug-Animationen halten ihn sonst quer)
			var vor: Vector3 = s.modell.global_basis.z
			vor = Vector3(vor.x, 0.0, vor.z).normalized() if Vector2(vor.x, vor.z).length() > 0.05 else Vector3.FORWARD
			var bf := Basis(Vector3.UP.cross(vor).normalized(), Vector3.UP, vor)
			q = q.slerp((zu * (bf * lokal)).orthonormalized().get_rotation_quaternion(), kf)
		if k > 0.001:
			q = q.slerp((zu * (b * lokal)).orthonormalized().get_rotation_quaternion(), k) # so soll der Knochen beim Zielen stehen
		sk.set_bone_global_pose(k_bogen, Transform3D(Basis(q), jetzt.origin))
	var biege := spann * k if (haelt or los_gewollt or spann > 0.0) else 0.0
	if biege > 0.001:
		var achse := vorn_lokal.cross(Vector3.UP).normalized() # im Raum von bogen: oben wandert zur Sehne
		for paar in [[k_o1, k_o2, 1.0], [k_u1, k_u2, -1.0]]:
			var a: int = paar[0]
			var c: int = paar[1]
			var v: float = paar[2]
			if a < 0:
				continue
			sk.set_bone_pose_rotation(a, (Quaternion(achse, v * BIEGEN.x * biege) * sk.get_bone_pose_rotation(a)).normalized())
			if c >= 0:
				var ac := (sk.get_bone_pose_rotation(a).inverse() * achse).normalized()
				sk.set_bone_pose_rotation(c, (Quaternion(ac, v * BIEGEN.y * biege) * sk.get_bone_pose_rotation(c)).normalized())
	return sk.global_transform * sk.get_bone_global_pose(k_bogen)

func _stab(f: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0016
	c.bottom_radius = 0.0016
	c.height = 1.0
	c.radial_segments = 5
	c.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = f
	mat.roughness = 0.6
	c.material = mat
	m.mesh = c
	m.top_level = true
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.modell.add_child(m)
	return m

## Einfacher Bogen: zwei gebogene, flache Wurfarme, Griff in der Mitte. Lokal: +Y oben, +Z zum Ziel, Sehne bei -Z.
func _platzhalter(d: Dictionary) -> MeshInstance3D:
	var holz: Color = d.get("bogen_farbe", Color(0.92, 0.91, 0.87))
	var zier: Color = d.get("bogen_zier", Color(0.85, 0.66, 0.28))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 28
	var ring := 8
	var punkte: Array = []
	for i in n + 1:
		var y := lerpf(-OBEN, OBEN, float(i) / n)
		var u := absf(y) / OBEN
		var z := -STAND * u * u + 0.035 * smoothstep(0.82, 1.0, u)
		punkte.append(Vector3(0, y, z))
	for i in n:
		var a: Vector3 = punkte[i]
		var b: Vector3 = punkte[i + 1]
		var ua := absf(a.y) / OBEN
		var ub := absf(b.y) / OBEN
		var griff_a := ua < 0.11
		var griff_b := ub < 0.11
		var ba := lerpf(0.016, 0.008, ua) * (1.35 if griff_a else 1.0)
		var bb := lerpf(0.016, 0.008, ub) * (1.35 if griff_b else 1.0)
		var da := lerpf(0.011, 0.006, ua) * (1.5 if griff_a else 1.0)
		var db := lerpf(0.011, 0.006, ub) * (1.5 if griff_b else 1.0)
		var fa: Color = zier if griff_a or ua > 0.93 else holz
		var fb: Color = zier if griff_b or ub > 0.93 else holz
		for j in ring:
			var w0 := TAU * j / ring
			var w1 := TAU * (j + 1) / ring
			var q := [[a, w0, ba, da, fa], [a, w1, ba, da, fa], [b, w1, bb, db, fb], [a, w0, ba, da, fa], [b, w1, bb, db, fb], [b, w0, bb, db, fb]]
			for e in q:
				var p: Vector3 = e[0]
				var w: float = e[1]
				var off := Vector3(cos(w) * e[2], 0.0, sin(w) * e[3])
				st.set_color(e[4])
				st.set_normal(Vector3(cos(w), 0.0, sin(w)))
				st.add_vertex(p + off)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.35
	m.metallic = 0.15
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.name = "BogenPlatzhalter"
	return mi

# ---------------------------------------------------------------- Steuerung
## Linksklick gedrueckt / losgelassen (spielerin.gd, auch die Puppe)
func spannen(an: bool) -> void:
	if ult:
		return # Goldpfeil: Linksklick schiesst ihn (bogen_ult.klick)
	if an:
		haelt = true
		los_gewollt = false
	elif haelt:
		haelt = false
		if spann_zeit >= MIN_ZEIT:
			_schuss()
		elif spann_zeit > 0.0:
			los_gewollt = true

## Darf sie gerade spannen?
func _frei() -> bool:
	return s.lebt() and (s.ult_zeit <= 0.0 or ult) and s.dash_zeit <= 0.0 and not s.im_finisher and not s.eingefroren()

## Je Physik-Takt (spielerin.gd)
func takt(delta: float) -> void:
	if not s.puppe and not s.netz and maus_pruefen:
		zielt = s.steuerbar and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if haelt and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			spannen(false) # Loslassen ausserhalb des Fensters verpasst
	nachlegen = maxf(0.0, nachlegen - delta)
	flug_k = move_toward(flug_k, 1.0 if s.fliegt else 0.0, delta * 3.0)
	if s.netz:
		pass # spann, haelt und zielt kommen aus dem Netz (netz_zustand), Schuesse als Ereignis (netz_schuss)
	elif ult:
		pass # Goldpfeil: bogen_ult.gd setzt haelt und spann und schiesst selbst
	elif not _frei():
		if spann > 0.0 or haelt:
			spann = 0.0
			spann_zeit = 0.0
			haelt = false
			los_gewollt = false
		zielt = zielt and s.lebt() and not s.im_finisher
	elif (haelt or los_gewollt) and nachlegen <= 0.0:
		if spann_zeit <= 0.0:
			# neuer Pfeil aus Licht in der Hand
			EFFEKTE.stoss(s.get_parent(), pfeil_hand.global_position if pfeil_hand.visible else s.global_position + Vector3.UP * 1.35, _farbe(), 10, 1.6, 0.02)
			_ton("bogen_spannen", -15.0, 1.0)
		spann_zeit += delta
		spann = minf(1.0, spann_zeit / SPANN_ZEIT)
		if los_gewollt and spann_zeit >= MIN_ZEIT:
			los_gewollt = false
			_schuss()
	var soll := 1.0 if (zielt or haelt or los_gewollt or spann > 0.0 or (ult and ult_halt)) and _frei() else 0.0
	halt = move_toward(halt, soll, delta * (8.0 if soll > 0.0 else 3.5))
	if not ziel_von_aussen:
		ziel = _kamera_ziel()
	s.blick.ziel_staerke = halt
	s.blick.vorgabe = asin(clampf(richtung.y, -1.0, 1.0)) if halt > 0.0 else INF
	s.blick.dreh_staerke = halt # Schultern seitlich, Kopf zum Ziel
	s.blick.ziel_richtung = richtung

## Spannt sie gerade (Linksklick gehalten oder ein Pfeil liegt auf der Sehne)?
func spannt() -> bool:
	return haelt or los_gewollt or spann > 0.0

## Spannen ohne Schuss abbrechen (Uebungsgegner ohne freie Sicht)
func abbrechen() -> void:
	haelt = false
	los_gewollt = false
	spann = 0.0
	spann_zeit = 0.0

## Netz-Gegnerin: Zustand aus sync.gd
func netz_zustand(sp: bool, zi: bool, k: float, z: Vector3) -> void:
	haelt = sp
	zielt = zi
	spann = k
	ziel = z
	ziel_von_aussen = true

## Bremst das Spannen/Zielen die Bewegung?
func bremst() -> bool:
	return halt > 0.3

## Schaut sie zum Ziel (seitlich, die linke Schulter vorn)?
func richtet() -> bool:
	return halt > 0.05

## Blickrichtung des Modells beim Zielen: um 40 Grad nach rechts gedreht, damit die linke Schulter zum Ziel zeigt
func blick_richtung() -> Vector3:
	var d := ziel - s.global_position
	d.y = 0.0
	if d.length() < 0.1:
		d = Vector3(-sin(s.kamera_yaw), 0.0, -cos(s.kamera_yaw))
	return d.normalized().rotated(Vector3.UP, -0.70 * smoothstep(0.0, 1.0, halt))

## Worauf die Bildmitte zeigt: Karte oder Kaempferin (ohne sie selbst)
func _kamera_ziel() -> Vector3:
	var ks: Array = s.kamera_strahl() # beim Goldpfeil ohne den seitlichen Kameraschwenk
	var kp: Vector3 = ks[0]
	var kv: Vector3 = ks[1]
	var q := PhysicsRayQueryParameters3D.create(kp + kv * 0.4, kp + kv * 140.0, 1 | 2)
	q.exclude = [s.get_rid()]
	var h := s.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if h else kp + kv * 140.0

func _farbe() -> Color:
	if x_pfeil != "":
		return PFEIL.FARBEN[x_pfeil]
	return s.FIGUREN[s.art].get("effekt", Color(0.6, 0.85, 1.0))

func _ton(n: String, db: float, hoehe := 1.0) -> void:
	if s.puppe or s.netz:
		TON.ort(n, s.global_position + Vector3.UP * 1.3, db, hoehe, 0.05)
	else:
		TON.spiel(n, db, hoehe, 0.05)

## Taste X: der naechste Pfeil wird zum Eis- bzw. Feuerpfeil
func x_laden(art: String) -> void:
	x_pfeil = art
	pfeil_hand.mesh = x_netze.get(art, pfeil_netz)
	EFFEKTE.stoss(s.get_parent(), s.global_position + Vector3.UP * 1.3, PFEIL.FARBEN[art], 28, 3.0, 0.04)

func _schuss() -> void:
	# Staerke: 0 beim kurzen Klick (MIN_ZEIT), 1 voll gespannt (SPANN_ZEIT)
	var k := clampf((spann_zeit - MIN_ZEIT) / (SPANN_ZEIT - MIN_ZEIT), 0.0, 1.0)
	var start := pfeil_hand.global_position if pfeil_hand.visible else _sehne_jetzt() + richtung * PFEIL.LAENGE
	var d := ziel - start
	if d.length() < 1.5 or d.normalized().dot(richtung) < 0.3:
		d = richtung
	d = d.normalized()
	var art := x_pfeil
	var sk := int(round(lerpf(SCHADEN.x, SCHADEN.y, pow(k, 1.5))))
	var kk := int(round(lerpf(KOPF.x, KOPF.y, pow(k, 1.5))))
	if art != "":
		sk = X_SCHADEN[art]
		kk = sk
	var p := PFEIL.new()
	s.get_parent().add_child(p)
	p.orbs = s.get_parent().get_node_or_null("Orbs")
	p.getroffen_cb = getroffen
	var tempo := lerpf(TEMPO.x, TEMPO.y, k) * (1.1 if art != "" else 1.0)
	p.starten(s, start, d * tempo, art, sk, kk, true, x_netze[art] if art != "" else pfeil_netz)
	s.melde_schuss(start, d * tempo, art)
	_ton("bogen_schuss", -8.0 + 4.0 * k, 1.1 - 0.12 * k)
	if art != "":
		_ton("e_laden", -10.0, 1.6)
		x_pfeil = ""
		pfeil_hand.mesh = pfeil_netz
	spann = 0.0
	spann_zeit = 0.0
	nachlegen = NACHLEGEN

## Pfeil der Netz-Gegnerin nur zum Ansehen (kein Schaden)
func netz_schuss(start: Vector3, geschw: Vector3, art: String) -> void:
	var p := PFEIL.new()
	s.get_parent().add_child(p)
	p.starten(s, start, geschw, art, 0, 0, false, x_netze[art] if x_netze.has(art) else pfeil_netz)
	_ton("bogen_schuss", -5.0, 1.0)
	nachlegen = NACHLEGEN
	if art != "":
		x_pfeil = ""
		pfeil_hand.mesh = pfeil_netz

## Ein eigener Pfeil hat getroffen (pfeil.gd)
func getroffen(kopf: bool, schaden: int, laden: bool) -> void:
	treffer_zeit = Time.get_ticks_msec() * 0.001
	treffer_kopf = kopf
	if not s.puppe and not s.netz:
		TON.spiel("pfeil_kopf" if kopf else "pfeil_koerper", -7.0 if kopf else -13.0, 1.1 if kopf else 1.0, 0.04)
	if laden:
		s._x_laden(schaden)

func zuruecksetzen() -> void:
	spann = 0.0
	spann_zeit = 0.0
	haelt = false
	los_gewollt = false
	zielt = false
	halt = 0.0
	nachlegen = 0.0
	x_pfeil = ""
	pfeil_hand.mesh = pfeil_netz

# ---------------------------------------------------------------- Haltung (laeuft im Skelett, vor und nach der IK)
func _welt(k: int) -> Vector3:
	var sk: Skeleton3D = s.skelett
	return sk.global_transform * sk.get_bone_global_pose(k).origin

func _rechts() -> Vector3:
	return -s.modell.global_basis.x.normalized()

## Sehne an der rechten Hand (beim Spannen) bzw. Ruhelage am Bogen
var _sehne := Vector3.ZERO
func _sehne_jetzt() -> Vector3:
	return _sehne

## Laenge des linken Arms (Oberarm + Unterarm + Hand bis zur Faustmitte) in Metern
func _arm_laenge() -> float:
	var sk: Skeleton3D = s.skelett
	var fl := sk.find_bone("forearmL")
	if fl < 0 or k_hand_l < 0:
		return 0.6
	var g := sk.global_basis
	var a := sk.get_bone_global_rest(k_schulter_l).origin
	var m := sk.get_bone_global_rest(fl).origin
	var e := sk.get_bone_global_rest(k_hand_l).origin
	return (g * (m - a)).length() + (g * (e - m)).length() + HAND

func vor_ik(_delta: float) -> void:
	if k_schulter_l < 0 or k_kopf < 0:
		return
	if arm_l < 0.0:
		arm_l = _arm_laenge()
	var brust := _welt(k_brust if k_brust >= 0 else k_kopf)
	var d := ziel - brust
	richtung = d.normalized() if d.length() > 0.5 else s.modell.global_basis.z.normalized()
	var schulter := _welt(k_schulter_l)
	var kopf := _welt(k_kopf)
	var oben := Vector3.UP
	var rz := richtung.cross(oben) # rechts von der Schussrichtung
	rz = rz.normalized() if rz.length() > 0.05 else _rechts()
	# Ankerpunkt rechts unter dem Kinn. Der Pfeil liegt auf der Linie vom Anker zum Ziel. Die Bogenhand sitzt dort,
	# wo der fast gestreckte linke Arm diese Linie erreicht; so lang ist auch der volle Auszug.
	var anker := kopf + richtung * 0.07 + rz * 0.05 - oben * 0.04
	var a := anker - schulter
	var ad := a.dot(richtung)
	var reich := arm_l * 0.96
	var w := ad * ad - a.length_squared() + reich * reich
	var auszug := clampf(-ad + sqrt(maxf(w, 0.0)), 0.35, 0.85)
	var griff := anker + richtung * auszug
	var spannweg := lerpf(stand + 0.04, auszug, smoothstep(0.0, 1.0, spann))
	var sehne_soll := griff - richtung * spannweg
	# Die IK setzt das Handgelenk, Griff und Sehne liegen etwa 7 cm weiter an den Fingern
	ziel_l.global_position = griff - richtung * HAND
	ziel_r.global_position = sehne_soll - richtung * HAND
	# Ellbogen: Bogenarm nach unten aussen, Zugarm hinten auf Schulterhoehe
	pol_l.global_position = schulter - oben * 0.35 - rz * 0.20 + richtung * 0.2
	pol_r.global_position = _welt(k_schulter_r) - richtung * 0.5 + rz * 0.15 + oben * 0.08
	ik.influence = smoothstep(0.0, 1.0, halt)
	mess.anker = anker
	mess.griff = griff

## Hand nach der IK um das Handgelenk drehen, bis sie (Handgelenk -> Finger) in Richtung dir zeigt
static func _hand_ausrichten(sk: Skeleton3D, k: int, dir: Vector3, staerke: float) -> void:
	if staerke <= 0.001:
		return
	var welt := sk.global_basis.orthonormalized()
	var y := (welt * sk.get_bone_global_pose(k).basis).y.normalized()
	var w := y.angle_to(dir)
	var achse := y.cross(dir)
	if w < 0.01 or achse.length() < 0.0001:
		return
	var eltern := sk.get_bone_parent(k)
	var eb: Basis = welt * (sk.get_bone_global_pose(eltern).basis if eltern >= 0 else Basis.IDENTITY)
	var a := (eb.orthonormalized().inverse() * achse.normalized()).normalized()
	sk.set_bone_pose_rotation(k, (Quaternion(a, w * staerke) * sk.get_bone_pose_rotation(k)).normalized())

func nach_ik() -> void:
	var sk: Skeleton3D = s.skelett
	if _geist_wunsch:
		_geist_festhalten(sk)
	if k_hand_l < 0 or k_hand_r < 0:
		return
	# Faeuste in Schussrichtung: so liegen Griff und Sehne genau auf der Pfeillinie
	var ka := smoothstep(0.0, 1.0, halt)
	_hand_ausrichten(sk, k_hand_l, richtung, ka)
	_hand_ausrichten(sk, k_hand_r, richtung, ka)
	if k_kopf >= 0:
		mess.kopf_z = (sk.global_basis * sk.get_bone_global_pose(k_kopf).basis).z
	var gl := sk.global_transform * sk.get_bone_global_pose(k_hand_l)
	var gr := sk.global_transform * sk.get_bone_global_pose(k_hand_r)
	var hl := gl * Vector3(0, HAND, 0) # Mitte der Faust (Knochen zeigen zu den Fingern)
	var hr := gr * Vector3(0, HAND, 0)
	mess.hl = hl
	mess.hr = hr
	var k := smoothstep(0.0, 1.0, halt)
	# Haltung des Bogens: in Ruhe senkrecht in der Hand, beim Zielen quer zur Schussrichtung
	var vor_ruhe: Vector3 = s.modell.global_basis.z.normalized()
	var oben_ruhe := Vector3.UP.rotated(s.modell.global_basis.x.normalized(), -0.25)
	var b_ruhe := Basis(oben_ruhe.cross(vor_ruhe).normalized(), oben_ruhe, vor_ruhe).orthonormalized()
	var oben_ziel := (Vector3.UP - richtung * richtung.dot(Vector3.UP)).normalized()
	var b_ziel := Basis(oben_ziel.cross(richtung).normalized(), oben_ziel, richtung).orthonormalized()
	var b := Basis(b_ruhe.get_rotation_quaternion().slerp(b_ziel.get_rotation_quaternion(), k))
	var griff := hl + b.y * 0.01
	var spitze_o: Vector3
	var spitze_u: Vector3
	var knie_ow := Vector3.ZERO # Recurve: ab hier laeuft die Sehne gerade
	var knie_uw := Vector3.ZERO
	var ruhe: Vector3
	if eigener and k_bogen >= 0:
		# eigener Bogen: Griff, Kerben und Sehnenmitte kommen aus seinen Knochen
		var bt := _eigener_halten(sk, b_ziel, k)
		griff = bt.origin
		spitze_o = sk.global_transform * sk.get_bone_global_pose(k_o2 if k_o2 >= 0 else k_bogen) * kerbe_o
		spitze_u = sk.global_transform * sk.get_bone_global_pose(k_u2 if k_u2 >= 0 else k_bogen) * kerbe_u
		if ohren:
			# Recurve: das Stueck auf dem Ohr bleibt am Wurfarm, gerade laeuft die Sehne erst ab dem Knie
			knie_ow = sk.global_transform * sk.get_bone_global_pose(k_o2 if k_o2 >= 0 else k_bogen) * knie_o
			knie_uw = sk.global_transform * sk.get_bone_global_pose(k_u2 if k_u2 >= 0 else k_bogen) * knie_u
			_linie(ohr_o, spitze_o, knie_ow)
			_linie(ohr_u, spitze_u, knie_uw)
			mess.knie = [knie_ow, knie_uw]
		ruhe = bt * sehne_ruhe
		mess.bogen_vorn = (bt.basis.orthonormalized() * vorn_lokal).normalized()
		mess.bogen_oben = bt.basis.orthonormalized().y.normalized()
		mess.spitzen = [spitze_o, spitze_u, griff]
	else:
		if not eigener:
			var sz := 1.0 + 0.25 * spann * k
			halter.global_transform = Transform3D(b * Basis.from_scale(Vector3(1.0, 1.0 - 0.04 * spann * k, sz)), griff)
		var gt := Transform3D(b, griff)
		spitze_o = gt * Vector3(0, OBEN * (1.0 - 0.05 * spann * k), -STAND * (1.0 + 0.25 * spann * k) + 0.035)
		spitze_u = gt * Vector3(0, -OBEN * (1.0 - 0.05 * spann * k), -STAND * (1.0 + 0.25 * spann * k) + 0.035)
		ruhe = gt * Vector3(0, 0, -STAND + 0.02)
	var zug := k * smoothstep(0.0, 0.12, spann) if (haelt or los_gewollt or spann > 0.0) else 0.0
	if zug_r:
		# Modell: Zugfaust, solange sie die Sehne haelt, sonst die offene Hand
		var halten := zug > 0.05 or (ult and ult_halt and (haelt or spann > 0.0))
		zug_r.visible = halten
		if hand_r:
			hand_r.visible = not halten
	_sehne = ruhe.lerp(hr, zug)
	_linie(sehne_o, knie_ow if ohren else spitze_o, _sehne)
	_linie(sehne_u, knie_uw if ohren else spitze_u, _sehne)
	var zeigen := (haelt or los_gewollt or spann > 0.0) and nachlegen <= 0.0 and _frei()
	pfeil_hand.visible = zeigen
	if zeigen:
		var dr := (griff + b.z * 0.02 - _sehne)
		var dir := dr.normalized() if dr.length() > 0.05 else richtung
		pfeil_hand.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD), _sehne + dir * PFEIL.LAENGE)

func _linie(m: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		m.visible = false
		return
	m.visible = true
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	m.global_transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)

# ---------------------------------------------------------------- Dash (E): Nachbilder
## Durchscheinende Kopie der Figur in ihrer Farbe, die schnell verblasst
## Nur Skelett und sichtbare Koerpernetze, in der fertigen Haltung (mit Haar- und Rockphysik): nach_ik haelt sie fest,
## danach entsteht die Kopie. Effekte, Lichter und Partikel an den Knochen kommen nicht mit.
func nachbild() -> void:
	_geist_wunsch = true
	geister.x += 1

var _geist_wunsch := false
var geister := Vector3i.ZERO # Tests: angefordert, festgehalten, gebaut

func _geist_festhalten(sk: Skeleton3D) -> void:
	_geist_wunsch = false
	geister.y += 1
	var posen: Array[Transform3D] = []
	posen.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		posen[i] = sk.get_bone_pose(i)
	_nachbild_bauen.call_deferred(sk.global_transform, posen)

func _nachbild_bauen(t: Transform3D, posen: Array[Transform3D]) -> void:
	if not is_instance_valid(s) or not s.is_inside_tree():
		return
	var alt: Skeleton3D = s.skelett
	geister.z += 1
	var kopie := Node3D.new()
	kopie.name = "Nachbild"
	s.get_parent().add_child(kopie)
	kopie.global_transform = t
	var sk := Skeleton3D.new()
	var n := mini(alt.get_bone_count(), posen.size())
	for i in n:
		sk.add_bone(alt.get_bone_name(i))
	for i in n:
		sk.set_bone_parent(i, alt.get_bone_parent(i))
		sk.set_bone_rest(i, alt.get_bone_rest(i))
		sk.set_bone_pose(i, posen[i])
	kopie.add_child(sk)
	var mat := ShaderMaterial.new()
	mat.shader = _geist_shader()
	mat.set_shader_parameter("farbe", _farbe())
	for x in alt.get_children():
		var m := x as MeshInstance3D
		if m == null or not m.visible or not (m.mesh is ArrayMesh):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m.mesh
		mi.skin = m.skin
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
	var tw := kopie.create_tween()
	tw.tween_method(func(w: float): mat.set_shader_parameter("staerke", w), 1.0, 0.0, 0.38)
	tw.tween_callback(kopie.queue_free)

static var _geist: Shader
static func _geist_shader() -> Shader:
	if _geist == null:
		_geist = Shader.new()
		_geist.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec4 farbe : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float staerke = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = farbe.rgb * (0.18 + 1.5 * f) * staerke;
}"""
	return _geist