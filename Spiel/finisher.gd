extends Node3D
## Finisher: Wer durch einen Schwerthieb faellt (treffer(..., hieb = true)), faellt nicht um. Die Siegerin tritt vor sie,
## schlitzt mit zwei Hieben die Kleidung auf (die Teile fallen zu Boden und bleiben liegen), darunter erscheint der
## Ult-Koerper (genau wie in der Ult: Huelle und Schild weg, UltKoerper/UltRest sichtbar). Danach faehrt die Kamera
## einmal um die Besiegte herum und kehrt zur Spielerin zurueck.
## Liegt als "Finisher" unter Main. Laeuft rein lokal und auf beiden Seiten gleich: Im Online-Duell meldet das Opfer
## "tod" mit finisher = true (spielerin.gd _sterben), die andere Seite startet die Szene beim Ereignis (netz_ereignis).
## Waehrend der Szene gehoeren beide Figuren der Regie (spielerin.gd im_finisher: keine Steuerung, kein Netz-Zustand,
## keine Treffer). Der Host verschiebt Rundenmeldung und naechste Runde um DAUER (sync.gd _runde_ende).
## neu_anfangen() der Figur ruft aufraeumen(): Kleidung wieder an, liegende Teile weg.
## Kleidung in Stuecken: Die Huelle wird im aktuellen Pose-Zustand eingefroren (bake_mesh_from_current_skeleton_pose)
## und mehrfach gezeichnet; ein Zusatz zum Ruestungs-Shader der Ult (ult.gd RUESTUNG) laesst je Stueck nur seinen
## Bereich stehen (Schnitt schraeg durch die Taille, dann links/rechts und vorn/hinten). Kopf, Haende und Schwert gehoeren
## nie zu einem Stueck (die zeigt UltRest). Jedes Stueck ist ein RigidBody3D (Ebene 4, nur Karte und andere Stuecke).

const TON := preload("res://ton.gd")
const EFFEKTE := preload("res://effekte.gd")
const FARBE := preload("res://farbe.gd")
const ULT := preload("res://ult.gd")

const DAUER := 4.6 # ganze Szene (sync.gd und main.gd warten so lange)
const ANKUNFT := 0.55 # so lange gleitet die Siegerin an ihren Platz
const HIEB1 := 0.55 # erster Hieb (attack1), trifft bei SCHNITT1: obere Haelfte faellt
const HIEB2 := 1.01 # zweiter Hieb (attack2), trifft bei SCHNITT2: untere Haelfte faellt
const SCHNITT1 := HIEB1 + 0.29
const SCHNITT2 := HIEB2 + 0.25
const FAHRT := 1.55 # Kamera faehrt ab hier einmal um sie herum
const FAHRT_ENDE := 4.5
const ABSTAND := 1.3 # Siegerin steht so weit vor ihr (Schwertspitze erreicht sie gerade)
const KAMERA_ABSTAND := 2.5
const HAND := 0.10 # um die Haende bleibt alles am Koerper (Handschuhe aus UltRest)
const KLINGE := 0.07
const STUECK_EBENE := 8 # Kollisionsebene 4

var laeuft := false
var siegerin: Node = null
var opfer: Node = null
var zeit := 0.0
var kamera: Camera3D
var _kam_von := Transform3D() # Kamera beim Start (weicher Uebergang)
var _seite := 1.0
var _fahrt := {} # Startwerte der Kreisfahrt
var _sieg_von := Vector3.ZERO
var _sieg_ziel := Vector3.ZERO
var _opfer_von := Vector3.ZERO
var _opfer_ziel := Vector3.ZERO
var _hieb := 0 # laufender Hieb der Siegerin (1, 2)
var _schnitt := 0 # wie viele Schnitte schon getroffen haben
var _live: Array = [] # Shader-Kopien auf der Huelle (bleibt unten stehen bis zum zweiten Schnitt)
var _glut := 0.0
var _glut_teile := 0.0
var _teil_mats: Array = []
var _gold := Color(1.0, 0.72, 0.30)
var _lage := {}
var akten := {} # instance_id -> {figur, teile: [], umgezogen: bool}
static var _shader_lager := {}
# Haare (und Fluegel der Ritterin) stecken im selben Netz wie die Ruestung: je Figur einmal (im Hintergrund) aus den Knochengewichten bestimmt,
# welche Punkte zu den Haaren gehoeren. Als Vertex-Farbe (Alpha 0 = Haar) im eingefrorenen Netz, die Stuecke lassen sie weg.
static var _haar_lager := {} # art -> Array[PackedColorArray] je Flaeche
var _haar_aufgabe := -1
var _haar_art := ""
var _haar_ergebnis: Array = []

# ---------------------------------------------------------------- Start und Ende
## Opfer wurde durch einen Schwerthieb besiegt. Antwort: laeuft der Finisher? (sonst normaler Tod)
func starten(o: Node) -> bool:
	if laeuft or not is_instance_valid(o) or o.abgestuerzt:
		return false
	var s := _siegerin_zu(o)
	if s == null:
		return false
	# Unter ihr muss Boden sein (in der Luft wird sie auf den Boden gesetzt, ueber dem Abgrund gibt es keinen Finisher)
	var h: Dictionary = o.strahl(o.global_position + Vector3.UP * 0.6, o.global_position + Vector3.DOWN * 8.0)
	if h.is_empty() or h.position.y < -6.0 or h.normal.y < 0.6:
		return false
	laeuft = true
	siegerin = s
	opfer = o
	zeit = 0.0
	_hieb = 0
	_schnitt = 0
	_live.clear()
	_teil_mats.clear()
	_glut = 0.0
	_glut_teile = 0.0
	for f in [s, o]:
		f.finisher_bereit()
		_einschalten(f, false)
	_opfer_von = o.global_position
	_opfer_ziel = h.position
	_sieg_von = s.global_position
	_sieg_ziel = _platz(o, s)
	FARBE.violett = s.violett
	_gold = FARBE.c(Color(1.0, 0.72, 0.30))
	FARBE.violett = o.violett
	if not akten.has(o.get_instance_id()):
		akten[o.get_instance_id()] = {"figur": o, "teile": [], "umgezogen": false}
	o._einmal("hit")
	_haare_vorbereiten(o)
	# Eigene Kamera auf beiden Seiten
	var alt := get_viewport().get_camera_3d()
	_kam_von = alt.global_transform if alt else Transform3D(Basis(), _opfer_ziel + Vector3(0, 1.6, 3))
	kamera = Camera3D.new()
	kamera.fov = 52.0
	kamera.near = 0.05
	kamera.far = 1500.0
	kamera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(kamera)
	kamera.global_transform = _kam_von
	kamera.make_current()
	# Seitenansicht auf der Seite, auf der die alte Kamera stand
	var quer := _quer()
	_seite = 1.0 if quer.dot(_kam_von.origin - (_opfer_ziel + _sieg_ziel) * 0.5) >= 0.0 else -1.0
	# Ist dort eine Wand im Weg, die andere Seite nehmen
	var m := (_opfer_ziel + _sieg_ziel) * 0.5 + Vector3.UP * 1.1
	if _frei_weit(m, m + quer * _seite * 3.1 + Vector3.UP * 0.45) < 2.6 and _frei_weit(m, m - quer * _seite * 3.1 + Vector3.UP * 0.45) > _frei_weit(m, m + quer * _seite * 3.1 + Vector3.UP * 0.45):
		_seite = -_seite
	_fahrt.clear()
	TON.spiel("q_laden", -11.0, 0.75, 0.0)
	return true

## Die andere Kaempferin (lebend, nah): Spielerin, Netz-Gegnerin oder Uebungspuppe
func _siegerin_zu(o: Node) -> Node:
	var beste: Node = null
	var weit := 14.0
	for c in get_parent().get_children():
		if c == o or not c.has_method("finisher_bereit") or not c.lebt() or c.im_finisher:
			continue
		var d: float = c.global_position.distance_to(o.global_position)
		if d < weit:
			weit = d
			beste = c
	return beste

## Platz der Siegerin: ABSTAND vor dem Opfer, moeglichst von ihrer Seite aus, mit Boden und ohne Wand dazwischen
func _platz(o: Node, s: Node) -> Vector3:
	var r: Vector3 = s.global_position - o.global_position
	r.y = 0.0
	if r.length() < 0.05:
		r = o.modell.global_basis.z
		r.y = 0.0
	r = r.normalized()
	var mitte := _opfer_ziel + Vector3.UP * 1.0
	for w in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, PI]:
		var p := _opfer_ziel + r.rotated(Vector3.UP, w) * ABSTAND
		if not o.strahl(mitte, p + Vector3.UP * 1.0).is_empty():
			continue
		var h: Dictionary = o.strahl(p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.5)
		if not h.is_empty() and h.normal.y > 0.6 and absf(h.position.y - _opfer_ziel.y) < 0.7:
			return h.position
	return _opfer_ziel + r * ABSTAND

func _quer() -> Vector3:
	var d := _opfer_ziel - _sieg_ziel
	d.y = 0.0
	if d.length() < 0.01:
		d = Vector3.FORWARD
	return d.normalized().cross(Vector3.UP)

## Szene vorbei oder abgebrochen: Figuren freigeben, Kamera zurueck zur Spielerin
func _ende() -> void:
	if not laeuft:
		return
	laeuft = false
	for f in [siegerin, opfer]:
		if is_instance_valid(f):
			f.im_finisher = false
			f.angriff_zeit = 0.0
			_einschalten(f, true)
	var s := get_parent().get_node_or_null("Spielerin")
	if is_instance_valid(kamera):
		if kamera.current and s and is_instance_valid(s.kamera):
			# Die Siegerin schaut danach auf die Besiegte
			if s == siegerin and is_instance_valid(opfer):
				var d: Vector3 = opfer.global_position - s.global_position
				s.kamera_yaw = atan2(-d.x, -d.z)
				s.kamera_pitch = -0.15
			s.kamera.make_current()
		kamera.queue_free()
	kamera = null
	siegerin = null
	opfer = null

## Wand-Abstand (spielerin.gd) waehrend der Szene aus, sonst schiebt er die gesetzten Figuren weg
func _einschalten(f: Node, an: bool) -> void:
	if "wand_abstand_an" in f:
		f.wand_abstand_an = an

## neu_anfangen() einer Figur: Szene beenden, Kleidung wieder an, liegende Teile weg
func aufraeumen(f: Node) -> void:
	if laeuft and (f == siegerin or f == opfer):
		_ende()
	var id := f.get_instance_id()
	if akten.has(id):
		_weg(akten[id])
		akten.erase(id)

func _weg(a: Dictionary) -> void:
	for t in a.teile:
		if is_instance_valid(t):
			t.queue_free()
	a.teile.clear()
	var f = a.figur
	if a.umgezogen and is_instance_valid(f) and f.ult_effekt:
		var u = f.ult_effekt
		for x in u.huelle:
			for i in x.mesh.get_surface_count():
				x.set_surface_override_material(i, null)
			x.visible = true
		if u.verwandlung:
			u.koerper.visible = false
			u.rest.visible = false
			if u.schild:
				u.schild.visible = true
	a.umgezogen = false

# ---------------------------------------------------------------- Ablauf
func _physics_process(delta: float) -> void:
	# Figuren, die es nicht mehr gibt (Puppe weg, Duell verlassen): ihre Teile weg
	for id in akten.keys():
		var f = akten[id].figur
		if not is_instance_valid(f) or not f.is_inside_tree():
			if laeuft and (f == siegerin or f == opfer):
				_ende()
			for t in akten[id].teile:
				if is_instance_valid(t):
					t.queue_free()
			akten.erase(id)
	_haare_fertig(false)
	if not laeuft:
		return
	if not is_instance_valid(siegerin) or not is_instance_valid(opfer) or not siegerin.is_inside_tree() or not opfer.is_inside_tree():
		_ende()
		return
	var vorher := zeit
	zeit += delta
	_opfer_takt(delta)
	_sieger_takt(delta, vorher)
	if vorher < SCHNITT1 and zeit >= SCHNITT1:
		_schneiden(1)
	if vorher < SCHNITT2 and zeit >= SCHNITT2:
		_schneiden(2)
	_glut = maxf(0.0, _glut - delta * 1.4)
	_glut_teile = maxf(0.0, _glut_teile - delta * 0.9)
	for m in _live:
		m.set_shader_parameter("f_glut", _glut)
	for m in _teil_mats:
		m.set_shader_parameter("f_glut", _glut_teile)
	if _schnitt == 1 and not _live.is_empty():
		_lage_setzen(_live, _lage_jetzt(opfer), false)
	if zeit >= DAUER:
		_ende()

func _opfer_takt(delta: float) -> void:
	var o := opfer
	var von: Vector3 = o.global_position
	o.global_position = _opfer_von.lerp(_opfer_ziel, smoothstep(0.0, 0.35, zeit))
	o.velocity = Vector3.ZERO
	o.boden = true
	o.boden_y = _opfer_ziel.y
	o._traegheit_folgen(o.global_position - von, false)
	var d: Vector3 = siegerin.global_position - o.global_position
	if Vector2(d.x, d.z).length() > 0.05:
		o.modell.rotation.y = lerp_angle(o.modell.rotation.y, atan2(d.x, d.z), 1.0 - exp(-6.0 * delta))
	# leicht gesenkt, sie steht still
	o.modell.rotation.x = lerpf(o.modell.rotation.x, 0.05, 1.0 - exp(-4.0 * delta))
	o.modell.position.y = lerpf(o.modell.position.y, 0.0, 1.0 - exp(-10.0 * delta))
	o.fuesse.soll = 1.0
	o._setze("idle")

func _sieger_takt(delta: float, vorher: float) -> void:
	var s := siegerin
	var von: Vector3 = s.global_position
	var k := smoothstep(0.0, ANKUNFT, zeit)
	s.global_position = _sieg_von.lerp(_sieg_ziel, k)
	s.velocity = Vector3.ZERO
	s.boden = k >= 1.0 or s.boden
	s.boden_y = _sieg_ziel.y
	s._traegheit_folgen(s.global_position - von, false)
	var d: Vector3 = opfer.global_position - s.global_position
	if Vector2(d.x, d.z).length() > 0.05:
		s.modell.rotation.y = lerp_angle(s.modell.rotation.y, atan2(d.x, d.z), 1.0 - exp(-12.0 * delta))
	s.modell.rotation.x = lerpf(s.modell.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	s.modell.position.y = lerpf(s.modell.position.y, 0.0, 1.0 - exp(-10.0 * delta))
	s.fuesse.soll = 1.0
	var weg := _sieg_von.distance_to(_sieg_ziel)
	if zeit < ANKUNFT and weg > 0.3:
		s._setze("walk")
		s.baum.set("parameters/tempo_walk/scale", clampf(weg / ANKUNFT / 1.133, 0.8, 1.7))
	else:
		s._setze("idle")
	# Zwei Hiebe mit den normalen Angriffsbewegungen (Leuchtspur ueber angriff_zeit)
	for z in [[HIEB1, 1], [HIEB2, 2]]:
		if vorher < z[0] and zeit >= z[0]:
			_hieb = z[1]
			s.hieb_nr = _hieb
			s.hieb = s.HIEBE[_hieb - 1]
			s.angriff_zeit = 0.0001
			s.spur_punkte.clear()
			s._einmal("attack%d" % _hieb)
			s.baum.set("parameters/attack%d/request" % (3 - _hieb), AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			s._ton("schwung_schwer" if _hieb == 2 else "schwung", -7.0, 1.0, 0.04)
			s._ton("frau_schwer" if _hieb == 2 else "frau_hieb", -9.0, 1.0, 0.03)
	if s.angriff_zeit > 0.0:
		s.angriff_zeit += delta
		if s.angriff_zeit > s.hieb.dauer:
			s.angriff_zeit = 0.0

# ---------------------------------------------------------------- Schnitte
func _schneiden(nr: int) -> void:
	_schnitt = nr
	var o := opfer
	var u = o.ult_effekt
	var akte: Dictionary = akten[o.get_instance_id()]
	var lage := _lage_jetzt(o)
	_lage = lage
	FARBE.violett = o.violett
	if u and u.verwandlung:
		if nr == 1:
			# Huelle bekommt den Schnitt-Shader: oben weg, unten bleibt bis zum zweiten Hieb
			_live.clear()
			var sh := _shader(false)
			for x in u.huelle:
				var l: Array = x.get_meta("ult")
				for i in l.size():
					var m := _kopie(l[i], sh)
					if m is ShaderMaterial:
						m.set_shader_parameter("f_modus", 1.0)
						m.set_shader_parameter("f_lokal", 0.0)
						_live.append(m)
					x.set_surface_override_material(i, m)
			_lage_setzen(_live, lage, false)
			u.koerper.visible = true
			u.rest.visible = true
			akte.umgezogen = true
		# Eingefrorene Huelle, in Stuecke geteilt (die schon liegenden Stuecke gluehen nicht noch einmal auf)
		for m in _teil_mats:
			m.set_shader_parameter("f_glut", 0.0)
		_teil_mats.clear()
		_stuecke(u.huelle, lage, 0 if nr == 1 else 4, akte)
		if nr == 1 and u.schild and u.schild.visible:
			_schild_faellt(o, u.schild, akte)
			u.schild.visible = false
		if nr == 2:
			for x in u.huelle:
				x.visible = false
			_live.clear()
	_glut = 1.0
	_glut_teile = 1.0
	_schnitt_effekt(o, lage, nr)

## Koerperachsen aus den Knochen (wie power.gd), in Weltkoordinaten
func _lage_jetzt(o: Node) -> Dictionary:
	var sk: Skeleton3D = o.skelett
	var kn := func(n: String) -> Vector3:
		var b := sk.find_bone(n)
		return sk.global_transform * sk.get_bone_global_pose(b).origin if b >= 0 else o.global_position
	var h: Vector3 = kn.call("hips")
	var sl: Vector3 = kn.call("upperarmL")
	var sr: Vector3 = kn.call("upperarmR")
	var schulter := (sl + sr) * 0.5
	var oben := (schulter - h).normalized()
	var rechts := sl - sr
	rechts = (rechts - oben * rechts.dot(oben)).normalized()
	var vorn := rechts.cross(oben).normalized()
	if vorn.dot(o.modell.global_basis.z) < 0.0:
		vorn = -vorn
	var mitte := (h + schulter) * 0.5
	var fuss := minf((kn.call("footL") - mitte).dot(oben), (kn.call("footR") - mitte).dot(oben)) + 0.10
	var g: Transform3D = sk.global_transform * sk.get_bone_global_pose(o.hand)
	# Schnitt schraeg von der rechten Schulter zur linken Huefte (in Koerperachsen: rechts, oben, vorn)
	return {"mitte": mitte, "rechts": rechts, "oben": oben, "vorn": vorn,
		"schnitt": Vector3(0.42, 1.0, 0.0).normalized(), "taille": (h - mitte).dot(oben) * Vector3(0.42, 1.0, 0.0).normalized().y + 0.07,
		"hals": (kn.call("neck") - mitte).dot(oben) + 0.02, "fuss": fuss,
		"hand_l": kn.call("handL"), "hand_r": kn.call("handR"), "klinge_a": g * o.klinge_0, "klinge_b": g * o.klinge_b}

func _lage_setzen(mats: Array, l: Dictionary, _lokal: bool) -> void:
	for m in mats:
		m.set_shader_parameter("f_mitte", l.mitte)
		m.set_shader_parameter("f_rechts", l.rechts)
		m.set_shader_parameter("f_oben", l.oben)
		m.set_shader_parameter("f_vorn", l.vorn)
		m.set_shader_parameter("f_schnitt", l.schnitt)
		m.set_shader_parameter("f_taille", l.taille)
		m.set_shader_parameter("f_hals", l.hals)
		m.set_shader_parameter("f_fuss", l.fuss)
		m.set_shader_parameter("f_hand_l", l.hand_l)
		m.set_shader_parameter("f_hand_r", l.hand_r)
		m.set_shader_parameter("f_klinge_a", l.klinge_a)
		m.set_shader_parameter("f_klinge_b", l.klinge_b)
		m.set_shader_parameter("f_farbe", Vector3(_gold.r, _gold.g, _gold.b))

## Zu welchem Stueck gehoert ein Punkt (gleiche Regeln wie im Shader, ohne ausgefranste Kante). -1 = keins
func _gebiet(p: Vector3, l: Dictionary) -> int:
	var q: Vector3 = p - l.mitte
	var k := Vector3(q.dot(l.rechts), q.dot(l.oben), q.dot(l.vorn))
	if k.y > l.hals or k.y < l.fuss or p.distance_to(l.hand_l) < HAND or p.distance_to(l.hand_r) < HAND:
		return -1
	var ab: Vector3 = l.klinge_b - l.klinge_a
	var t := clampf((p - l.klinge_a).dot(ab) / maxf(ab.length_squared(), 0.00001), 0.0, 1.0)
	if p.distance_to(l.klinge_a + ab * t) < KLINGE:
		return -1
	return (0 if k.dot(l.schnitt) - l.taille > 0.0 else 4) + (1 if k.x > 0.0 else 0) + (2 if k.z > 0.0 else 0)

## Huelle einfrieren und als bis zu 4 Stuecke (gruppe 0 = oben, 4 = unten) fallen lassen.
## Alle Teile der Huelle (bei der Daemonin auch Innenhaut usw.) fallen im selben Stueck.
func _stuecke(huellen: Array, l: Dictionary, gruppe: int, akte: Dictionary) -> void:
	var netze := []
	for x in huellen:
		var roh := _einfrieren(x)
		if roh:
			netze.append([x, roh])
	_stuecke_aus(netze, l, gruppe, akte)

## netze: [[MeshInstance3D der Huelle, eingefrorenes Netz], ...]
func _stuecke_aus(netze: Array, l: Dictionary, gruppe: int, akte: Dictionary) -> void:
	if netze.is_empty():
		return
	var art: String = opfer.art
	var sh := _shader(true)
	var punkte := [[], [], [], []]
	var teile := [] # [Netz, Materialien, Transform]
	for e in netze:
		var x: MeshInstance3D = e[0]
		# Haar-Markierung nur fuer das Hauptnetz (dort stecken die Haare)
		var orte := []
		var netz := _mit_haaren(e[1], art if x == opfer.ult_effekt.ruestung else "", orte)
		var xf := x.global_transform
		# Punkte stichprobenartig einteilen: Schwerpunkt und Huellform je Stueck
		var gesamt := 0
		for v in orte:
			gesamt += v.size()
		var schritt := maxi(1, gesamt / 7000)
		for fi in orte.size():
			var rm := x.mesh.surface_get_material(fi)
			if rm and rm.resource_name.begins_with("Haut"):
				continue
			var v: PackedVector3Array = orte[fi]
			for j in range(0, v.size(), schritt):
				var p := xf * v[j]
				var g := _gebiet(p, l) - gruppe
				if g >= 0 and g < 4:
					punkte[g].append(p)
		var mats := []
		var ult_mats: Array = x.get_meta("ult", [])
		for i in netz.get_surface_count():
			var roh_m := x.mesh.surface_get_material(i)
			if roh_m and roh_m.resource_name.begins_with("Haut"):
				mats.append(_unsichtbar()) # Hautflaechen (z. B. Haut_Bein) bleiben am Koerper
				continue
			var m := _kopie(ult_mats[i] if i < ult_mats.size() else null, sh)
			if m is ShaderMaterial:
				m.set_shader_parameter("f_modus", 2.0)
				m.set_shader_parameter("f_lokal", 1.0)
				m.set_shader_parameter("f_bake", xf)
				_teil_mats.append(m)
			mats.append(m)
		_lage_setzen(mats.filter(func(m): return m is ShaderMaterial), l, true)
		teile.append([netz, mats, xf])
	var achse: Vector3 = l.mitte
	for g in 4:
		var pts: Array = punkte[g]
		if pts.size() < 25:
			continue
		var mitte := Vector3.ZERO
		for p in pts:
			mitte += p
		mitte /= pts.size()
		var rb := _koerper(mitte)
		var huell := PackedVector3Array()
		var s2 := maxi(1, pts.size() / 160)
		for j in range(0, pts.size(), s2):
			huell.append(pts[j] - mitte)
		var form := ConvexPolygonShape3D.new()
		form.points = huell
		var cs := CollisionShape3D.new()
		cs.shape = form
		rb.add_child(cs)
		for t in teile:
			var mi := MeshInstance3D.new()
			mi.mesh = t[0]
			for i in t[1].size():
				mi.set_surface_override_material(i, t[1][i])
			rb.add_child(mi)
			mi.transform = Transform3D(Basis(), -mitte) * t[2]
			mi.set_instance_shader_parameter("f_teil", float(g + gruppe))
		# leicht nach aussen weg, etwas Drehung, weg von der Siegerin
		var raus := mitte - achse
		raus.y = 0.0
		raus = raus.normalized() if raus.length() > 0.01 else l.vorn
		var weg: Vector3 = opfer.global_position - siegerin.global_position
		weg.y = 0.0
		rb.linear_velocity = raus * randf_range(0.7, 1.5) + Vector3.UP * randf_range(0.4, 1.1) + weg.normalized() * 0.5
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 3.0
		akte.teile.append(rb)

func _koerper(p: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = STUECK_EBENE
	rb.collision_mask = 1 | STUECK_EBENE
	rb.mass = 0.8
	rb.angular_damp = 1.2
	rb.linear_damp = 0.15
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.05
	rb.physics_material_override = pm
	get_parent().add_child(rb)
	rb.global_position = p
	rb.reset_physics_interpolation()
	return rb

## Der Schild faellt im Ganzen herunter
func _schild_faellt(o: Node, sch: Node3D, akte: Dictionary) -> void:
	var mi := sch as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var netz: Mesh = _einfrieren(mi) if mi.skin else mi.mesh
	if netz == null:
		return
	var xf := mi.global_transform
	var mitte := xf * netz.get_aabb().get_center()
	var rb := _koerper(mitte)
	var huell := PackedVector3Array()
	for i in netz.get_surface_count():
		var v: PackedVector3Array = netz.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var s2 := maxi(1, v.size() / 80)
		for j in range(0, v.size(), s2):
			huell.append(xf * v[j] - mitte)
	var form := ConvexPolygonShape3D.new()
	form.points = huell
	var cs := CollisionShape3D.new()
	cs.shape = form
	rb.add_child(cs)
	var neu := MeshInstance3D.new()
	neu.mesh = netz
	for i in netz.get_surface_count():
		neu.set_surface_override_material(i, mi.get_active_material(i))
	rb.add_child(neu)
	neu.transform = Transform3D(Basis(), -mitte) * xf
	var raus: Vector3 = mitte - o.global_position
	raus.y = 0.0
	rb.linear_velocity = raus.normalized() * 0.9 + Vector3.UP * 0.6
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0
	akte.teile.append(rb)

## Netz in der aktuellen Pose. Die Knochen kommen aus dem RenderingServer: ohne Grafik (headless) gibt es keine,
## dann fallen keine Stuecke (die Kleidung verschwindet trotzdem).
func _einfrieren(mi: MeshInstance3D) -> ArrayMesh:
	var r := mi.get_skin_reference()
	if r == null or not r.get_skeleton().is_valid():
		return null
	return mi.bake_mesh_from_current_skeleton_pose()

## Funken entlang der Schnittlinie, Klang, Lichtblitz
func _schnitt_effekt(o: Node, l: Dictionary, nr: int) -> void:
	var w := get_parent()
	FARBE.violett = siegerin.violett
	var weiss := FARBE.c(Color(1.0, 0.92, 0.70))
	var n: Vector3 = l.schnitt
	var vorn: Vector3 = l.vorn
	for i in 7:
		var s := lerpf(-0.24, 0.24, i / 6.0)
		# Punkt auf der Schnittlinie vorn am Koerper
		var h: float = (l.taille - n.x * s) / n.y
		if nr == 2:
			h = lerpf(l.taille, l.fuss + 0.3, i / 6.0)
			s = 0.0
		var p: Vector3 = l.mitte + l.rechts * s + l.oben * h + vorn * 0.14
		EFFEKTE.funken(w, p, (vorn + l.rechts * randf_range(-0.6, 0.6)).normalized(), _gold, 6, 5.0, 40.0)
	EFFEKTE.funken(w, l.mitte + vorn * 0.15, vorn, weiss, 18, 7.0, 60.0)
	EFFEKTE.stoss(w, l.mitte + vorn * 0.1, _gold, 16, 2.6, 0.035)
	var licht := OmniLight3D.new()
	licht.light_color = _gold
	licht.omni_range = 4.0
	licht.light_energy = 4.0
	w.add_child(licht)
	licht.global_position = l.mitte + vorn * 0.6 + Vector3.UP * 0.2
	var tw := licht.create_tween()
	tw.tween_property(licht, "light_energy", 0.0, 0.35)
	tw.tween_callback(licht.queue_free)
	o._ton("treffer_schwer", -5.0, 1.0, 0.06)
	o._ton("q_bersten", -10.0, 1.35, 0.04)
	o._ton("block", -12.0, 0.8, 0.05)
	o.wucht = 1.2
	if is_instance_valid(siegerin):
		siegerin.wucht = maxf(siegerin.wucht, 1.0)
	FARBE.violett = o.violett

# ---------------------------------------------------------------- Haare
func _haare_vorbereiten(o: Node) -> void:
	if _haar_lager.has(o.art) or _haar_aufgabe >= 0 or o.ult_effekt == null or not o.ult_effekt.verwandlung:
		return
	var h: MeshInstance3D = o.ult_effekt.ruestung
	if h.skin == null:
		return
	var haar := PackedByteArray()
	haar.resize(h.skin.get_bind_count())
	for i in h.skin.get_bind_count():
		var b := h.skin.get_bind_bone(i)
		var n: String = o.skelett.get_bone_name(b) if b >= 0 else String(h.skin.get_bind_name(i))
		haar[i] = 1 if n.begins_with("haar") or n.begins_with("wing") else 0 # Haare und Fluegel bleiben am Koerper
	var flaechen := []
	for i in h.mesh.get_surface_count():
		var a := h.mesh.surface_get_arrays(i)
		flaechen.append([a[Mesh.ARRAY_VERTEX].size(), a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS]])
	_haar_art = o.art
	_haar_ergebnis = []
	_haar_aufgabe = WorkerThreadPool.add_task(_haare_rechnen.bind(flaechen, haar))

## Laeuft im Hintergrund: Punkt gehoert zu den Haaren, wenn die Haarknochen mehr als die Haelfte tragen
func _haare_rechnen(flaechen: Array, haar: PackedByteArray) -> void:
	var l := []
	for f in flaechen:
		var n: int = f[0]
		var c := PackedColorArray()
		c.resize(n)
		c.fill(Color.WHITE)
		if f[1] != null and f[2] != null and n > 0:
			var kn: PackedInt32Array = f[1]
			var gw: PackedFloat32Array = f[2]
			var je := kn.size() / n
			for v in n:
				var s := 0.0
				for k in je:
					var b := kn[v * je + k]
					if b < haar.size() and haar[b] == 1:
						s += gw[v * je + k]
				if s > 0.5:
					c[v] = Color(1, 1, 1, 0)
		l.append(c)
	_haar_ergebnis = l

## Eingefrorenes Netz mit Haar-Markierung (ohne Knochendaten, es bewegt sich ja nur noch als Ganzes)
## orte bekommt die Punkte je Flaeche (damit sie nicht noch einmal ausgelesen werden muessen)
func _mit_haaren(roh: ArrayMesh, art: String, orte: Array) -> ArrayMesh:
	_haare_fertig(true)
	var farben: Array = _haar_lager.get(art, [])
	var neu := ArrayMesh.new()
	for i in roh.get_surface_count():
		var a := roh.surface_get_arrays(i)
		for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			a[k] = null
		orte.append(a[Mesh.ARRAY_VERTEX])
		if i < farben.size() and farben[i].size() == a[Mesh.ARRAY_VERTEX].size():
			a[Mesh.ARRAY_COLOR] = farben[i]
		neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return neu

## Ergebnis der Hintergrund-Aufgabe abholen (warten = notfalls darauf warten)
func _haare_fertig(warten: bool) -> void:
	if _haar_aufgabe < 0 or not (warten or WorkerThreadPool.is_task_completed(_haar_aufgabe)):
		return
	WorkerThreadPool.wait_for_task_completion(_haar_aufgabe)
	_haar_aufgabe = -1
	_haar_lager[_haar_art] = _haar_ergebnis

func _exit_tree() -> void:
	_haare_fertig(true)

# ---------------------------------------------------------------- Shader
## Ruestungs-Shader der Ult plus Schnitt (live: oben weg) bzw. Stueck (teil: nur der eigene Bereich, beidseitig)
func _shader(teil: bool) -> Shader:
	var key := ("teil" if teil else "live") + ("_v" if FARBE.violett else "")
	if _shader_lager.has(key):
		return _shader_lager[key]
	var c: String = ULT.RUESTUNG
	var alt_frag := "void fragment() {\n"
	if not alt_frag in c or not "EMISSION = licht;" in c:
		push_error("finisher.gd: Ruestungs-Shader der Ult hat sich geaendert")
	c = c.replace(alt_frag, ZUSATZ + alt_frag + ZUSATZ_FARBE)
	c = c.replace("EMISSION = licht;", "EMISSION = licht + f_licht; if (f_innen) { ALBEDO *= 0.35; ROUGHNESS = 1.0; }")
	if teil:
		c = c.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	var sh := Shader.new()
	sh.code = FARBE.code(c)
	_shader_lager[key] = sh
	return sh

static var _leer: StandardMaterial3D
static func _unsichtbar() -> StandardMaterial3D:
	if _leer == null:
		_leer = StandardMaterial3D.new()
		_leer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_leer.albedo_color = Color(0, 0, 0, 0)
	return _leer

## Kopie eines Ult-Materials mit dem Finisher-Shader (Nicht-Shader-Materialien wie das unsichtbare bleiben)
func _kopie(a, sh: Shader) -> Material:
	if not a is ShaderMaterial:
		return a
	var m := ShaderMaterial.new()
	m.shader = sh
	for u in a.shader.get_shader_uniform_list():
		var v = a.get_shader_parameter(u.name)
		if v != null:
			m.set_shader_parameter(u.name, v)
	m.set_shader_parameter("kante", 0.0)
	m.set_shader_parameter("risse", 0.0)
	m.set_shader_parameter("glanz", 0.0)
	return m

const ZUSATZ := """uniform float f_lokal = 0.0; uniform float f_modus = 0.0; instance uniform float f_teil = 0.0;
uniform mat4 f_bake; uniform vec3 f_mitte; uniform vec3 f_rechts; uniform vec3 f_oben; uniform vec3 f_vorn;
uniform vec3 f_schnitt; uniform float f_taille = 0.0; uniform float f_hals = 0.3; uniform float f_fuss = -0.8;
uniform vec3 f_hand_l; uniform vec3 f_hand_r; uniform vec3 f_klinge_a; uniform vec3 f_klinge_b;
uniform float f_glut = 0.0; uniform vec3 f_farbe;
float f_strecke(vec3 p, vec3 a, vec3 b) { vec3 ab = b - a; float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0); return length(p - a - ab * t); }
"""

const ZUSATZ_FARBE := """	vec3 f_licht = vec3(0.0); bool f_innen = false;
	if (f_modus > 0.5) {
		vec3 f_p = f_lokal > 0.5 ? (f_bake * vec4(lokal, 1.0)).xyz : ort;
		vec3 f_q = f_p - f_mitte;
		vec3 f_k = vec3(dot(f_q, f_rechts), dot(f_q, f_oben), dot(f_q, f_vorn));
		float f_d = dot(f_k, f_schnitt) - f_taille + (rauschen(f_k * 13.0) - 0.5) * 0.06 + (rauschen(f_k * 37.0) - 0.5) * 0.025;
		if (f_modus < 1.5) {
			if (f_d > 0.0) discard;
			f_licht = f_farbe * exp(f_d * 45.0) * f_glut * 4.0;
		} else {
			if (f_k.y > f_hals || f_k.y < f_fuss || distance(f_p, f_hand_l) < 0.10 || distance(f_p, f_hand_r) < 0.10 || f_strecke(f_p, f_klinge_a, f_klinge_b) < 0.07) discard;
			float f_s = f_k.x + (rauschen(f_k * 9.0 + 3.0) - 0.5) * 0.05;
			float f_v = f_k.z + (rauschen(f_k * 9.0 + 7.0) - 0.5) * 0.05;
			float f_id = (f_d > 0.0 ? 0.0 : 4.0) + (f_s > 0.0 ? 1.0 : 0.0) + (f_v > 0.0 ? 2.0 : 0.0);
			if (abs(f_id - f_teil) > 0.5 || COLOR.a < 0.5) discard; // COLOR.a = 0: Haare (bleiben am Kopf)
			// Hautstellen der Ruestung (Arme, Oberschenkel ...) fallen nicht mit: nur Stoff und Ruestung liegen am Boden
			vec3 f_c = pow(clamp(texture(farbe_tex, UV).rgb * farbe.rgb, 0.0, 1.0), vec3(0.4545));
			float f_hi = max(f_c.r, max(f_c.g, f_c.b)); float f_lo = min(f_c.r, min(f_c.g, f_c.b));
			float f_sat = (f_hi - f_lo) / max(f_hi, 0.001); float f_ton = (f_c.g - f_c.b) / max(f_hi - f_lo, 0.001) / 6.0;
			if (f_c.r >= f_hi && f_c.g >= f_c.b && f_ton < 0.075 && f_sat > 0.12 && f_sat < 0.6 && f_hi > 0.3) discard;
			float f_n = min(abs(f_d), min(abs(f_s), abs(f_v)));
			f_licht = f_farbe * exp(-f_n * 50.0) * f_glut * 4.0;
			f_innen = !FRONT_FACING;
		}
	}
"""

# ---------------------------------------------------------------- Kamera
func _process(_delta: float) -> void:
	if not laeuft or not is_instance_valid(kamera) or not is_instance_valid(opfer) or not is_instance_valid(siegerin):
		return
	var op: Vector3 = opfer.get_global_transform_interpolated().origin
	var sp: Vector3 = siegerin.get_global_transform_interpolated().origin
	var pos: Vector3
	var ziel: Vector3
	if zeit < FAHRT:
		# Seitenansicht auf beide
		var mitte := (op + sp) * 0.5
		ziel = mitte + Vector3.UP * 1.1
		pos = _frei(ziel, mitte + _quer() * _seite * 3.1 + Vector3.UP * 1.55)
	else:
		if _fahrt.is_empty():
			var d := kamera.global_position - op
			_fahrt = {"w": atan2(d.x, d.z), "r": Vector2(d.x, d.z).length(), "h": d.y, "ziel": kamera.global_position + -kamera.global_basis.z * 2.0}
		var u := clampf((zeit - FAHRT) / (FAHRT_ENDE - FAHRT), 0.0, 1.0)
		var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0) # weich an- und auslaufen
		var w: float = _fahrt.w + TAU * e * _seite
		var k := smoothstep(0.0, 0.25, u)
		var r: float = lerpf(_fahrt.r, KAMERA_ABSTAND, k)
		var h: float = lerpf(_fahrt.h, 1.45, k)
		# Hinter der Siegerin vorbei: etwas hoeher und weiter weg, ueber ihre Schulter
		var zu_sieg := sp - op
		var ueber := pow(maxf(0.0, cos(w - atan2(zu_sieg.x, zu_sieg.z))), 4.0)
		r += 0.35 * ueber
		h += 0.5 * ueber
		ziel = (_fahrt.ziel as Vector3).lerp(op + Vector3.UP * 1.2, smoothstep(0.0, 0.3, u))
		pos = _frei(op + Vector3.UP * 1.25, op + Vector3(sin(w) * r, h, cos(w) * r))
	var soll := Transform3D(Basis(), pos).looking_at(ziel, Vector3.UP)
	# Weicher Uebergang von der Spielkamera
	var k0 := smoothstep(0.0, 0.5, zeit)
	if k0 < 1.0:
		var q := _kam_von.basis.get_rotation_quaternion().slerp(soll.basis.get_rotation_quaternion(), k0)
		soll = Transform3D(Basis(q), _kam_von.origin.lerp(soll.origin, k0))
	kamera.global_transform = soll

## Kamera nicht in Waende: vom Mittelpunkt aus pruefen (Mitte, seitlich, oben) und notfalls naeher heran
func _frei(von: Vector3, nach: Vector3) -> Vector3:
	return von + (nach - von).normalized() * _frei_weit(von, nach)

func _frei_weit(von: Vector3, nach: Vector3) -> float:
	var r := nach - von
	var l := r.length()
	var quer := r.cross(Vector3.UP).normalized() * 0.4
	var weit := l
	var raum := get_world_3d().direct_space_state
	for o in [Vector3.ZERO, quer, -quer, Vector3.UP * 0.3]:
		var a: Vector3 = von + o * 0.3
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(a, nach + o, 1))
		if not h.is_empty():
			weit = minf(weit, a.distance_to(h.position) - 0.25)
	return clampf(weit, 0.6, l)
