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
## Kleidung in Stuecken: Die Netzdaten der Huelle werden waehrend des Spiels einmal gelesen (_quellen_takt). Kurz vor
## jedem Hieb (VORLAUF) bringt eine Hintergrund-Aufgabe (WorkerThreadPool) sie in die aktuelle Pose (Skinning in
## Koerperkoordinaten) und verteilt 14-19 verschieden grosse Keime ueber die Kleidung. Alle Stuecke teilen dieses eine
## Netz: der Vertex-Shader verwirft Dreiecke, die sicher zu anderen Stuecken gehoeren, der Fragment-Shader zieht die genaue,
## ausgefranste und gluehende Risskante (Zusatz zum Ruestungs-Shader der Ult, ult.gd RUESTUNG). Beim Treffer werden nur
## noch RigidBody3D mit Kistenform angelegt (Ebene 4, stossen nur an die Karte). Kopf, Haende, Schwert, Haare,
## Fluegel und Haut gehoeren nie zu einem Stueck (die zeigt UltRest).
## Die Siegerin zieht im Finisher eine goldene Schwertspur (spielerin.gd spur_gold).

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
const VORLAUF := 0.42 # so lange vor einem Schnitt beginnt die Vorbereitung der Stuecke
const STUECKE := Vector2i(14, 19) # Stuecke je Hieb (zufaellig; sehr kleine fallen weg)
const KEIME_MAX := 20 # Groesse von f_keime im Shader
const QUER_DEHNUNG := 1.6 # Abstand nach vorn/hinten zaehlt mehr: ein Stueck greift nicht von vorn nach hinten durch (Shader: 1.6)
const VERZUG := 0.075 # groesste Verschiebung durch das Rauschen der Risskanten (Shader: 0.05 + 0.018 je Achse, gedehnt)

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
var _vorb := {} # Vorbereitung der Stuecke beider Schnitte (leer = keine)
var _aufgaben: Array = [] # laufende Hintergrund-Aufgaben (muessen abgeholt werden)
var _offen := 0 # Schnitt, dessen Hieb getroffen hat, aber noch nicht aufgerissen ist
var _offen_seit := 0.0
static var _shader_lager := {}

# ---------------------------------------------------------------- Start und Ende
## Opfer wurde durch einen Schwerthieb besiegt. Antwort: laeuft der Finisher? (sonst normaler Tod)
func starten(o: Node) -> bool:
	if laeuft or not is_instance_valid(o) or o.abgestuerzt:
		return false
	# Mehr als zwei online: nur beim letzten Kill der Runde (sonst nimmt die Szene den anderen die Kamera)
	var lebende := 0
	for c in get_parent().get_children():
		if c != o and c.has_method("finisher_bereit") and c.lebt():
			lebende += 1
	if lebende > 1:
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
	_vorb.clear()
	_offen = 0
	_spur_gold(s, true)
	for f in [s, o]:
		f.finisher_bereit()
		_einschalten(f, false)
	_opfer_von = o.global_position
	_opfer_ziel = h.position
	_sieg_von = s.global_position
	_sieg_ziel = _platz(o, s)
	FARBE.fuer(s)
	_gold = FARBE.c(Color(1.0, 0.72, 0.30))
	FARBE.fuer(o)
	if not akten.has(o.get_instance_id()):
		akten[o.get_instance_id()] = {"figur": o, "teile": [], "umgezogen": false}
	o._einmal("hit")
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
	_vorb.clear() # laufende Hintergrund-Aufgaben holt _physics_process ab
	_offen = 0
	if is_instance_valid(siegerin):
		_spur_gold(siegerin, false)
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

## Goldene, breitere, laenger nachleuchtende Schwertspur der Siegerin (spielerin.gd spur_gold)
func _spur_gold(f: Node, an: bool) -> void:
	if not "spur_gold" in f:
		return
	f.spur_gold = an
	if f.spur and f.spur.material_override is ShaderMaterial:
		f.spur.material_override.set_shader_parameter("gold", 1.0 if an else 0.0)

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
	_quellen_takt()
	for id in _aufgaben.duplicate():
		if _vorb.get("aufgabe", -1) != id and WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_aufgaben.erase(id)
	if not laeuft:
		return
	if not is_instance_valid(siegerin) or not is_instance_valid(opfer) or not siegerin.is_inside_tree() or not opfer.is_inside_tree():
		_ende()
		return
	var vorher := zeit
	zeit += delta
	_opfer_takt(delta)
	_sieger_takt(delta, vorher)
	if vorher < SCHNITT1 - VORLAUF and zeit >= SCHNITT1 - VORLAUF:
		_vorbereiten()
	if not _vorb.is_empty() and not _vorb.fertig:
		_vorb_schritt(false)
	if vorher < SCHNITT1 and zeit >= SCHNITT1:
		_schneiden(1)
	if vorher < SCHNITT2 and zeit >= SCHNITT2:
		_schneiden(2)
	_offen_takt()
	_glut = maxf(0.0, _glut - delta * 1.4)
	_glut_teile = maxf(0.0, _glut_teile - delta * 1.5)
	for m in _live:
		m.set_shader_parameter("f_glut", _glut)
	for m in _teil_mats:
		m.set_shader_parameter("f_glut", _glut_teile)
	if _schnitt == 1 and not _live.is_empty():
		_lage_setzen(_live, _lage_jetzt(opfer))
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
## Das Schwert trifft: Funken und Klang sofort. Die Kleidung reisst auf, sobald ihre Stuecke fertig sind
## (meist schon vorher, siehe _vorbereiten), spaetestens nach 0,12 s (dann wird der Rest sofort erledigt).
func _schneiden(nr: int) -> void:
	if _offen > 0:
		_aufreissen(_offen, true)
	_schnitt = nr
	_offen = nr
	_offen_seit = zeit
	_lage = _lage_jetzt(opfer)
	_schnitt_effekt(opfer, _lage, nr)
	_offen_takt()

func _offen_takt() -> void:
	if _offen == 0:
		return
	if _vorb.is_empty() or _vorb.fertig:
		_aufreissen(_offen, false)
	elif zeit - _offen_seit > 0.12:
		_aufreissen(_offen, true)

## Kleidung reisst auf: oben (1) bzw. unten (2) weg, ihre Stuecke fallen
func _aufreissen(nr: int, erzwingen: bool) -> void:
	_offen = 0
	var o := opfer
	var u = o.ult_effekt
	var akte: Dictionary = akten[o.get_instance_id()]
	var lage := _lage_jetzt(o)
	_lage = lage
	FARBE.fuer(o)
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
						_live.append(m)
					x.set_surface_override_material(i, m)
			_lage_setzen(_live, lage)
			u.koerper.visible = true
			u.rest.visible = true
			akte.umgezogen = true
		# die schon liegenden Stuecke gluehen nicht noch einmal auf
		for m in _teil_mats:
			m.set_shader_parameter("f_glut", 0.0)
		_teil_mats.clear()
		if not _vorb.is_empty():
			if erzwingen and not _vorb.fertig:
				_vorb_schritt(true)
			_stuecke_fallen(nr, lage, akte)
			_teil_mats = _vorb.mats_liste.get(nr, []).duplicate()
		if nr == 1 and u.schild and u.schild.visible:
			_schild_faellt(o, u.schild, akte) # nur ein Schild ohne Knochen, sonst ist er schon bei den Stuecken
			u.schild.visible = false
		if nr == 2:
			for x in u.huelle:
				x.visible = false
			_live.clear()
	_glut = 1.0
	_glut_teile = 1.0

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

## Welt -> Koerperkoordinaten (rechts, oben, vorn um die Mitte)
func _zu_koerper(l: Dictionary) -> Transform3D:
	var bt := Basis(l.rechts, l.oben, l.vorn).transposed()
	return Transform3D(bt, -(bt * l.mitte))

func _lage_setzen(mats: Array, l: Dictionary) -> void:
	for m in mats:
		m.set_shader_parameter("f_mitte", l.mitte)
		m.set_shader_parameter("f_rechts", l.rechts)
		m.set_shader_parameter("f_oben", l.oben)
		m.set_shader_parameter("f_vorn", l.vorn)
		m.set_shader_parameter("f_schnitt", l.schnitt)
		m.set_shader_parameter("f_taille", l.taille)
		m.set_shader_parameter("f_farbe", Vector3(_gold.r, _gold.g, _gold.b))

# ---------------------------------------------------------------- Stuecke vorbereiten
## Netzdaten (Ruhepose mit Knochengewichten), je Netz einmal gelesen und behalten. Waehrend des Spiels nach und nach
## gelesen (_quellen_takt), damit der Finisher die Grafikkarte nicht im Moment des Treffers fragen muss.
static var _quellen := {} # Mesh-ID -> {Flaechennummer: Arrays}
var _gelesen := {} # Figuren, deren Netze schon gelesen sind
var _gewaermt := {} # Shader der Stuecke, die schon einmal gezeichnet wurden (je Farbe)

func _quellen_takt() -> void:
	for c in get_parent().get_children():
		if not c.has_method("finisher_bereit") or _gelesen.has(c.get_instance_id()) or not "ult_effekt" in c:
			continue
		var u = c.ult_effekt
		if u == null:
			continue
		if u.verwandlung:
			for e in _netze_von(u):
				if _quelle_lesen(e[0], e[1], 1) > 0:
					return # eine Flaeche je Bild
			_vorwaermen(c)
		_gelesen[c.get_instance_id()] = true

## Die Finisher-Shader einmal unsichtbar zeichnen (winziges Dreieck vor der Kamera, alles verworfen), damit sie beim
## ersten Finisher nicht erst im Moment des Treffers uebersetzt werden (das dauerte beim ersten Mal mehrere Sekunden)
func _vorwaermen(c: Node) -> void:
	var key: String = (String(c.farb_ton) if c.farb_ton != "" else ("v" if c.violett else "g"))
	var cam := get_viewport().get_camera_3d()
	if _gewaermt.has(key) or cam == null or c.ult_effekt.ruestung == null:
		return
	var x: MeshInstance3D = c.ult_effekt.ruestung
	var fl := _flaechen(x, false)
	if fl.is_empty() or not _quellen.has(x.mesh.get_instance_id()):
		return
	_gewaermt[key] = true
	FARBE.fuer(c)
	var q: Array = _quellen[x.mesh.get_instance_id()][fl[0]]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(0.001, 0, 0), Vector3(0, 0.001, 0)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	arr[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	if q[Mesh.ARRAY_TEX_UV2] != null and not q[Mesh.ARRAY_TEX_UV2].is_empty():
		arr[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var src = x.get_meta("ult")[fl[0]]
	var m1 := _kopie(src, _shader(false))
	m1.set_shader_parameter("f_modus", 1.0)
	m1.set_shader_parameter("f_taille", -1000.0) # alles verworfen
	var m2 := _kopie(src, _shader(true))
	m2.set_shader_parameter("f_modus", 2.0)
	m2.set_shader_parameter("f_anzahl", 0) # kein Keim: alles verworfen
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.set_surface_override_material(0, m1)
	mi.set_surface_override_material(1, m2)
	cam.add_child(mi)
	mi.position = Vector3(0, 0, -0.6)
	get_tree().create_timer(0.4).timeout.connect(mi.queue_free)

## Netze, die zerfallen: Huelle (Stuecke) und, falls mit Knochen verformt, der Schild (faellt im Ganzen)
func _netze_von(u) -> Array:
	var l := []
	for x in u.huelle:
		if x.skin:
			l.append([x, false])
	if u.schild is MeshInstance3D and u.schild.skin:
		l.append([u.schild, true])
	return l

## Flaechen, die fallen: beim Schild alle, bei der Huelle die mit Ult-Ruestungsmaterial ohne Haut (z. B. Haut_Bein)
func _flaechen(x: MeshInstance3D, schild: bool) -> Array:
	var l := []
	var ult_mats: Array = x.get_meta("ult", [])
	for i in x.mesh.get_surface_count():
		if not schild:
			var rm := x.mesh.surface_get_material(i)
			if (rm and rm.resource_name.begins_with("Haut")) or i >= ult_mats.size() or not ult_mats[i] is ShaderMaterial:
				continue
		l.append(i)
	return l

## Liest bis zu "hoechstens" fehlende Flaechen (0 = alle). Antwort: wie viele gelesen wurden
func _quelle_lesen(x: MeshInstance3D, schild: bool, hoechstens: int) -> int:
	var id := x.mesh.get_instance_id()
	if not _quellen.has(id):
		_quellen[id] = {}
	var q: Dictionary = _quellen[id]
	var n := 0
	for i in _flaechen(x, schild):
		if q.has(i):
			continue
		q[i] = x.mesh.surface_get_arrays(i)
		n += 1
		if hoechstens > 0 and n >= hoechstens:
			break
	return n

## VORLAUF vor dem ersten Schnitt (ein Bild): Knochenstellung merken und im Hintergrund (_teilen) das Netz in diese Pose
## bringen und die Stuecke beider Schnitte einteilen; danach je Bild ein Netz hochladen bzw. Materialien anlegen.
## Beim Treffer werden nur noch Koerper angelegt.
func _vorbereiten() -> void:
	var u = opfer.ult_effekt
	if u == null or not u.verwandlung:
		return
	var l := _lage_jetzt(opfer)
	var zk := _zu_koerper(l)
	var netze := []
	var infos := []
	for e in _netze_von(u):
		var x: MeshInstance3D = e[0]
		if not x.visible:
			continue
		var fl := _flaechen(x, e[1])
		if fl.is_empty():
			continue
		_quelle_lesen(x, e[1], 0) # meist schon geschehen
		var q: Dictionary = _quellen[x.mesh.get_instance_id()]
		var sk := x.get_node_or_null(x.skeleton) as Skeleton3D
		if sk == null:
			sk = opfer.skelett
		var xf := zk * x.global_transform
		var K := []
		var haar := PackedByteArray()
		for i in x.skin.get_bind_count():
			var b := x.skin.get_bind_bone(i)
			if b < 0:
				b = sk.find_bone(x.skin.get_bind_name(i))
			K.append(xf * sk.get_bone_global_pose(b) * x.skin.get_bind_pose(i) if b >= 0 else xf)
			var bn: String = sk.get_bone_name(b) if b >= 0 else ""
			haar.append(1 if bn.begins_with("haar") or bn.begins_with("wing") else 0) # Haare und Fluegel bleiben am Koerper
		netze.append({"quelle": fl.map(func(i): return q[i]), "K": K, "haar": haar, "schild": e[1]})
		infos.append([x, fl, e[1]])
	if netze.is_empty():
		return
	var v := {"infos": infos, "aufgabe": -1, "netze": [], "bau": 0, "fertig": false, "mats": {}, "mats_liste": {}}
	v.daten = {"netze": netze, "n": [randi_range(STUECKE.x, STUECKE.y), randi_range(STUECKE.x, STUECKE.y)], "saat": randi(),
		"hals": l.hals, "fuss": l.fuss, "schnitt": l.schnitt, "taille": l.taille,
		"hand_l": zk * l.hand_l, "hand_r": zk * l.hand_r, "klinge_a": zk * l.klinge_a, "klinge_b": zk * l.klinge_b}
	v.aufgabe = WorkerThreadPool.add_task(_teilen.bind(v.daten))
	_aufgaben.append(v.aufgabe)
	_vorb = v

## Ein Schritt (jetzt = alles Uebrige sofort, falls der Hieb vor der Vorbereitung trifft)
func _vorb_schritt(jetzt: bool) -> void:
	var v := _vorb
	FARBE.fuer(opfer)
	if v.aufgabe >= 0:
		if not (jetzt or WorkerThreadPool.is_task_completed(v.aufgabe)):
			return
		WorkerThreadPool.wait_for_task_completion(v.aufgabe)
		_aufgaben.erase(v.aufgabe)
		v.aufgabe = -1
		if not jetzt:
			return
	var aus: Array = v.daten.get("aus", [])
	while v.bau < aus.size():
		var am := ArrayMesh.new()
		for arr in aus[v.bau]:
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		v.netze.append(am)
		v.bau += 1
		if not jetzt:
			return # ein Netz je Bild
	v.daten.erase("aus")
	# Materialien je Schnitt (der Shader ist dann schon vor dem Treffer da)
	for nr in [1, 2]:
		if v.mats.has(nr):
			continue
		var g: Dictionary = v.daten.gruppen[nr]
		v.mats_liste[nr] = []
		var je_netz := []
		for ni in v.netze.size():
			var info: Array = v.infos[ni]
			var x: MeshInstance3D = info[0]
			var l2 := []
			for i in info[1]:
				l2.append(x.get_active_material(i) if info[2] else _teil_mat(v, g, nr, x, i))
			je_netz.append(l2)
		v.mats[nr] = je_netz
		if not jetzt:
			return
	v.fertig = true

## Laeuft im Hintergrund (nur Daten, kein Zugriff auf Knoten): Skinning wie auf der Grafikkarte direkt in
## Koerperkoordinaten, Haare markieren (Alpha 0), dann Keime moeglichst gleichmaessig ueber die Kleidung verteilen
## (verschieden gross) und je Stueck eine Kiste fuer die Physik. Welche Dreiecke zu welchem Stueck gehoeren,
## entscheidet der Shader (ZUSATZ_PUNKT und ZUSATZ_FARBE) mit denselben Keimen.
func _teilen(p: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()
	rng.seed = p.saat
	var hals: float = p.hals
	var fuss: float = p.fuss
	var sn: Vector3 = p.schnitt
	var taille: float = p.taille
	var hl: Vector3 = p.hand_l
	var hr: Vector3 = p.hand_r
	var ka: Vector3 = p.klinge_a
	var kab: Vector3 = p.klinge_b - ka
	var kab2 := maxf(kab.length_squared(), 0.00001)
	var dehn := Vector3(1.0, 1.0, QUER_DEHNUNG)
	var aus := []
	var proben := [PackedVector3Array(), PackedVector3Array()] # oben, unten
	var kante := 0.02
	var gesamt_punkte := 0
	for e in p.netze:
		var K: Array = e.K
		var haar: PackedByteArray = e.haar
		var fl_aus := []
		for a: Array in e.quelle:
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nv := V.size()
			gesamt_punkte += nv
			var N = a[Mesh.ARRAY_NORMAL]
			var T = a[Mesh.ARRAY_TANGENT]
			var C = a[Mesh.ARRAY_COLOR]
			var B = a[Mesh.ARRAY_BONES]
			var W = a[Mesh.ARRAY_WEIGHTS]
			var hat_n: bool = N != null and N.size() == nv
			var hat_t: bool = T != null and T.size() == nv * 4
			var hat_c: bool = C != null and C.size() == nv
			var je: int = B.size() / nv if B != null and W != null and B.size() == W.size() and nv > 0 else 0
			# getypt ist GDScript deutlich schneller
			var Nt: PackedVector3Array = N if hat_n else PackedVector3Array()
			var Tt: PackedFloat32Array = T if hat_t else PackedFloat32Array()
			var Ct: PackedColorArray = C if hat_c else PackedColorArray()
			var Bt: PackedInt32Array = B if je > 0 else PackedInt32Array()
			var Wt: PackedFloat32Array = W if je > 0 else PackedFloat32Array()
			var Kt: Array[Transform3D] = []
			Kt.assign(K)
			var nk := Kt.size()
			var ov := PackedVector3Array()
			ov.resize(nv)
			var on := PackedVector3Array()
			on.resize(nv if hat_n else 0)
			var ot := PackedFloat32Array()
			ot.resize(nv * 4 if hat_t else 0)
			var oc := PackedColorArray()
			oc.resize(nv)
			var nh := haar.size()
			for v in nv:
				var p3 := Vector3.ZERO
				var n3 := Vector3.ZERO
				var t3 := Vector3.ZERO
				var h := 0.0
				var o := v * je
				if nh > 0:
					for k in je:
						var bi: int = Bt[o + k]
						if bi < nh and haar[bi] == 1:
							h += Wt[o + k]
					if h > 0.5:
						# Haare: fallen nie, Lage egal (der Shader verwirft sie)
						ov[v] = Vector3.ZERO
						oc[v] = Color(1, 1, 1, 0)
						continue
				var tv := Vector3(Tt[v * 4], Tt[v * 4 + 1], Tt[v * 4 + 2]) if hat_t else Vector3.ZERO
				if je > 0 and Wt[o] >= 0.999 and Bt[o] < nk:
					# nur ein Knochen (haeufig): ohne Mischen
					var M: Transform3D = Kt[Bt[o]]
					p3 = M * V[v]
					if hat_n:
						n3 = M.basis * Nt[v]
					if hat_t:
						t3 = M.basis * tv
				else:
					for k in je:
						var w: float = Wt[o + k]
						var bi: int = Bt[o + k]
						if w <= 0.0 or bi >= nk:
							continue
						var M: Transform3D = Kt[bi]
						p3 += (M * V[v]) * w
						if hat_n:
							n3 += (M.basis * Nt[v]) * w
						if hat_t:
							t3 += (M.basis * tv) * w
				ov[v] = p3
				if hat_n:
					on[v] = n3.normalized()
				if hat_t:
					t3 = t3.normalized()
					ot[v * 4] = t3.x
					ot[v * 4 + 1] = t3.y
					ot[v * 4 + 2] = t3.z
					ot[v * 4 + 3] = Tt[v * 4 + 3]
				oc[v] = Ct[v] if hat_c else Color.WHITE
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = ov
			arr[Mesh.ARRAY_COLOR] = oc
			if hat_n:
				arr[Mesh.ARRAY_NORMAL] = on
			if hat_t:
				arr[Mesh.ARRAY_TANGENT] = ot
			for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
				if a[k] != null and not a[k].is_empty():
					arr[k] = a[k]
			fl_aus.append(arr)
			if e.schild:
				continue
			# Proben fuer die Keime (nur, was wirklich fallen kann)
			var schritt := maxi(1, nv / 1500)
			for i in range(0, nv, schritt):
				var q := ov[i]
				if oc[i].a < 0.5 or q.y > hals or q.y < fuss:
					continue
				if q.distance_to(hl) < HAND or q.distance_to(hr) < HAND:
					continue
				var tk := clampf((q - ka).dot(kab) / kab2, 0.0, 1.0)
				if q.distance_to(ka + kab * tk) < KLINGE:
					continue
				proben[0 if q.dot(sn) - taille > 0.0 else 1].append(q)
			# laengste Kante (Stichprobe): so weit reicht ein Dreieck ueber die Grenze seines Stuecks
			var idx = a[Mesh.ARRAY_INDEX]
			if idx != null and idx.size() >= 3:
				for t in range(0, idx.size() - 2, 3 * maxi(1, idx.size() / 9000)):
					if oc[idx[t]].a < 0.5 or oc[idx[t + 1]].a < 0.5 or oc[idx[t + 2]].a < 0.5:
						continue # Haare liegen bei 0
					var pa := ov[idx[t]]
					var pb := ov[idx[t + 1]]
					var pc := ov[idx[t + 2]]
					if (pa.y + pb.y + pc.y) / 3.0 < hals:
						kante = maxf(kante, maxf(pa.distance_to(pb), maxf(pb.distance_to(pc), pc.distance_to(pa))))
		aus.append(fl_aus)
	p.aus = aus
	p.punkte = gesamt_punkte
	p.kante = minf(kante, 0.12)
	p.gruppen = {1: _keime(proben[0], p.n[0], rng), 2: _keime(proben[1], p.n[1], rng)}
	p.ms = (Time.get_ticks_usec() - t0) / 1000.0

## Keime einer Haelfte: weitester Punkt zuerst (gleichmaessig verteilt), dazu zufaellige Groesse; je Stueck eine Kiste
## aus den Proben, die ihm am naechsten sind (Hintergrund)
func _keime(proben: PackedVector3Array, n: int, rng: RandomNumberGenerator) -> Dictionary:
	var dehn := Vector3(1.0, 1.0, QUER_DEHNUNG)
	n = mini(n, KEIME_MAX)
	if proben.size() < 40:
		return {"keime": PackedVector4Array([Vector4(0, 0, 0, 1)]), "anzahl": 0, "stuecke": []}
	var keime := PackedVector3Array()
	var gewicht := PackedFloat32Array()
	var best := PackedFloat32Array()
	best.resize(proben.size())
	best.fill(1e9)
	var akt := proben[rng.randi() % proben.size()]
	for s in n:
		keime.append(akt)
		gewicht.append(rng.randf_range(0.7, 1.45))
		var weit := -1.0
		var wi := 0
		for i in proben.size():
			var d := ((proben[i] - akt) * dehn).length_squared()
			if d < best[i]:
				best[i] = d
			if best[i] > weit:
				weit = best[i]
				wi = i
		akt = proben[wi]
	var lo := []
	var hi := []
	var zahl := PackedInt32Array()
	zahl.resize(n)
	for j in n:
		lo.append(Vector3.INF)
		hi.append(-Vector3.INF)
	for q in proben:
		var nah := 0
		var nah_d := INF
		for j in n:
			var d := ((q - keime[j]) * dehn).length() / gewicht[j]
			if d < nah_d:
				nah_d = d
				nah = j
		lo[nah] = (lo[nah] as Vector3).min(q)
		hi[nah] = (hi[nah] as Vector3).max(q)
		zahl[nah] += 1
	var stuecke := []
	for j in n:
		if zahl[j] >= 5:
			stuecke.append({"j": j, "lo": lo[j], "hi": hi[j]})
	var kv := PackedVector4Array()
	for j in KEIME_MAX:
		kv.append(Vector4(keime[j].x, keime[j].y, keime[j].z, gewicht[j]) if j < n else Vector4(0, 0, 0, 1))
	return {"keime": kv, "anzahl": n, "stuecke": stuecke}

## Material je Flaeche und Schnitt (alle Stuecke teilen Netz und Material, f_teil je Stueck als Instanzwert)
func _teil_mat(v: Dictionary, g: Dictionary, nr: int, x: MeshInstance3D, i: int) -> Material:
	var d: Dictionary = v.daten
	var m := _kopie(x.get_meta("ult")[i], _shader(true))
	m.set_shader_parameter("f_modus", 2.0)
	m.set_shader_parameter("f_oben_teil", 1.0 if nr == 1 else 0.0)
	for k in ["schnitt", "taille", "hals", "fuss", "hand_l", "hand_r", "klinge_a", "klinge_b", "kante"]:
		m.set_shader_parameter("f_" + k, d[k])
	m.set_shader_parameter("f_keime", g.keime)
	m.set_shader_parameter("f_anzahl", g.anzahl)
	m.set_shader_parameter("f_farbe", Vector3(_gold.r, _gold.g, _gold.b))
	v.mats_liste[nr].append(m)
	return m

## Die vorbereiteten Stuecke als Koerper anlegen (Kiste als Form), leicht nach aussen weg; der Schild im Ganzen
func _stuecke_fallen(nr: int, l: Dictionary, akte: Dictionary) -> void:
	var v := _vorb
	if not v.fertig:
		return
	var b := Basis(l.rechts, l.oben, l.vorn).orthonormalized()
	var weg: Vector3 = opfer.global_position - siegerin.global_position
	weg.y = 0.0
	weg = weg.normalized() if weg.length() > 0.01 else Vector3.ZERO
	var d: Dictionary = v.daten
	var rand: float = d.kante * QUER_DEHNUNG + VERZUG + 0.06
	var mats: Array = v.mats[nr]
	for ni in v.netze.size():
		if not v.infos[ni][2] or nr != 1:
			continue
		# Schild: faellt im Ganzen
		var am: ArrayMesh = v.netze[ni]
		var box := am.get_aabb()
		var mk := box.get_center()
		var rb := _koerper(l.mitte + b * mk, b)
		var form := BoxShape3D.new()
		form.size = (box.size * 0.9).max(Vector3(0.03, 0.03, 0.03))
		var cs := CollisionShape3D.new()
		cs.shape = form
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		for i in mats[ni].size():
			mi.set_surface_override_material(i, mats[ni][i])
		rb.add_child(mi)
		mi.transform = Transform3D(Basis(), -mk)
		var raus := b * Vector3(mk.x, 0.0, mk.z)
		raus.y = 0.0
		rb.linear_velocity = (raus.normalized() if raus.length() > 0.01 else b.z) * 0.9 + Vector3.UP * 0.6
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0
		akte.teile.append(rb)
	for st: Dictionary in d.gruppen[nr].stuecke:
		var mk: Vector3 = (st.lo + st.hi) * 0.5
		var gr: Vector3 = (st.hi - st.lo).max(Vector3(0.03, 0.03, 0.03))
		var rb := _koerper(l.mitte + b * mk, b)
		rb.mass = clampf(gr.x * gr.y * 6.0, 0.12, 0.6)
		var form := BoxShape3D.new()
		form.size = (gr * 0.85).max(Vector3(0.025, 0.025, 0.025))
		var cs := CollisionShape3D.new()
		cs.shape = form
		rb.add_child(cs)
		var klein := gr.length() < 0.22
		for ni in v.netze.size():
			if v.infos[ni][2]:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = v.netze[ni]
			for i in mats[ni].size():
				mi.set_surface_override_material(i, mats[ni][i])
			# Sichtbarkeit nur nach dem eigenen Bereich (das Netz ist das ganze Kleid)
			mi.custom_aabb = AABB(st.lo - Vector3.ONE * rand, st.hi - st.lo + Vector3.ONE * rand * 2.0)
			mi.set_instance_shader_parameter("f_teil", float(st.j))
			if klein:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # kleine Stuecke ohne Schatten
			rb.add_child(mi)
			mi.transform = Transform3D(Basis(), -mk)
		var raus := b * Vector3(mk.x, 0.0, mk.z)
		raus.y = 0.0
		raus = raus.normalized() if raus.length() > 0.01 else b.z
		rb.linear_velocity = raus * randf_range(0.5, 1.4) + Vector3.UP * randf_range(0.2, 1.0) + weg * 0.4
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * clampf(5.0 - gr.length() * 8.0, 1.5, 4.5)
		akte.teile.append(rb)

func _koerper(p: Vector3, b := Basis()) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = STUECK_EBENE
	rb.collision_mask = 1 # nur die Karte: die vielen kleinen Stuecke stossen sich nicht gegenseitig (spart Physik)
	rb.mass = 0.8
	rb.angular_damp = 1.2
	rb.linear_damp = 0.15
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.05
	rb.physics_material_override = pm
	get_parent().add_child(rb)
	rb.global_transform = Transform3D(b, p)
	rb.reset_physics_interpolation()
	# Die Kaempferinnen liegen auch auf Ebene 1: die Stuecke entstehen in ihr und sollen nicht herausgedrueckt werden
	for f in [opfer, siegerin]:
		if is_instance_valid(f) and f is PhysicsBody3D:
			rb.add_collision_exception_with(f)
	return rb

## Schild ohne Knochen (fest an der Hand): faellt im Ganzen, ohne Vorbereitung
func _schild_faellt(o: Node, sch: Node3D, akte: Dictionary) -> void:
	var mi := sch as MeshInstance3D
	if mi == null or mi.mesh == null or mi.skin:
		return
	var netz: Mesh = mi.mesh
	var xf := mi.global_transform
	var box := netz.get_aabb()
	var mitte := xf * box.get_center()
	var rb := _koerper(mitte, xf.basis.orthonormalized())
	var form := BoxShape3D.new()
	form.size = (box.size * xf.basis.get_scale() * 0.9).max(Vector3(0.03, 0.03, 0.03))
	var cs := CollisionShape3D.new()
	cs.shape = form
	rb.add_child(cs)
	var neu := MeshInstance3D.new()
	neu.mesh = netz
	for i in netz.get_surface_count():
		neu.set_surface_override_material(i, mi.get_active_material(i))
	rb.add_child(neu)
	neu.global_transform = xf
	var raus: Vector3 = mitte - o.global_position
	raus.y = 0.0
	rb.linear_velocity = raus.normalized() * 0.9 + Vector3.UP * 0.6
	rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0
	akte.teile.append(rb)
## Funken entlang der Schnittlinie, Klang, Lichtblitz
func _schnitt_effekt(o: Node, l: Dictionary, nr: int) -> void:
	var w := get_parent()
	FARBE.fuer(siegerin)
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
	FARBE.fuer(o)

func _exit_tree() -> void:
	for id in _aufgaben:
		WorkerThreadPool.wait_for_task_completion(id)
	_aufgaben.clear()

# ---------------------------------------------------------------- Shader
## Ruestungs-Shader der Ult plus Schnitt (live: oben weg) bzw. Stueck (teil: nur der eigene Bereich, beidseitig)
func _shader(teil: bool) -> Shader:
	var key := ("teil" if teil else "live") + FARBE.schluessel()
	if _shader_lager.has(key):
		return _shader_lager[key]
	var c: String = ULT.RUESTUNG
	var alt_frag := "void fragment() {\n"
	var alt_punkt := "void vertex() { lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;"
	if not alt_frag in c or not "EMISSION = licht;" in c or not alt_punkt in c:
		push_error("finisher.gd: Ruestungs-Shader der Ult hat sich geaendert")
	c = c.replace(alt_punkt, ZUSATZ + alt_punkt + (ZUSATZ_PUNKT if teil else ""))
	c = c.replace(alt_frag, alt_frag + ZUSATZ_FARBE)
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

const ZUSATZ := """uniform float f_modus = 0.0; instance uniform float f_teil = 0.0; uniform float f_oben_teil = 1.0;
uniform vec3 f_mitte; uniform vec3 f_rechts; uniform vec3 f_oben; uniform vec3 f_vorn;
uniform vec3 f_schnitt; uniform float f_taille = 0.0; uniform float f_hals = 0.3; uniform float f_fuss = -0.8;
uniform vec3 f_hand_l; uniform vec3 f_hand_r; uniform vec3 f_klinge_a; uniform vec3 f_klinge_b;
uniform vec4 f_keime[20]; uniform int f_anzahl = 0; uniform float f_kante = 0.05;
uniform float f_glut = 0.0; uniform vec3 f_farbe;
float f_strecke(vec3 p, vec3 a, vec3 b) { vec3 ab = b - a; float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0); return length(p - a - ab * t); }
"""

## Stueck: Punkte, die sicher zu einem anderen Stueck (oder zu Haaren, Kopf, Fuessen, der anderen Haelfte) gehoeren,
## werden ungueltig (NaN), ihre Dreiecke verwirft die Grafikkarte. Der Rand (laengste Kante + Rauschen) sorgt dafuer,
## dass jedes Dreieck mit einem sichtbaren Teil des Stuecks bleibt; den Rest verwirft fragment().
const ZUSATZ_PUNKT := """
	if (f_modus > 1.5) {
		float f_r = f_kante * 1.6 + 0.075;
		vec4 f_e = f_keime[clamp(int(f_teil + 0.5), 0, 19)];
		float f_eigen = (length((VERTEX - f_e.xyz) * vec3(1.0, 1.0, 1.6)) - f_r) / f_e.w;
		float f_sd = dot(VERTEX, f_schnitt) - f_taille;
		bool f_weg = COLOR.a < 0.5 || VERTEX.y > f_hals + f_r || VERTEX.y < f_fuss - f_r || (f_oben_teil > 0.5 ? f_sd < -(0.047 + f_kante) : f_sd > 0.047 + f_kante);
		for (int i = 0; i < f_anzahl; i++) {
			if (f_eigen > (length((VERTEX - f_keime[i].xyz) * vec3(1.0, 1.0, 1.6)) + f_r) / f_keime[i].w) { f_weg = true; }
		}
		if (f_weg) { VERTEX = vec3(uintBitsToFloat(0x7fc00000u)); }
	}
"""

## f_modus 1: lebende Huelle, oberhalb des Schnitts weg (ort -> Koerperachsen).
## f_modus 2: Stueck, lokal = Koerperkoordinaten beim Einfrieren; nur Gebiet des Keims f_teil (gewichteter Abstand mit
## Rauschen = unregelmaessige Risskanten), Haare (COLOR.a = 0), Kopf, Fuesse, Haende, Klinge und Haut fallen weg.
const ZUSATZ_FARBE := """	vec3 f_licht = vec3(0.0); bool f_innen = false;
	if (f_modus > 0.5) {
		vec3 f_k = lokal;
		if (f_modus < 1.5) { vec3 f_q = ort - f_mitte; f_k = vec3(dot(f_q, f_rechts), dot(f_q, f_oben), dot(f_q, f_vorn)); }
		float f_d = dot(f_k, f_schnitt) - f_taille + (rauschen(f_k * 13.0) - 0.5) * 0.06 + (rauschen(f_k * 37.0) - 0.5) * 0.025;
		if (f_modus < 1.5) {
			if (f_d > 0.0) discard;
			f_licht = f_farbe * exp(f_d * 45.0) * f_glut * 4.0;
		} else {
			if ((f_d > 0.0) != (f_oben_teil > 0.5) || COLOR.a < 0.5) discard;
			if (f_k.y > f_hals || f_k.y < f_fuss || distance(f_k, f_hand_l) < 0.10 || distance(f_k, f_hand_r) < 0.10 || f_strecke(f_k, f_klinge_a, f_klinge_b) < 0.07) discard;
			// Hautstellen der Ruestung (Arme, Oberschenkel ...) fallen nicht mit: nur Stoff und Ruestung liegen am Boden
			vec3 f_c = pow(clamp(texture(farbe_tex, UV).rgb * farbe.rgb, 0.0, 1.0), vec3(0.4545));
			float f_hi = max(f_c.r, max(f_c.g, f_c.b)); float f_lo = min(f_c.r, min(f_c.g, f_c.b));
			float f_sat = (f_hi - f_lo) / max(f_hi, 0.001); float f_ton = (f_c.g - f_c.b) / max(f_hi - f_lo, 0.001) / 6.0;
			if (f_c.r >= f_hi && f_c.g >= f_c.b && f_ton < 0.075 && f_sat > 0.12 && f_sat < 0.6 && f_hi > 0.3) discard;
			vec3 f_w = f_k + (vec3(rauschen(f_k * 11.0 + 1.7), rauschen(f_k * 11.0 + 5.3), rauschen(f_k * 11.0 + 9.1)) - 0.5) * 0.05
				+ (vec3(rauschen(f_k * 34.0 + 2.1), rauschen(f_k * 34.0 + 6.2), rauschen(f_k * 34.0 + 8.4)) - 0.5) * 0.018;
			float f_d1 = 1e5; float f_d2 = 1e5; float f_i = -1.0;
			for (int i = 0; i < f_anzahl; i++) {
				float d = length((f_w - f_keime[i].xyz) * vec3(1.0, 1.0, 1.6)) / f_keime[i].w;
				if (d < f_d1) { f_d2 = f_d1; f_d1 = d; f_i = float(i); } else if (d < f_d2) { f_d2 = d; }
			}
			if (abs(f_i - f_teil) > 0.5) discard;
			float f_n = min(abs(f_d), (f_d2 - f_d1) * 0.6);
			f_licht = f_farbe * (exp(-f_n * 70.0) * 1.3 + exp(-f_n * 240.0) * 1.8) * f_glut;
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
