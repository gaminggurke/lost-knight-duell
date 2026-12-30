extends Node3D
## Goldener Adler: erscheint einmal pro Runde an einer zufaelligen Stelle der Karte und kreist dort ruhig.
## Wer nah genug ist und F drueckt, rekrutiert ihn. Danach fliegt er der Besitzerin ueber der Schulter hinterher.
## Mit Y greift er ein einziges Mal an: er faengt goldenes Feuer, fliegt eine weite Kurve und stoesst von HINTEN
## auf den naechsten Gegner (ein Drittel der Leben). Wer sich rechtzeitig umdreht und das Schild hebt,
## laesst ihn am Schild zerprallen. Danach ist er weg bis zur naechsten Runde.
## Bogenschuetzinnen koennen einen angreifenden Adler abschiessen: ein Pfeiltreffer (pfeil.gd), er trudelt zu Boden.
## Online-Duell (sync gesetzt): Der Host bestimmt den Platz und wem er gehoert (der Gast fragt an). Der Angriff
## fliegt auf beiden Seiten; ob er trifft, am Schild zerprallt oder abgeschossen wird, entscheidet die Seite des Opfers.

const TON := preload("res://ton.gd")
const EFFEKTE := preload("res://effekte.gd")
const MODELL := "res://modelle/adler.glb"
const GROESSE := 1.05 # klein und unauffaellig: er soll versteckt sein (Modell ~1 m Spannweite)
const REICHWEITE := 2.5 # so nah muss man zum Rekrutieren sein
const KREIS := 0.55 # Radius, auf dem er ruhig kreist
const SCHWEBEN := 0.9 # so hoch kreist er ueber dem Boden (niedrig, hinter Mauern kaum zu sehen)
const RAND := 7.0 # er erscheint nur so nah am Rand der Karte, nie in der Mitte
const ABSTAND := 10.0 # Mindestabstand zur Spielerin beim Erscheinen
const KARTEN := preload("res://karten.gd") # Spielfeld und hoechster Boden (adler_hoehe) je Karte
const ANLAUF := 0.6 # Sekunden: Aufflammen und Steigen
const KURVE := 1.7 # Sekunden fuer die weite Kurve hinter den Gegner
const STURZ := 0.55 # Sekunden fuer den letzten Stoss von hinten
const WARNUNG := 0.5 # erst so kurz vor dem Aufprall wird das Opfer gewarnt (Schrift und Fluegelrauschen)
const GOLD := Color(1.0, 0.72, 0.22)

enum { WEG, WARTET, FOLGT, ANGRIFF, FERTIG, ABSTURZ }
const TREFF_RADIUS := 0.55 # so nah muss ein Pfeil an ihm vorbei, damit er trifft (Spannweite gut 1 m)

var zustand := WEG
var besitzer: Node = null # jede Kaempferin (spielerin.gd) kann ihn besitzen
var ziel: Node = null
var vogel: Node3D
var modell: Node3D
var netz: MeshInstance3D
var anim: AnimationPlayer
var glut: ShaderMaterial
var gold_haut: StandardMaterial3D # Gefieder wird beim Angriff zu glaenzendem Gold
var licht: OmniLight3D
var flammen: Array[CPUParticles3D] = []
var spitzen: Array[Node3D] = [] # Fluegelspitzen (BoneAttachment3D)
var spuren: Array = [] # Lichtschweife: [MeshInstance3D, ImmediateMesh, Punkte, Breite]
var warte := 0.5
var platz := Vector3.ZERO # Bodenpunkt, ueber dem er kreist
var winkel := 0.0
var zeit := 0.0
var pos := Vector3.ZERO
var geschw := Vector3.ZERO
var richtung := Vector3.FORWARD
var neigung := 0.0
var flattert := false
var flatter_zeit := 0.0 # Fluegelschlag zwischendurch, damit er lebendig wirkt
var flug_zeit := 0.0
var start_pos := Vector3.ZERO
var hoch_pos := Vector3.ZERO
var hinten := Vector3.BACK # Rueckseite des Gegners beim Abflug
var seite := Vector3.RIGHT
var sturz_von := Vector3.ZERO
var rauschen := 0.0
var nachlauf := 0.0
var glut_staerke := 0.0
var flaeche: Control
var hinweis_zeit := 0.0
var hinweis := ""
var schrift: Font
var sync: Node = null # Online-Duell (sync.gd), sonst null
var urteil := "" # Online: Ergebnis des Aufpralls von der Seite des Opfers
var angefragt := false # Online (Gast): Rekrutieren schon beim Host angefragt
var trudeln := 0.0 # Absturz: Drehung um die eigene Achse

# ---------------------------------------------------------------- Aufbau
func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # Bewegung laeuft in _process
	vogel = Node3D.new()
	vogel.name = "Vogel"
	add_child(vogel)
	modell = load(MODELL).instantiate()
	modell.scale = Vector3.ONE * GROESSE
	modell.position.y = 0.17 * GROESSE # Koerpermitte auf den Drehpunkt
	vogel.add_child(modell)
	for h in modell.find_children("*", "Node3D", true, false):
		if h.name.begins_with("Icosphere"): # Hilfskugel aus Blender gehoert nicht zum Adler
			h.visible = false
	netz = modell.find_children("*", "MeshInstance3D", true, false)[0]
	anim = modell.find_children("*", "AnimationPlayer", true, false)[0]
	for n in ["Fly", "Glide"]:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.play("Glide")
	# Goldene Glut ueber dem Gefieder, nur beim Angriff sichtbar
	glut = ShaderMaterial.new()
	glut.shader = _shader(GLUT)
	glut.set_shader_parameter("staerke", 0.0)
	var haut := netz.get_active_material(0) as BaseMaterial3D
	gold_haut = StandardMaterial3D.new()
	if haut:
		gold_haut.albedo_texture = haut.albedo_texture
		gold_haut.emission_texture = haut.albedo_texture
	gold_haut.albedo_color = Color(1.0, 0.68, 0.26)
	gold_haut.metallic = 0.9
	gold_haut.roughness = 0.32
	gold_haut.emission_enabled = true
	gold_haut.emission = Color(1.0, 0.46, 0.08)
	gold_haut.emission_energy_multiplier = 0.45
	licht = OmniLight3D.new()
	licht.light_color = Color(1.0, 0.74, 0.32)
	licht.light_energy = 0.0
	licht.omni_range = 7.0
	licht.visible = false
	vogel.add_child(licht)
	var skelett: Skeleton3D = modell.find_children("*", "Skeleton3D", true, false)[0]
	for k in ["wing_primaries_front_L", "wing_primaries_front_R"]:
		var b := BoneAttachment3D.new()
		b.bone_name = k
		skelett.add_child(b)
		spitzen.append(b)
	flammen.append(_flammen(vogel, 140, 0.30, 0.48))
	for b in spitzen:
		flammen.append(_flammen(b, 70, 0.06, 0.26))
	spuren.append(_spur(0.9))
	spuren.append(_spur(0.2))
	spuren.append(_spur(0.2))
	vogel.visible = false
	# Eigene Anzeige: Feld "Y Adler", Hinweis zum Rekrutieren, Warnung
	var ebene := CanvasLayer.new()
	add_child(ebene)
	flaeche = Control.new()
	flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flaeche.draw.connect(_malen)
	ebene.add_child(flaeche)
	schrift = ThemeDB.fallback_font

var _shader_lager := {}
func _shader(code: String) -> Shader:
	if not _shader_lager.has(code):
		var s := Shader.new()
		s.code = code
		_shader_lager[code] = s
	return _shader_lager[code]

func _spielerin() -> Node:
	return get_parent().get_node_or_null("Spielerin")

## Neue Runde: Adler weg, gleich danach erscheint er an einer neuen Stelle
func zuruecksetzen() -> void:
	zustand = WEG
	warte = 0.6
	besitzer = null
	ziel = null
	vogel.visible = false
	_glut_aus(true)
	for s in spuren:
		s[2].clear()
		s[1].clear_surfaces()
	hinweis_zeit = 0.0
	angefragt = false
	urteil = ""

# ---------------------------------------------------------------- Online-Duell
## Gast: der Host hat den Adler hier hingesetzt
func netz_platz(p: Vector3, w: float) -> void:
	platz = p
	winkel = w
	zustand = WARTET
	angefragt = false
	pos = _kreis_punkt()
	vogel.global_position = pos
	vogel.visible = true
	anim.play("Glide")

## Der Host hat entschieden, wem der Adler gehoert
func netz_besitz(wer: Node) -> void:
	if wer and zustand == WARTET:
		rekrutieren(wer)

## Der Adler einer anderen greift an (gleiche Flugbahn wie auf ihrer Seite). wen: die eigene Figur oder
## (mehr als zwei Spielerinnen) die Kopie einer dritten; null = die eigene
func netz_angriff(h: Vector3, se: Vector3, wen: Node = null) -> void:
	var s: Node = wen if wen else _spielerin()
	if zustand != FOLGT or s == null or not s.lebt() or not is_instance_valid(besitzer) or s == besitzer:
		return
	_los(s)
	hinten = h
	seite = se
	_aufflammen()

## Ergebnis des Aufpralls von der Seite des Opfers
func netz_urteil(r: String) -> void:
	urteil = r

# ---------------------------------------------------------------- Erscheinen
func _physics_process(delta: float) -> void:
	if zustand != WEG or (sync and not sync.host):
		return
	warte -= delta
	if warte > 0.0:
		return
	var p = _platz()
	if p == null:
		warte = 0.3
		return
	platz = p
	winkel = randf() * TAU
	zustand = WARTET
	pos = _kreis_punkt()
	vogel.global_position = pos
	vogel.visible = true
	anim.play("Glide")
	if sync:
		sync.adler_platz(platz, winkel)

## Zufaellige freie Stelle auf begehbarem Boden, auch auf den oberen Ebenen (Strahl von oben, Boden fuer Boden)
func _platz():
	var raum := get_world_3d().direct_space_state
	var s := _spielerin()
	var bester = null
	var beste_deckung := -1
	for versuch in 160:
		var zp := KARTEN.zufall()
		var x := zp.x
		var z := zp.z
		# nur in einem Streifen am Rand der Karte
		var zum_rand := KARTEN.zum_rand(zp)
		if zum_rand < 1.0 or (zum_rand > float(KARTEN.k().get("adler_rand", RAND)) and versuch < 150):
			continue
		var boeden: Array[Vector3] = []
		var oben := 32.0
		for i in 8:
			var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, oben, z), Vector3(x, -6.0, z), 1))
			if h.is_empty():
				break
			var hp: Vector3 = h.position
			if h.normal.y > 0.85 and hp.y > -0.5 and hp.y < float(KARTEN.k().adler_hoehe):
				boeden.append(hp)
			oben = hp.y - 0.05
		if boeden.is_empty():
			continue
		var p: Vector3 = boeden.pick_random()
		if s and (s.global_position.distance_to(p) < ABSTAND):
			continue
		if _frei(raum, p) and not _innen(raum, p + Vector3.UP * SCHWEBEN) and not _innen(raum, p + Vector3.UP * 0.4):
			# Versteckt: moeglichst viele Mauern in der Naehe (Strahlen in 8 Richtungen bis 6 m)
			var deckung := 0
			var m := p + Vector3.UP * (SCHWEBEN + 0.3)
			for i in 8:
				var r := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
				if not raum.intersect_ray(PhysicsRayQueryParameters3D.create(m, m + r * 6.0, 1)).is_empty():
					deckung += 1
			if deckung > beste_deckung:
				beste_deckung = deckung
				bester = p
	return bester

## Genug Platz zum Kreisen: Kopffreiheit, keine Wand im Kreis und Boden rundherum, auf dem man stehen kann
func _frei(raum: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var m := p + Vector3.UP * SCHWEBEN
	if not raum.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.2, p + Vector3.UP * (SCHWEBEN + 1.6), 1)).is_empty():
		return false
	for i in 8:
		var r := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		if not raum.intersect_ray(PhysicsRayQueryParameters3D.create(m, m + r * (KREIS + 1.3), 1)).is_empty():
			return false
		if i % 2 == 0:
			var u := p + r * 1.6 + Vector3.UP * 0.5
			var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(u, u + Vector3.DOWN * 1.2, 1))
			if h.is_empty() or h.normal.y < 0.8:
				return false
	return true

## Steckt der Punkt in einem geschlossenen Block der Karte (dicke Mauer, Decke, Felsen)? Die Kartenteile sind
## hohle Huellen mit Kollision auf beiden Seiten. Von innen trifft jeder Strahl zuerst eine Rueckseite: dann
## liegt der erste Treffer naeher als der erste Treffer, der nur Vorderseiten zaehlt (oder der fehlt ganz).
## Draussen und in Hallen gibt es solche Rueckseiten-Treffer so gut wie nie (gemessen: 0), innen 9 bis 26 von 26.
func _innen(raum: PhysicsDirectSpaceState3D, m: Vector3) -> bool:
	var rueck := 0
	for el in [-0.6, 0.0, 0.6]:
		for i in 8:
			var w := TAU * (i + (0.5 if el != 0.0 else 0.0)) / 8.0
			if _rueckseite(raum, m, Vector3(cos(w) * cos(el), sin(el), sin(w) * cos(el))):
				rueck += 1
				if rueck >= 3:
					return true
	for d in [Vector3.UP, Vector3.DOWN]:
		if _rueckseite(raum, m, d):
			rueck += 1
	return rueck >= 3

func _rueckseite(raum: PhysicsDirectSpaceState3D, m: Vector3, d: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(m, m + d * 80.0, 1)
	var h := raum.intersect_ray(q)
	if h.is_empty():
		return false
	q.hit_back_faces = false
	var v := raum.intersect_ray(q)
	return v.is_empty() or v.position.distance_to(m) > h.position.distance_to(m) + 0.01

func _kreis_punkt() -> Vector3:
	return platz + Vector3(cos(winkel) * KREIS, SCHWEBEN + 0.12 * sin(zeit * 0.9), sin(winkel) * KREIS)

# ---------------------------------------------------------------- Steuerung
func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var s := _spielerin()
	if s == null or not s.steuerbar or not s.lebt() or s.eingefroren():
		return
	# keycode = Beschriftung der Taste, passt so auch auf der deutschen Tastatur
	if ev.keycode == KEY_F and zustand == WARTET and _nah(s):
		if sync and not sync.host:
			if not angefragt:
				angefragt = true
				sync.adler_anfragen()
		elif rekrutieren(s) and sync:
			sync.adler_besitzerin(true)
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_Y and zustand == FOLGT and besitzer == s:
		if angreifen() and sync:
			sync.adler_angriff(hinten, seite)
		get_viewport().set_input_as_handled()

func _nah(s: Node) -> bool:
	var a: Vector3 = s.global_position + Vector3.UP * 1.0
	var d := pos - a
	return Vector2(d.x, d.z).length() < REICHWEITE and absf(d.y) < 2.6

## Adler gehoert ab jetzt dieser Kaempferin
func rekrutieren(wer: Node) -> bool:
	if zustand != WARTET or wer == null or not wer.lebt():
		return false
	besitzer = wer
	zustand = FOLGT
	flatter_zeit = 1.6
	TON.ort("fluegel", pos, -2.0, 0.85)
	TON.ort("q_bereit", pos, -10.0, 1.25, 0.0)
	_federn(pos, Vector3.UP, 10, 2.0, 1.4)
	if wer == _spielerin():
		var hud = get_parent().get("hud")
		if hud:
			hud.melden("Goldener Adler", "Er gehört jetzt dir. Drücke Y: Er stößt von hinten auf den Gegner.")
	return true

## Greift er gerade diese Kaempferin an? (Uebungsgegnerin: dann lieber abschiessen)
func greift_an(wen: Node) -> bool:
	return zustand == ANGRIFF and ziel == wen and vogel.visible

## Ein echter Pfeil (pfeil.gd) fliegt von a nach b. Trifft er den angreifenden Adler (nicht den eigenen), stuerzt der ab.
## Online meldet das die Seite des Opfers der Besitzerin. Antwort: getroffen?
func pfeil(a: Vector3, b: Vector3, von: Node) -> bool:
	if zustand != ANGRIFF or not vogel.visible or von == besitzer or not is_instance_valid(besitzer):
		return false
	var d := b - a
	var t := clampf((pos - a).dot(d) / maxf(d.length_squared(), 1e-8), 0.0, 1.0)
	var p := a + d * t
	if p.distance_to(pos) > TREFF_RADIUS:
		return false
	if sync:
		sync.adler_urteil("ab")
	_abschuss(p, d.normalized() if d.length() > 0.001 else Vector3.DOWN)
	if von == _spielerin():
		_melden("Adler abgeschossen!")
	return true

## Von einem Pfeil getroffen: Federn und Funken, die Glut erlischt, er trudelt zu Boden
func _abschuss(p: Vector3, r: Vector3) -> void:
	TON.ort("treffer_schwer", p, -2.0, 1.35)
	TON.ort("q_bersten", p, -8.0, 1.6, 0.0)
	TON.ort("fluegel", p, 0.0, 0.6)
	_stern(p, 2.4, 0.35)
	_kugelwelle(p, 1.8, 0.3)
	_federn(p, r, 34, 4.5, 2.4)
	_funken_kugel(p, 36, 6.0)
	EFFEKTE.funken(get_parent(), p, -r, Color(1.0, 0.75, 0.3), 24, 10.0, 50.0)
	_blitz(p, 5.0, 6.0, 0.35)
	if besitzer == _spielerin():
		_melden("Dein Adler wurde abgeschossen")
	zustand = ABSTURZ
	flug_zeit = 0.0
	trudeln = 0.0
	geschw = geschw.limit_length(6.0) * 0.4 + r * 2.5 + Vector3.UP * 1.5
	for f in flammen:
		f.emitting = false
	var tw := create_tween()
	tw.tween_property(self, "glut_staerke", 0.0, 0.6)
	tw.parallel().tween_property(licht, "light_energy", 0.0, 0.6)
	anim.play("Fly", 0.1)
	flattert = true
	anim.speed_scale = 2.4

## Absturz: faellt trudelnd, beim Aufschlag ein Wolke aus Federn, dann ist er weg bis zur naechsten Runde
func _absturz_takt(delta: float) -> void:
	flug_zeit += delta
	var alt := pos
	geschw += Vector3.DOWN * 15.0 * delta
	pos += geschw * delta
	trudeln += delta * (7.0 + flug_zeit * 6.0)
	var flach := Vector3(richtung.x, 0.0, richtung.z)
	flach = flach.normalized() if flach.length() > 0.05 else Vector3.FORWARD
	var b := Basis.looking_at(flach, Vector3.UP) * Basis(Vector3.RIGHT, -0.5 - minf(flug_zeit, 1.0) * 0.6) * Basis(Vector3.BACK, trudeln)
	vogel.global_transform = Transform3D(b, pos)
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(alt, pos + Vector3.DOWN * 0.12, 1))
	if not h.is_empty() or flug_zeit > 3.0 or pos.y < -8.0:
		var p: Vector3 = h.position if not h.is_empty() else pos
		var n: Vector3 = h.normal if not h.is_empty() else Vector3.UP
		TON.ort("landung", p, -6.0, 1.3)
		_federn(p, n, 18, 2.5, 1.8)
		_funken_kugel(p, 24, 3.5)
		_bodenring(p, 1.6)
		zustand = FERTIG
		vogel.visible = false
		_glut_aus(true)

## Taste Y: einmaliger Angriff auf den naechsten Gegner
func angreifen() -> bool:
	if zustand != FOLGT or not is_instance_valid(besitzer) or not besitzer.lebt():
		return false
	var z := _ziel_suchen()
	if z == null:
		_melden("Kein Gegner in Sicht")
		return false
	_los(z)
	# Rueckseite des Gegners jetzt festlegen, waehrend des Flugs folgt er nur noch der Position
	var vor: Vector3 = ziel.modell.global_basis.z
	vor.y = 0.0
	hinten = -vor.normalized() if vor.length() > 0.01 else Vector3.BACK
	seite = hinten.cross(Vector3.UP).normalized()
	var zu: Vector3 = start_pos - ziel.global_position
	if absf(zu.dot(seite)) > 0.5:
		seite *= signf(zu.dot(seite))
	elif randf() < 0.5:
		seite = -seite
	_aufflammen()
	return true

func _los(z: Node) -> void:
	ziel = z
	zustand = ANGRIFF
	flug_zeit = 0.0
	nachlauf = 0.0
	rauschen = 0.0
	urteil = ""
	start_pos = pos
	hoch_pos = pos + Vector3.UP * 3.2 - _vorn(besitzer) * 0.8

func _ziel_suchen() -> Node:
	var liste: Array = get_tree().get_nodes_in_group("gegner").duplicate()
	var s := _spielerin()
	if s and not s in liste:
		liste.append(s)
	var bester: Node = null
	var weite := INF
	for g in liste:
		if g == besitzer or not is_instance_valid(g) or not g.has_method("treffer") or not g.lebt() or not g.sichtbar():
			continue
		var d: float = g.global_position.distance_to(besitzer.global_position)
		if d < weite:
			weite = d
			bester = g
	return bester

## Blickrichtung einer Kaempferin (flach). Bei der eigenen Spielerin zaehlt die Kamera.
func _vorn(k: Node) -> Vector3:
	if k == _spielerin():
		return Vector3(-sin(k.kamera_yaw), 0, -cos(k.kamera_yaw))
	var v: Vector3 = k.modell.global_basis.z
	v.y = 0.0
	return v.normalized() if v.length() > 0.01 else Vector3.FORWARD

func _melden(t: String) -> void:
	hinweis = t
	hinweis_zeit = 1.8

# ---------------------------------------------------------------- Bewegung
func _process(delta: float) -> void:
	zeit += delta
	hinweis_zeit = maxf(0.0, hinweis_zeit - delta)
	flaeche.queue_redraw()
	if zustand in [WEG, FERTIG]:
		_spuren_zeichnen(delta, false)
		return
	if zustand != WARTET and not is_instance_valid(besitzer):
		zuruecksetzen()
		return
	if zustand == ABSTURZ:
		_absturz_takt(delta)
		_spuren_zeichnen(delta, false)
		glut.set_shader_parameter("staerke", glut_staerke)
		return
	var blick := richtung
	var schlagen := false
	match zustand:
		WARTET:
			winkel += delta * 0.6
			var neu := _kreis_punkt()
			geschw = (neu - pos) / maxf(delta, 0.0001)
			pos = neu
			flatter_zeit -= delta
			if flatter_zeit < -randf_range(3.0, 6.0):
				flatter_zeit = 1.2
			schlagen = flatter_zeit > 0.0
		FOLGT:
			var soll := _schulter()
			# weich nachgefuehrt (gedaempfte Feder)
			geschw += ((soll - pos) * 26.0 - geschw * 9.0) * delta
			pos += geschw * delta
			var weg := soll.distance_to(pos)
			flatter_zeit -= delta
			if flatter_zeit < -randf_range(3.0, 5.0):
				flatter_zeit = 1.0
			schlagen = geschw.length() > 2.2 or weg > 0.8 or geschw.y > 0.6 or flatter_zeit > 0.0
			blick = _vorn(besitzer)
		ANGRIFF:
			schlagen = _angriff_takt(delta)
	_ausrichten(delta, blick)
	if schlagen != flattert:
		flattert = schlagen
		anim.play("Fly" if schlagen else "Glide", 0.35)
	anim.speed_scale = (1.5 if zustand == ANGRIFF else 1.15) if flattert else 1.0
	_spuren_zeichnen(delta, zustand == ANGRIFF)
	glut.set_shader_parameter("staerke", glut_staerke)

## Platz schraeg hinter und ueber der rechten Schulter, nie in einer Wand
func _schulter() -> Vector3:
	var t: Vector3 = besitzer.get_global_transform_interpolated().origin
	var vor := _vorn(besitzer)
	var rechts := Vector3(-vor.z, 0, vor.x)
	var kopf := t + Vector3.UP * 1.5
	var soll := t + rechts * 1.45 + vor * 0.1 + Vector3.UP * (2.55 + 0.10 * sin(zeit * 1.7))
	# Rueckt die Kamera (Decke, Wand) nah heran, weicht er nach oben/aussen aus, damit er nicht davor haengt
	var k := get_viewport().get_camera_3d()
	if k and besitzer == _spielerin() and k == besitzer.kamera:
		var weg := soll - k.global_position
		if weg.length() < 2.2:
			soll = k.global_position + (weg.normalized() if weg.length() > 0.01 else rechts) * 2.2
	var q := PhysicsRayQueryParameters3D.create(kopf, soll, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty():
		var hp: Vector3 = h.position
		soll = kopf + (soll - kopf).normalized() * maxf(0.0, kopf.distance_to(hp) - 0.4)
	return soll

## Nase in Flugrichtung, in Kurven legt er sich schraeg
func _ausrichten(delta: float, blick: Vector3) -> void:
	var v := geschw.length()
	var will := blick
	if v > 1.2:
		will = geschw / v
		will.y = clampf(will.y, -0.8, 0.8)
	elif zustand == WARTET:
		will = Vector3(-sin(winkel), 0, cos(winkel))
	will = will.normalized()
	var alt := richtung
	richtung = richtung.slerp(will, 1.0 - exp(-(9.0 if zustand == ANGRIFF else 5.0) * delta)).normalized()
	var dreh := Vector2(alt.x, alt.z).angle_to(Vector2(richtung.x, richtung.z)) / maxf(delta, 0.0001)
	var soll_neigung := clampf(-dreh * maxf(v, 2.5) * 0.11, -1.1, 1.1)
	neigung = lerpf(neigung, soll_neigung, 1.0 - exp(-5.0 * delta))
	var b := Basis.looking_at(richtung, Vector3.UP) * Basis(Vector3(0, 0, 1), neigung)
	vogel.global_transform = Transform3D(b, pos)
	var k := get_viewport().get_camera_3d()
	modell.visible = k == null or k.global_position.distance_to(pos) > 1.1

# ---------------------------------------------------------------- Angriff
func _ziel_punkt() -> Vector3:
	return ziel.get_global_transform_interpolated().origin + Vector3.UP * 1.15

func _bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return a * u * u * u + b * 3.0 * u * u * t + c * 3.0 * u * t * t + d * t * t * t

## Letzte halbe Sekunde vor dem Aufprall: jetzt darf das Opfer es merken.
## Bogenschuetzinnen haben kein Schild: sie werden sofort gewarnt, sobald die andere Y drueckt (abschiessen oder ausweichen).
func _warnen() -> bool:
	if is_instance_valid(ziel) and ziel.get("bogen") != null:
		return true
	return flug_zeit >= ANLAUF + KURVE + STURZ - WARNUNG

## Ablauf des Angriffs. Antwort: schlaegt er gerade mit den Fluegeln?
func _angriff_takt(delta: float) -> bool:
	if urteil == "ab":
		# Online: auf der Seite des Opfers abgeschossen
		_abschuss(pos, geschw.normalized() if geschw.length() > 0.1 else Vector3.DOWN)
		return false
	flug_zeit += delta
	if not is_instance_valid(ziel) or not ziel.lebt():
		_verpuffen()
		return false
	var t_ziel := _ziel_punkt()
	var neu := pos
	var schlagen := true
	# Wind und Fluegel hoerbar machen. Fuer das Opfer erst kurz vor dem Aufprall, sonst kann es zu leicht blocken.
	rauschen -= delta
	if rauschen <= 0.0 and (ziel != _spielerin() or _warnen()):
		rauschen = 0.32
		TON.ort("fluegel", pos, -1.0, 0.75)
		TON.ort("schwung_schwer", pos, -5.0, 0.7, 0.05)
	var weite := clampf(start_pos.distance_to(t_ziel) * 0.2, 1.0, 1.6)
	var hinter := t_ziel + hinten * 4.5 * weite + Vector3.UP * 1.6
	if flug_zeit < ANLAUF:
		# Aufflammen und steil nach oben
		var k := flug_zeit / ANLAUF
		neu = start_pos.lerp(hoch_pos, 1.0 - pow(1.0 - k, 2.0))
	elif flug_zeit < ANLAUF + KURVE:
		# Weite Kurve seitlich herum, bis er genau hinter dem Gegner ist
		var k := (flug_zeit - ANLAUF) / KURVE
		k = k * k * (3.0 - 2.0 * k) * 0.6 + k * 0.4
		var b1 := hoch_pos + seite * 6.0 * weite + Vector3.UP * 3.0
		var b2 := hinter + hinten * 4.5 * weite + seite * 3.0 * weite + Vector3.UP * 3.0
		neu = _bezier(hoch_pos, b1, b2, hinter, k)
		schlagen = k < 0.25 or k > 0.85
		sturz_von = neu
	else:
		# Stoss von hinten, folgt dem Gegner bis zum Aufprall
		if nachlauf == 0.0:
			nachlauf = 0.0001
			TON.ort("q_grosser_pfeil", pos, 0.0, 0.85, 0.0)
			TON.ort("seele", pos, -6.0, 1.7, 0.0)
		var k := clampf((flug_zeit - ANLAUF - KURVE) / STURZ, 0.0, 1.0)
		neu = sturz_von.lerp(t_ziel, k * k * (1.4 - 0.4 * k))
		schlagen = false
		if pos.distance_to(t_ziel) < 0.75 or k >= 1.0:
			neu = t_ziel + (pos - t_ziel).normalized() * 0.6 if pos.distance_to(t_ziel) > 0.01 else t_ziel
			if _aufprall(neu, delta):
				return false
	geschw = (neu - pos) / maxf(delta, 0.0001)
	pos = neu
	return schlagen

## Aufprall auf den Gegner. Antwort: ist der Adler fertig?
func _aufprall(p: Vector3, delta: float) -> bool:
	var r := ""
	if sync and ziel != _spielerin():
		# Online, Adler der eigenen Figur: das Opfer entscheidet auf seiner Seite, bis dahin dranbleiben
		if urteil == "":
			nachlauf += delta
			if nachlauf < 2.0:
				return false
			_verpuffen()
			return true
		r = urteil
	else:
		if sync:
			sync.angreifer_merken(besitzer) # fuer den Kill, falls sie daran stirbt
		r = ziel.treffer(p, int(ziel.MAX_LEBEN / 3.0), 1.0)
		if r == "nichts" and ziel.lebt():
			# Gerade geschuetzt (kurz nach einem Treffer): noch einen Moment dranbleiben
			nachlauf += delta
			if nachlauf < 1.2:
				return false
		if sync:
			sync.adler_urteil(r)
	var zu: Vector3 = (p - _ziel_punkt())
	zu = zu.normalized() if zu.length() > 0.01 else -hinten
	if r == "geblockt":
		_zerprallen(p, zu)
	else:
		_einschlag(p, -zu)
	zustand = FERTIG
	vogel.visible = false
	_glut_aus(true)
	return true

# ---------------------------------------------------------------- Effekte
const GLUT := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform float staerke = 0.0;
varying vec3 lp;
float h3(vec3 p) { return fract(sin(p.x * 127.1 + p.y * 311.7 + p.z * 74.7) * 43758.5453); }
float wert(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	lp = VERTEX;
	VERTEX += NORMAL * 0.012 * staerke;
}
void fragment() {
	float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = wert(lp * 26.0 + vec3(0.0, -TIME * 7.0, TIME * 2.0)) * 0.6 + wert(lp * 63.0 + vec3(0.0, -TIME * 12.0, 0.0)) * 0.4;
	float k = pow(r, 2.0) * (0.6 + 1.2 * n) + 0.06 * n;
	vec3 c = mix(vec3(1.0, 0.36, 0.03), vec3(1.0, 0.78, 0.30), clamp(k, 0.0, 1.0));
	ALBEDO = c * k * 1.25 * staerke;
}"""

const SCHWEIF := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float quer = 1.0 - abs(UV.y * 2.0 - 1.0);
	float alter = clamp(UV.x, 0.0, 1.0);
	float kern = pow(quer, 5.0);
	vec3 c = mix(vec3(1.0, 0.40, 0.04), vec3(1.0, 0.78, 0.36), kern);
	float flimmer = 0.9 + 0.1 * sin(UV.x * 9.0 - TIME * 14.0);
	float rand_ = smoothstep(0.0, 0.08, alter); // vorn am Vogel weich einblenden
	ALBEDO = c * (pow(quer, 2.0) * 0.55 + kern * 0.8) * pow(1.0 - alter, 1.5) * rand_ * flimmer * COLOR.a;
}"""

func _aufflammen() -> void:
	vogel.visible = true
	netz.material_override = gold_haut
	netz.material_overlay = glut
	licht.visible = true
	var tw := create_tween()
	tw.tween_property(self, "glut_staerke", 1.0, 0.35)
	tw.parallel().tween_property(licht, "light_energy", 3.5, 0.35)
	for f in flammen:
		f.emitting = true
	TON.ort("q_laden", pos, -2.0, 1.35, 0.0)
	TON.ort("seele", pos, -4.0, 1.9, 0.0)
	TON.ort("fluegel", pos, 0.0, 0.7)
	_stern(pos, 2.2, 0.45)
	_kugelwelle(pos, 2.6, 0.45)
	_funken_kugel(pos, 40, 6.0)

func _glut_aus(sofort: bool) -> void:
	for f in flammen:
		f.emitting = false
	if sofort:
		glut_staerke = 0.0
		licht.light_energy = 0.0
		licht.visible = false
		netz.material_overlay = null
		netz.material_override = null
		glut.set_shader_parameter("staerke", 0.0)

## Ziel verschwunden (tot, Runde vorbei): goldener Lichtstoss, sonst nichts
func _verpuffen() -> void:
	_funken_kugel(pos, 50, 5.0)
	_stern(pos, 2.0, 0.4)
	_federn(pos, Vector3.UP, 16, 3.0, 1.8)
	zustand = FERTIG
	vogel.visible = false
	_glut_aus(true)

## Am Schild zerprallt: goldene Federn und Splitter, Lichtstoss, Ring und Stern
func _zerprallen(p: Vector3, n: Vector3) -> void:
	var wo := get_parent()
	TON.ort("krach", p, -2.0, 1.1)
	TON.ort("q_bersten", p, -4.0, 1.35, 0.0)
	TON.ort("treffer_schwer", p, -4.0, 1.25)
	_stern(p, 4.2, 0.55)
	_ring_senkrecht(p + n * 0.1, n, 3.2, 0.5)
	_kugelwelle(p, 3.4, 0.4)
	_federn(p, n, 44, 7.5, 2.6)
	_splitter(p, n, 36)
	_funken_kugel(p, 60, 9.0)
	EFFEKTE.funken(wo, p, n, Color(1.0, 0.78, 0.3), 40, 13.0, 70.0)
	_blitz(p, 9.0, 9.0, 0.6)
	_bodenring(p, 3.0)
	if ziel:
		ziel.wucht = maxf(ziel.wucht, 3.2)
		ziel.halt(0.12)

## Treffer von hinten: wuchtiger goldener Einschlag
func _einschlag(p: Vector3, r: Vector3) -> void:
	var wo := get_parent()
	TON.ort("treffer_schwer", p, 0.0, 0.9)
	TON.ort("e_aufprall", p, -4.0, 1.2, 0.0)
	TON.ort("krach", p, -6.0, 0.9)
	_stern(p, 3.6, 0.5)
	_kugelwelle(p, 3.0, 0.45)
	_ring_senkrecht(p, r, 2.6, 0.45)
	_feuerball(p, r)
	_federn(p, r, 26, 5.5, 2.2)
	_funken_kugel(p, 50, 8.0)
	EFFEKTE.funken(wo, p, r, Color(1.0, 0.70, 0.25), 36, 14.0, 45.0)
	_blitz(p, 8.0, 8.0, 0.55)
	_bodenring(p, 2.6)
	if ziel:
		ziel.wucht = maxf(ziel.wucht, 3.6)
		ziel.halt(0.10)

## Weicher runder Lichtpunkt als Partikelbild
var _rund: GradientTexture2D
func _rund_bild() -> GradientTexture2D:
	if _rund == null:
		_rund = GradientTexture2D.new()
		_rund.fill = GradientTexture2D.FILL_RADIAL
		_rund.fill_from = Vector2(0.5, 0.5)
		_rund.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.add_point(0.4, Color(1, 1, 1, 0.45))
		g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		_rund.gradient = g
	return _rund

## Goldene Feder als Bild (einmal gemalt)
var _feder: ImageTexture
func _feder_bild() -> ImageTexture:
	if _feder == null:
		var b := 32
		var h := 128
		var bild := Image.create(b, h, false, Image.FORMAT_RGBA8)
		for y in h:
			var v := float(y) / (h - 1) # 0 Spitze, 1 Kiel
			var w := pow(sin(PI * clampf(v * 1.12, 0.0, 1.0)), 0.55) * (1.0 - 0.25 * v) * 0.92
			for x in b:
				var u := (x - (b - 1) * 0.5) / ((b - 1) * 0.5)
				var a := 0.0
				var hell := 0.8
				if absf(u) < w:
					a = smoothstep(w, w - 0.12, absf(u))
					# Aeste der Feder, schraeg nach aussen
					a *= 0.72 + 0.28 * sin((v * 46.0 + absf(u) * 9.0))
					hell = 0.75 + 0.25 * absf(u)
				if absf(u) < 0.07 and v > 0.04:
					a = 1.0
					hell = 1.0
				bild.set_pixel(x, y, Color(hell, hell, hell, clampf(a, 0.0, 1.0)))
		_feder = ImageTexture.create_from_image(bild)
	return _feder

func _flammen(an: Node3D, menge: int, radius: float, groesse: float) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.emitting = false
	f.amount = menge
	f.lifetime = 0.5
	f.local_coords = false
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = radius
	f.direction = Vector3.UP
	f.spread = 60.0
	f.initial_velocity_min = 0.3
	f.initial_velocity_max = 1.4
	f.gravity = Vector3(0, 2.5, 0)
	f.damping_min = 1.0
	f.damping_max = 2.0
	f.scale_amount_min = 0.6
	f.scale_amount_max = 1.4
	var ku := Curve.new()
	ku.add_point(Vector2(0, 0.5))
	ku.add_point(Vector2(0.25, 1.0))
	ku.add_point(Vector2(1, 0.0))
	f.scale_amount_curve = ku
	var g := Gradient.new()
	g.set_color(0, Color(1.3, 0.95, 0.4, 0.55))
	g.add_point(0.35, Color(1.2, 0.5, 0.08, 0.45))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.1, 0.0, 0.0))
	f.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _rund_bild()
	m.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	q.material = m
	f.mesh = q
	an.add_child(f)
	return f

func _teile(p: Vector3, menge: int, lebenszeit: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = menge
	c.lifetime = lebenszeit
	c.local_coords = false
	add_child(c)
	c.global_position = p
	c.finished.connect(c.queue_free)
	return c

## Goldene Federn, die trudelnd herabsinken
func _federn(p: Vector3, r: Vector3, menge: int, tempo: float, dauer: float) -> void:
	var c := _teile(p, menge, dauer)
	c.lifetime_randomness = 0.4
	c.direction = r
	c.spread = 75.0
	c.initial_velocity_min = tempo * 0.3
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -2.2, 0)
	c.damping_min = 3.0
	c.damping_max = 5.0
	c.angle_min = 0.0
	c.angle_max = 360.0
	c.angular_velocity_min = -360.0
	c.angular_velocity_max = 360.0
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.3
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(0.75, 1))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	var g := Gradient.new()
	g.set_color(0, Color(1.7, 1.15, 0.42, 1.0))
	g.add_point(0.2, Color(1.15, 0.72, 0.2, 1.0))
	g.set_color(g.get_point_count() - 1, Color(0.95, 0.55, 0.12, 0.0))
	c.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _feder_bild()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.34)
	q.material = m
	c.mesh = q
	c.emitting = true

## Scharfe goldene Splitter
func _splitter(p: Vector3, r: Vector3, menge: int) -> void:
	var c := _teile(p, menge, 0.9)
	c.direction = r
	c.spread = 80.0
	c.initial_velocity_min = 5.0
	c.initial_velocity_max = 13.0
	c.gravity = Vector3(0, -14.0, 0)
	c.damping_min = 1.0
	c.damping_max = 3.0
	c.angle_min = 0.0
	c.angle_max = 360.0
	c.angular_velocity_min = -720.0
	c.angular_velocity_max = 720.0
	c.particle_flag_rotate_y = true
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.78, 0.35)
	m.metallic = 1.0
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.15)
	m.emission_energy_multiplier = 2.5
	var k := PrismMesh.new()
	k.size = Vector3(0.05, 0.14, 0.02)
	k.material = m
	c.mesh = k
	c.emitting = true

## Leuchtende Funkenkugel nach allen Seiten
func _funken_kugel(p: Vector3, menge: int, tempo: float) -> void:
	var c := _teile(p, menge, 0.7)
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = tempo * 0.3
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -4.0, 0)
	c.damping_min = 3.0
	c.damping_max = 6.0
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.2
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.color = Color(1.7, 1.0, 0.32)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _rund_bild()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.075
	q.material = m
	c.mesh = q
	c.emitting = true

## Goldener Feuerball beim Einschlag
func _feuerball(p: Vector3, r: Vector3) -> void:
	var c := _teile(p, 40, 0.65)
	c.direction = r
	c.spread = 100.0
	c.initial_velocity_min = 1.0
	c.initial_velocity_max = 5.0
	c.gravity = Vector3(0, 2.0, 0)
	c.damping_min = 4.0
	c.damping_max = 7.0
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.25
	c.scale_amount_min = 0.7
	c.scale_amount_max = 1.6
	var ku := Curve.new()
	ku.add_point(Vector2(0, 0.4))
	ku.add_point(Vector2(0.2, 1.0))
	ku.add_point(Vector2(1, 0.2))
	c.scale_amount_curve = ku
	var g := Gradient.new()
	g.set_color(0, Color(1.8, 1.25, 0.5, 0.9))
	g.add_point(0.35, Color(1.5, 0.6, 0.08, 0.7))
	g.set_color(g.get_point_count() - 1, Color(0.4, 0.08, 0.0, 0.0))
	c.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _rund_bild()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.7
	q.material = m
	c.mesh = q
	c.emitting = true

func _blitz(p: Vector3, staerke: float, weite: float, dauer: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.28)
	l.light_energy = staerke
	l.omni_range = weite
	add_child(l)
	l.global_position = p
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, dauer).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(l.queue_free)

## Flaeche mit eigenem Shader, laeuft von t = 0 bis 1 und verschwindet
func _platte(p: Vector3, groesse: float, code: String, dauer: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = _shader(code)
	m.set_shader_parameter("t", 0.0)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	var i := MeshInstance3D.new()
	i.mesh = q
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	i.global_position = p
	var tw := i.create_tween()
	tw.tween_method(func(x): m.set_shader_parameter("t", x), 0.0, 1.0, dauer)
	tw.tween_callback(i.queue_free)
	return i

const STERN := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float t = 0.0;
void vertex() {
	// immer zur Kamera gedreht
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float g = mix(0.25, 1.0, 1.0 - pow(1.0 - t, 3.0));
	float strahlen = pow(abs(cos(a * 2.0)), 60.0) + 0.55 * pow(abs(cos(a * 2.0 + 0.785)), 90.0);
	float stern = strahlen * smoothstep(g, 0.0, r);
	float kern = exp(-r * r / (0.02 + 0.05 * g));
	float hof = exp(-r * 4.0 / g) * 0.5;
	float aus = pow(clamp(1.0 - t, 0.0, 1.0), 1.4);
	vec3 c = mix(vec3(1.0, 0.48, 0.06), vec3(1.0, 0.84, 0.48), clamp(kern + stern * 0.4, 0.0, 1.0));
	ALBEDO = c * (stern * 1.5 + kern * 1.7 + hof * 0.8) * aus;
}"""

const WELLE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float t = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float R = 1.0 - pow(1.0 - t, 2.5);
	float f = exp(-pow((r - R * 0.92) * (12.0 - 5.0 * t), 2.0));
	float innen = smoothstep(R - 0.6, R, r) * step(r, R) * 0.3;
	ALBEDO = mix(vec3(1.0, 0.45, 0.06), vec3(1.0, 0.80, 0.42), f) * (f * 1.1 + innen) * pow(clamp(1.0 - t, 0.0, 1.0), 1.2);
}"""

const RING := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float t = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float R = 1.0 - pow(1.0 - t, 2.8);
	float f = exp(-pow((r - R * 0.93) * (18.0 - 9.0 * t), 2.0));
	float a = atan(UV.y - 0.5, UV.x - 0.5);
	float zacken = 0.75 + 0.25 * sin(a * 18.0);
	ALBEDO = mix(vec3(1.0, 0.48, 0.08), vec3(1.0, 0.82, 0.45), f * f) * f * 1.3 * zacken * pow(clamp(1.0 - t, 0.0, 1.0), 1.1) * step(r, 1.0);
}"""

## Lichtstern zur Kamera
func _stern(p: Vector3, groesse: float, dauer: float) -> void:
	_platte(p, groesse, STERN, dauer)

## Kugelfoermige Druckwelle (als Ring zur Kamera)
func _kugelwelle(p: Vector3, groesse: float, dauer: float) -> void:
	_platte(p, groesse, WELLE, dauer)

## Ring quer zur Richtung n (z. B. vor dem Schild)
func _ring_senkrecht(p: Vector3, n: Vector3, groesse: float, dauer: float) -> void:
	var i := _platte(p, groesse, RING, dauer)
	var z := n.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	i.global_transform = Transform3D(Basis(x, z.cross(x), z), p)

## Druckwelle am Boden unter dem Treffer
func _bodenring(p: Vector3, groesse: float) -> void:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 3.0, 1))
	if h.is_empty():
		return
	var hp: Vector3 = h.position
	var i := _platte(hp + Vector3.UP * 0.06, groesse * 2.0, RING, 0.55)
	i.rotation.x = -PI * 0.5

## Lichtschweif (Band zur Kamera), Punkte werden jedes Bild angehaengt
func _spur(breite: float) -> Array:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = _shader(SCHWEIF)
	mi.material_override = m
	mi.extra_cull_margin = 1000.0
	add_child(mi)
	return [mi, im, [], breite]

const SPUR_DAUER := 0.5
func _spuren_zeichnen(delta: float, neue: bool) -> void:
	var k := get_viewport().get_camera_3d()
	var jetzt := zeit
	for i in spuren.size():
		var s: Array = spuren[i]
		var punkte: Array = s[2]
		if neue:
			var p: Vector3 = pos if i == 0 else spitzen[i - 1].global_position
			punkte.push_front([p, jetzt])
		while not punkte.is_empty() and jetzt - punkte[-1][1] > SPUR_DAUER:
			punkte.pop_back()
		var im: ImmediateMesh = s[1]
		im.clear_surfaces()
		if punkte.size() < 2 or k == null:
			continue
		var auge := k.global_position
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in punkte.size():
			var p: Vector3 = punkte[j][0]
			var vor: Vector3 = punkte[maxi(j - 1, 0)][0]
			var nach: Vector3 = punkte[mini(j + 1, punkte.size() - 1)][0]
			var tang := (vor - nach)
			var quer := tang.cross(auge - p)
			quer = quer.normalized() if quer.length() > 0.0001 else Vector3.UP
			var alter := (jetzt - float(punkte[j][1])) / SPUR_DAUER
			var b: float = s[3] * (1.0 - 0.6 * alter)
			im.surface_set_color(Color(1, 1, 1, 1))
			im.surface_set_uv(Vector2(alter, 0.0))
			im.surface_add_vertex(p - quer * b * 0.5)
			im.surface_set_uv(Vector2(alter, 1.0))
			im.surface_add_vertex(p + quer * b * 0.5)
		im.surface_end()

# ---------------------------------------------------------------- Anzeige
func _schreib(p: Vector2, t: String, g: int, f := Color.WHITE, breit := -1.0, aus := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	flaeche.draw_string_outline(schrift, p, t, aus, breit, g, 6, Color(0, 0, 0, 0.85))
	flaeche.draw_string(schrift, p, t, aus, breit, g, f)

func _malen() -> void:
	var s := _spielerin()
	if s == null or not s.steuerbar:
		return
	var b := flaeche.size
	var t := Time.get_ticks_msec() * 0.001
	if zustand == WARTET and s.lebt() and _nah(s):
		_schreib(Vector2(0, b.y * 0.64), "F: Adler rekrutieren", 30, Color(1.0, 0.88, 0.55), b.x, HORIZONTAL_ALIGNMENT_CENTER)
	if hinweis_zeit > 0.0:
		_schreib(Vector2(0, b.y * 0.64), hinweis, 26, Color(1.0, 0.8, 0.7, minf(1.0, hinweis_zeit * 2.0)), b.x, HORIZONTAL_ALIGNMENT_CENTER)
	if besitzer == s and zustand in [FOLGT, ANGRIFF]:
		var mit_x: bool = s.FIGUREN[s.art].has("x")
		_feld(Vector2(b.x * 0.5 + (218.0 if mit_x else 176.0), b.y - 96.0), zustand == ANGRIFF, t)
	# Warnung, wenn der Adler auf mich zufliegt (nur kurz vor dem Aufprall)
	if zustand == ANGRIFF and ziel == s and _warnen():
		var a := 0.6 + 0.4 * sin(t * 14.0)
		var warn_text := "Goldener Adler greift an!  Abschießen oder mit E ausweichen!" if s.get("bogen") != null else "Goldener Adler von hinten!  Umdrehen und blocken!"
		_schreib(Vector2(0, b.y * 0.22), warn_text, 28, Color(1.0, 0.8, 0.35, a), b.x, HORIZONTAL_ALIGNMENT_CENTER)

## Feld im Stil der anderen Faehigkeiten: goldener Adler, leuchtet solange er bereit ist
func _feld(p: Vector2, fliegt: bool, t: float) -> void:
	var r := Rect2(p, Vector2(68, 60))
	var bereit := not fliegt
	if bereit:
		for i in 4:
			flaeche.draw_rect(r.grow(3.0 + i * 3.0 + 2.0 * sin(t * 4.0)), Color(1.0, 0.72, 0.25, 0.14 - i * 0.03))
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	flaeche.draw_rect(r, Color(1.0, 0.70, 0.22, (0.5 + 0.2 * sin(t * 12.0)) if fliegt else (0.16 + 0.08 * sin(t * 4.0))))
	var f := Color(1.0, 0.86, 0.45) if bereit else Color(1.0, 0.97, 0.85)
	var m := p + Vector2(34, 31 + (1.5 * sin(t * 3.0) if bereit else 0.0))
	# Adler von vorn mit ausgebreiteten, gefingerten Schwingen
	for s in [-1.0, 1.0]:
		flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(3 * s, -5), m + Vector2(11 * s, -12), m + Vector2(21 * s, -15),
			m + Vector2(31 * s, -13), m + Vector2(27 * s, -10), m + Vector2(30 * s, -7), m + Vector2(25 * s, -5), m + Vector2(27 * s, -2),
			m + Vector2(21 * s, -1), m + Vector2(13 * s, 1), m + Vector2(4 * s, 3)]), f)
	flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(-4, -7), m + Vector2(4, -7), m + Vector2(5, 5), m + Vector2(7, 16),
		m + Vector2(0, 19), m + Vector2(-7, 16), m + Vector2(-5, 5)]), f)
	flaeche.draw_circle(m + Vector2(0, -10), 4.0, f)
	flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(-1.5, -9), m + Vector2(1.5, -9), m + Vector2(0, -5)]), Color(0.75, 0.5, 0.1))
	flaeche.draw_rect(r, Color(1.0, 0.80, 0.38, 1.0), false, 3.0 if bereit else 2.0)
	_schreib(p + Vector2(-10, 78), "Y  Adler", 13, Color(1.0, 0.85, 0.5), 88, HORIZONTAL_ALIGNMENT_CENTER)