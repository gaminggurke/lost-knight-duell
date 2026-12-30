extends Node3D
## Duell-Fassung: Karte, Licht, eine Kaempferin. Im Training laeuft die andere Figur als Uebungsgegner herum,
## im Online-Duell ist die andere Figur die Netz-Gegnerin (spielerin.gd netz = true, Abgleich in sync.gd).
## Zwei Karten (karten.gd): Ruinen und Whitechapel. Im Menue waehlbar, im Online-Duell bestimmt der Host.

const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
const SPIELERIN := preload("res://spielerin.gd")
const KARTEN := preload("res://karten.gd")
var karte: Node3D
var _karten_teile: Array[Node] = [] # alles, was zur aktiven Karte gehoert (Modell, Kollision, Verdecker, Licht)
var _karte_laedt := "" # diese Karte wird gerade im Hintergrund geladen
var _karte_merken := true # eigene Wahl im Menue wird gespeichert, die Karte des Hosts im Online-Duell nicht
var hud: CanvasLayer
var menue: CanvasLayer
var menue_kamera: Camera3D
var erster_start := true
var orbs: Node3D
var adler: Node3D # goldener Adler (adler.gd), einmal pro Runde
var puppe: CharacterBody3D = null # Uebungsgegner im Training: die jeweils andere Figur
var sync: Node # Abgleich fuers Online-Duell (sync.gd), immer da, damit RPCs ihr Ziel finden
var gegnerin: CharacterBody3D = null # Online: Figur der (ersten) anderen Spielerin
var gegnerinnen := {} # Online: Peer-ID -> Netz-Kopie (1 bis 3)
var zuschauen := false # Online: eigene Figur besiegt, die Kamera folgt einer anderen
var zuschau_ziel: Node = null
var zuschau_kamera: Camera3D
var _zuschau_wechsel := 0.0 # Zuschauen: das Ziel ist besiegt, gleich zur naechsten
var online := false # ein Online-Duell laeuft

func _ready() -> void:
	add_child(TON.new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("karte="):
			KARTEN.fest = a.substr(6)
	var c := ConfigFile.new()
	if KARTEN.daten().has(KARTEN.fest):
		KARTEN.aktiv = KARTEN.fest
	elif c.load(GRAFIK.DATEI) == OK and KARTEN.daten().has(String(c.get_value("spiel", "karte", ""))):
		KARTEN.aktiv = String(c.get_value("spiel", "karte"))
	_karte_bauen(load(KARTEN.k().modell))
	orbs = preload("res://orbs.gd").new()
	orbs.name = "Orbs"
	add_child(orbs)
	adler = preload("res://adler.gd").new()
	adler.name = "Adler"
	add_child(adler)
	sync = preload("res://sync.gd").new()
	sync.name = "Sync"
	sync.main = self
	add_child(sync)
	var fin := preload("res://finisher.gd").new() # Finisher nach einem toedlichen Schwerthieb
	fin.name = "Finisher"
	add_child(fin)
	$Spielerin.start(KARTEN.k().start)
	_spiel()

func _spiel() -> void:
	hud = preload("res://hud.gd").new()
	hud.spielerin = $Spielerin
	add_child(hud)
	$Spielerin.verletzt.connect(func(): hud.puls = 1.0)
	$Spielerin.gestorben.connect(_verloren)
	hud.visible = false
	menue = preload("res://menue.gd").new()
	menue.hud = hud
	add_child(menue)
	menue.spielen.connect(_los)
	menue.hauptmenue.connect(_hauptmenue)
	menue.figur_wechseln.connect(_figur_wechseln)
	menue.gegner_wechseln.connect(_gegner_wechseln)
	menue.karte_wechseln.connect(karte_waehlen)
	ResourceLoader.load_threaded_request(SPIELERIN.FIGUREN.daemon.modell) # im Hintergrund vorladen
	menue_kamera = Camera3D.new()
	menue_kamera.fov = 42
	menue_kamera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(menue_kamera)
	_hauptmenue()
	menue.start_zeigen()
	# Alle grossen Effekte beider Figuren einmal unsichtbar zeichnen, damit der erste Einsatz nicht haengt
	var vw := preload("res://vorwaermen.gd").new()
	vw.name = "Vorwaermen"
	add_child(vw)
	vw.starten($Spielerin.global_position + Vector3.UP * 1.0)

## Feinere Oberflaechen: Normal- und Rauheitskarten (aus karte_maps.sh), Metall glaenzt
const FLAECHEN := {
	"Tiles_Concrete_Worn": ["boden", 0.9],
	"ConcretePlanksWorn_00": ["wand", 0.5],
	"ConcreteDirty": ["dreck", 0.9],
}

func _oberflaechen(karte: Node3D) -> void:
	for x: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		for i in x.mesh.get_surface_count():
			var s := x.mesh.surface_get_material(i) as StandardMaterial3D
			if s == null:
				continue
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if FLAECHEN.has(s.resource_name):
				var f: Array = FLAECHEN[s.resource_name]
				s.normal_enabled = true
				s.normal_texture = load("res://modelle/karte_N_%s.png" % f[0])
				s.normal_scale = f[1]
				s.roughness_texture = load("res://modelle/karte_R_%s.png" % f[0])
				s.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
				s.roughness = 1.0
			elif s.resource_name.begins_with("RustPlates"):
				s.metallic = 0.55
				s.roughness = 0.5

func _kollision(k: Node3D) -> StaticBody3D:
	# Punkte in Weltkoordinaten umrechnen: Die Physik vertraegt keine skalierten Koerper.
	var koerper := StaticBody3D.new()
	koerper.name = "Kartenkollision"
	add_child(koerper)
	var ohne: Array = KARTEN.k().ohne_kollision
	for m: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		if ohne.any(func(n: String) -> bool: return String(m.name).begins_with(n)):
			continue
		var punkte := m.global_transform * m.mesh.get_faces()
		if punkte.is_empty():
			continue
		var form := ConcavePolygonShape3D.new()
		form.backface_collision = true
		form.set_faces(punkte)
		var c := CollisionShape3D.new()
		c.shape = form
		koerper.add_child(c)
	return koerper

## Verdecker: grosse Waende und Boeden der Karte. Was dahinter liegt, zeichnet Godot nicht.
## (Die Karte ist dafuer in Kacheln zerlegt, siehe minigame/Quellen/bau/karte_teilen.py)
func _verdecker(k: Node3D) -> OccluderInstance3D:
	var punkte := PackedVector3Array()
	var ecken := PackedInt32Array()
	var ohne: Array = KARTEN.k().ohne_kollision
	for m: MeshInstance3D in k.find_children("*", "MeshInstance3D", true, false):
		if ohne.any(func(n: String) -> bool: return String(m.name).begins_with(n)):
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var a := m.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = m.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for t in range(0, idx.size(), 3):
				var p0 := v[idx[t]]
				var p1 := v[idx[t + 1]]
				var p2 := v[idx[t + 2]]
				# nur grosse Flaechen, kleine Teile verdecken kaum etwas und kosten nur Zeit
				if (p1 - p0).cross(p2 - p0).length() < 1.2:
					continue
				var n := punkte.size()
				punkte.append_array([p0, p1, p2])
				ecken.append_array([n, n + 1, n + 2])
	var o := ArrayOccluder3D.new()
	o.set_arrays(punkte, ecken)
	var oi := OccluderInstance3D.new()
	oi.name = "Verdecker"
	oi.occluder = o
	add_child(oi)
	return oi

## Aktive Karte (KARTEN.aktiv) aus ihrer Szene aufbauen, eine alte Karte samt Kollision, Verdeckern und Licht vorher weg
func _karte_bauen(szene: PackedScene) -> void:
	for n in _karten_teile:
		if is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	_karten_teile.clear()
	GRAFIK.karte_weg()
	var d := KARTEN.k()
	karte = szene.instantiate()
	karte.name = "Karte"
	add_child(karte)
	_karten_teile.append(karte)
	if KARTEN.aktiv == "ruinen":
		_oberflaechen(karte)
		GRAFIK.karte = karte
		GRAFIK.karten_texturen()
	if d.obergeschoss:
		preload("res://obergeschoss.gd").bauen(karte)
	_karten_teile.append(_kollision(karte))
	_karten_teile.append(_verdecker(karte))
	# Licht, Himmel, Nebel und Lampen der Karte (karte.gd bzw. karte2.gd)
	var l: Node = load(d.licht).new()
	l.name = "Kartenlicht"
	if "karte" in l:
		l.set("karte", karte)
	add_child(l)
	_karten_teile.append(l)

## Karte im Menue waehlen: laedt im Hintergrund, dann wird gewechselt (menue.gd zeigt so lange "laedt").
## merken = false: Karte vom Host (Online-Duell), die eigene gespeicherte Wahl bleibt.
func karte_waehlen(n: String, merken := true) -> void:
	_karte_merken = merken
	if not KARTEN.daten().has(n) or (n == KARTEN.aktiv and _karte_laedt == ""):
		return
	if _karte_laedt != "":
		if _karte_laedt == n:
			return
		ResourceLoader.load_threaded_get(KARTEN.daten()[_karte_laedt].modell) # alte Anfrage abschliessen
	if n == KARTEN.aktiv:
		_karte_laedt = ""
		return
	_karte_laedt = n
	ResourceLoader.load_threaded_request(KARTEN.daten()[n].modell)
	if menue:
		menue.karte_gewechselt() # zeigt "laedt"

## Sofort wechseln (Duellstart beim Gast, falls die Karte noch nicht da ist), wartet auf die Physik
func karte_sofort(n: String) -> void:
	if not KARTEN.daten().has(n):
		return
	if n == KARTEN.aktiv and _karte_laedt == "":
		return
	var szene: PackedScene
	if _karte_laedt != "":
		var alt := _karte_laedt
		_karte_laedt = ""
		var s: Resource = ResourceLoader.load_threaded_get(KARTEN.daten()[alt].modell)
		if alt == n:
			szene = s
	if n == KARTEN.aktiv:
		return
	if szene == null:
		szene = load(KARTEN.daten()[n].modell)
	_karte_merken = false
	await _karte_wechseln(n, szene)

func karte_laedt() -> String:
	return _karte_laedt

func _karte_wechseln(n: String, szene: PackedScene) -> void:
	KARTEN.aktiv = n
	if _karte_merken:
		var c := ConfigFile.new()
		c.load(GRAFIK.DATEI)
		c.set_value("spiel", "karte", n)
		c.save(GRAFIK.DATEI)
	_karte_bauen(szene)
	# gleich an den neuen Start (sonst zeigt die Kamera kurz die neue Karte vom alten Platz aus)
	$Spielerin.start(KARTEN.k().start)
	$Spielerin.velocity = Vector3.ZERO
	# Die neue Kollision gibt es fuer Strahlen erst nach einem Physikschritt
	await get_tree().physics_frame
	await get_tree().physics_frame
	$Spielerin.start(KARTEN.k().start)
	if is_instance_valid(puppe):
		puppe.start(_puppe_platz())
	if orbs:
		orbs.zuruecksetzen()
	if adler:
		adler.zuruecksetzen()
	if menue:
		menue.karte_gewechselt()

func _hinweis() -> void:
	var c := CanvasLayer.new()
	add_child(c)
	var t := Label.new()
	# zwei Zeilen, sonst ist der Text auf schmaleren Bildschirmen abgeschnitten
	if $Spielerin.bogen:
		# Bogenschuetzinnen (PLAN_BOGEN.md): Linksklick spannt, Rechtsklick zielt, E = Dash, X = Eis- bzw. Feuerpfeil
		var x_name := "Eispfeil" if String(SPIELERIN.FIGUREN[$Spielerin.art].get("x", "")) == "eis" else "Feuerpfeil"
		t.text = "W A S D  laufen    Shift  schnell    Leertaste  springen, halten: fliegen    Linksklick halten  spannen, loslassen: Schuss    Rechtsklick  zielen    E  Dash\nQ  Ult (5 Orbs deiner Farbe abschießen)    X  %s (200 Pfeil-Schaden)    F  Adler rekrutieren    Y  Adler    Esc  Maus frei    F11  Vollbild" % x_name
	else:
		t.text = "W A S D  laufen    Shift  schnell    Leertaste  springen, halten: fliegen    Linksklick  Angriff    Rechtsklick  Schild    E  besondere Attacke\nQ  Ult (5 Orbs deiner Farbe)    X  Fähigkeit (200 Hieb-Schaden)    F  Adler rekrutieren    Y  Adler    Esc  Maus frei    F11  Vollbild"
	t.position = Vector2(20, 14)
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_outline_color", Color.BLACK)
	t.add_theme_constant_override("outline_size", 6)
	c.add_child(t)
	var tw := create_tween()
	tw.tween_interval(12.0)
	tw.tween_property(t, "modulate:a", 0.0, 2.0)

# ---------------------------------------------------------------- Ablauf
func _zuruecksetzen() -> void:
	TON.stille()
	hud.ausblenden()
	hud.puls = 0.0
	$Spielerin.neu_anfangen()
	if orbs:
		orbs.zuruecksetzen()
	if adler:
		adler.zuruecksetzen()

func _hauptmenue() -> void:
	if online:
		# Hauptmenue mitten im Duell: Duell verlassen und Verbindung trennen
		_duell_aufraeumen()
		_netz_trennen()
	_zuruecksetzen()
	_puppe_weg()
	TON.musik("musik_menue")
	hud.visible = false
	$Spielerin.steuerbar = false
	$Spielerin.modell.rotation.y = 0.35
	menue_kamera.make_current()

## Andere Kaempferin auswaehlen (ziel leer: die naechste der vier): die Figur wird komplett neu aufgebaut
func _figur_wechseln(ziel := "") -> void:
	SPIELERIN.figur = ziel if SPIELERIN.FIGUREN.has(ziel) else SPIELERIN.naechste_figur(SPIELERIN.figur)
	_figur_bauen()
	_hauptmenue()
	menue.start_zeigen(1)

## Training: Figur des Uebungsgegners weiterschalten (alle vier)
func _gegner_wechseln() -> void:
	var jetzt: String = SPIELERIN.gegner_figur if SPIELERIN.gegner_figur != "" else SPIELERIN.standard_gegner(SPIELERIN.figur)
	SPIELERIN.gegner_figur = SPIELERIN.naechste_figur(jetzt)
	menue.start_zeigen(2)

## Figur nach SPIELERIN.figur neu aufbauen
func _figur_bauen() -> void:
	var alt: Node = $Spielerin
	remove_child(alt)
	alt.queue_free()
	var neu := CharacterBody3D.new()
	neu.set_script(SPIELERIN)
	neu.name = "Spielerin"
	add_child(neu)
	neu.start(KARTEN.k().start)
	hud.spielerin = neu
	neu.verletzt.connect(func(): hud.puls = 1.0)
	neu.gestorben.connect(_verloren)


func _los() -> void:
	if online:
		return # im Online-Duell gibt es keinen Neustart, das Menue ist nur zu
	_zuruecksetzen()
	TON.musik("musik_kampf")
	hud.visible = true
	$Spielerin.steuerbar = true
	$Spielerin.kamera_yaw = 0.0
	$Spielerin.kamera_pitch = -0.15
	$Spielerin.kamera.make_current()
	_puppe_neu()
	orbs.zuruecksetzen() # erst jetzt stehen beide Figuren fest: Orbs in ihren zwei Farben
	# Training: Orbs sammeln laedt die Ult, die andere Kaempferin laeuft als Uebungsgegner herum
	var namen: Dictionary = preload("res://orbs.gd").NAMEN
	var eigen: String = $Spielerin.orb_farbe()
	var fremd: String = puppe.orb_farbe()
	var t := ""
	if $Spielerin.bogen:
		t = "Schieß 5 %s Orbs ab für die Ult. Rechtsklick zielt, E weicht aus." % namen[eigen][0]
	else:
		t = "Sammle 5 %s Orbs für die Ult." % namen[eigen][0]
		if fremd != eigen:
			t += " %s Orbs verletzen dich." % namen[fremd][1]
	t += " Der Übungsgegner schießt und weicht aus." if puppe.bogen else " Der Übungsgegner greift an, nutzt E und blockt."
	hud.melden("Training", t)
	if erster_start:
		erster_start = false
		_hinweis()

## Uebungsgegner: die andere Figur, laeuft in der Naehe herum, kommt nach dem Besiegen zurueck
func _puppe_neu() -> void:
	_puppe_weg()
	puppe = CharacterBody3D.new()
	puppe.set_script(SPIELERIN)
	puppe.name = "Puppe"
	puppe.art = SPIELERIN.gegner_figur if SPIELERIN.FIGUREN.has(SPIELERIN.gegner_figur) else SPIELERIN.standard_gegner(SPIELERIN.figur)
	puppe.puppe = true
	add_child(puppe)
	puppe.start(_puppe_platz())
	puppe.gestorben.connect(_puppe_besiegt)
	hud.gegner = puppe

func _puppe_weg() -> void:
	if is_instance_valid(puppe):
		remove_child(puppe)
		puppe.queue_free()
	puppe = null
	if hud:
		hud.gegner = null

## Freier Boden einige Meter vor dem Start
func _puppe_platz() -> Vector3:
	var raum := get_world_3d().direct_space_state
	var start: Vector3 = KARTEN.k().start
	for o: Vector3 in KARTEN.k().puppe:
		var p: Vector3 = start + o
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 4.0))
		if not h.is_empty() and h.normal.y > 0.8 and absf(h.position.y - start.y) < 1.5:
			return h.position + Vector3.UP * 0.1
	return start + Vector3(0, 0, -3)

func _puppe_besiegt() -> void:
	var p := puppe
	if p.finisher_tod:
		# erst den Finisher ansehen lassen
		await get_tree().create_timer(preload("res://finisher.gd").DAUER, false).timeout
		if not is_instance_valid(p) or p != puppe or p.lebt():
			return
	hud.melden("Besiegt!", "Der Übungsgegner kommt gleich zurück")
	await get_tree().create_timer(3.0, false).timeout
	if is_instance_valid(p) and p == puppe and not p.lebt():
		p.neu_anfangen()

func _verloren() -> void:
	if online:
		sync.ich_tot() # der Host entscheidet ueber Runde und Kill
		# Mehr als zwei: wer besiegt ist, schaut den anderen zu, bis die Runde vorbei ist
		if sync.anzahl() > 2:
			var lauf: int = sync.runde
			await get_tree().create_timer(2.4 + (preload("res://finisher.gd").DAUER if $Spielerin.finisher_tod else 0.0), false).timeout
			if online and sync.runde_laeuft and sync.runde == lauf and not $Spielerin.lebt():
				zuschauen_an()
		return
	var sturz: bool = $Spielerin.abgestuerzt
	await get_tree().create_timer((1.8 if sturz else 2.4) + (preload("res://finisher.gd").DAUER if $Spielerin.finisher_tod else 0.0), false).timeout
	if not $Spielerin.lebt() and menue.zustand == menue.SPIEL:
		TON.musik("musik_menue")
		menue.ende_zeigen("Besiegt", "Du bist in den Abgrund gestürzt." if sturz else "Du hast keine Lebenskraft mehr.")

# ---------------------------------------------------------------- Online-Spiel (2 bis 4)
## Vom Netz-Autoload auf allen Seiten aufgerufen, sobald die Host-Spielerin "Start" drueckt.
## figuren: Peer-ID -> Figur aller Spielerinnen (auch der eigenen), namen: Peer-ID -> Name.
## (Alte Form: meine Figur, Figur der Gegnerin als Texte, zwei Spielerinnen.)
func duell_beginnen(figuren, namen = {}, karte_name := "") -> void:
	if online:
		_duell_aufraeumen()
	var ich := multiplayer.get_unique_id()
	if figuren is String:
		# alte Form (Tests): eigene Figur, Figur der anderen; die andere ist der Host bzw. der einzige Gast
		var andere := 1
		if multiplayer.is_server():
			var peers := multiplayer.get_peers()
			andere = peers[0] if not peers.is_empty() else 2
		var f := {ich: figuren, andere: String(namen) if namen is String else ""}
		figuren = f
		namen = {}
	if karte_name != "" and (karte_name != KARTEN.aktiv or _karte_laedt != ""):
		await karte_sofort(karte_name)
	var meine := String(figuren.get(ich, SPIELERIN.figur))
	if SPIELERIN.FIGUREN.has(meine):
		SPIELERIN.figur = meine
		if $Spielerin.art != meine:
			_figur_bauen()
	_puppe_weg()
	_zuruecksetzen()
	online = true
	zuschauen_aus()
	var s: CharacterBody3D = $Spielerin
	s.sync = sync
	orbs.sync = sync
	adler.sync = sync
	hud.sync = sync
	gegnerinnen.clear()
	var ids: Array = figuren.keys()
	ids.sort()
	var nr := 0
	var arten := {}
	for p in ids:
		var art := String(figuren[p])
		if not SPIELERIN.FIGUREN.has(art):
			art = SPIELERIN.standard_gegner(SPIELERIN.figur)
		arten[p] = art
		if p == ich:
			continue
		var g := CharacterBody3D.new()
		g.set_script(SPIELERIN)
		g.name = "Gegnerin" if nr == 0 else "Gegnerin%d" % (nr + 1)
		g.art = art
		g.netz = true
		g.set("netz_peer", p)
		g.sync = sync
		add_child(g)
		var sp: Array = KARTEN.k().startpunkte
		g.start(sp[(ids.find(p)) % sp.size()])
		gegnerinnen[p] = g
		nr += 1
	gegnerin = gegnerinnen[ids[0] if ids[0] != ich else ids[1]] if gegnerinnen.size() > 0 else null
	hud.gegner = gegnerin
	hud.gegnerinnen = gegnerinnen.values()
	var n := get_node_or_null("/root/Netz")
	var nm := {}
	for p in ids:
		nm[p] = String(namen.get(p, "")) if namen is Dictionary else ""
	if n and n.get("gegner_name") and gegnerinnen.size() == 1 and String(nm.get(gegnerinnen.keys()[0], "")) == "":
		nm[gegnerinnen.keys()[0]] = String(n.get("gegner_name"))
	hud.gegner_name = String(nm.get(gegnerinnen.keys()[0], "")) if gegnerinnen.size() > 0 else ""
	if menue.zustand != menue.SPIEL:
		menue.weiter()
	TON.musik("musik_kampf")
	hud.visible = true
	s.steuerbar = false # bis der Host die erste Runde startet
	s.kamera_pitch = -0.15
	s.kamera.make_current()
	sync.beginnen(gegnerinnen, arten, nm)

## Eine Mitspielerin hat das Spiel verlassen (Netz-Autoload bzw. sync.gd): ihre Figur weg, weiter mit den anderen
func spieler_weg(id: int) -> void:
	if not online or not gegnerinnen.has(id):
		return
	var g: Node = gegnerinnen[id]
	gegnerinnen.erase(id)
	if zuschau_ziel == g:
		zuschau_ziel = null
	if gegnerin == g:
		gegnerin = null
	if is_instance_valid(g) and g.get_parent() == self:
		remove_child(g)
		g.queue_free()
	sync.spieler_weg(id) # kann das Spiel beenden (keine andere mehr da)
	if not online:
		return
	gegnerin = sync.gegnerin if is_instance_valid(sync.gegnerin) else (gegnerinnen.values()[0] if not gegnerinnen.is_empty() else null)
	hud.gegner = gegnerin
	hud.gegnerinnen = gegnerinnen.values()

## Verbindung weg (Netz-Autoload oder sync.gd): zurueck ins Hauptmenue mit Meldung
func duell_abbrechen(grund: String) -> void:
	if not online:
		return
	_duell_aufraeumen()
	_hauptmenue()
	_duell_meldung("Duell abgebrochen", grund)

## Duell entschieden (sync.gd): Sieger-Meldung, dann ins Menue
func duell_ende(titel: String, text: String) -> void:
	if not online:
		return
	_duell_aufraeumen()
	_hauptmenue()
	_duell_meldung(titel, text)

func _duell_meldung(titel: String, text: String) -> void:
	if menue.has_method("duell_ende_zeigen"):
		menue.duell_ende_zeigen(titel, text)
	else:
		menue.ende_zeigen(titel, text)

## Neue Runde (sync.gd): beide an ihre Startpunkte, sie schauen sich an. Leben voll, Ladungen zurueck, Orbs und Adler neu.
func runde_aufbauen(mein: Vector3, ihr: Vector3) -> void:
	var s: CharacterBody3D = $Spielerin
	zuschauen_aus()
	var a := _boden_bei(mein)
	var d := _boden_bei(ihr) - a
	s.startpunkt = a
	s.neu_anfangen()
	s.modell.rotation.y = atan2(d.x, d.z)
	s.kamera_yaw = atan2(-d.x, -d.z)
	s.kamera_pitch = -0.15
	s.steuerbar = menue.zustand == menue.SPIEL
	if not get_node("Finisher").get("laeuft"):
		s.kamera.make_current()
	hud.puls = 0.0
	if sync.host:
		orbs.zuruecksetzen()
	else:
		orbs.netz_leeren()
	adler.zuruecksetzen()

func _boden_bei(p: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0, 1))
	return (h.position if not h.is_empty() else p) + Vector3.UP * 0.1

func _duell_aufraeumen() -> void:
	online = false
	zuschauen_aus()
	sync.beenden()
	for g in gegnerinnen.values():
		if is_instance_valid(g):
			remove_child(g)
			g.queue_free()
	gegnerinnen.clear()
	if is_instance_valid(gegnerin) and gegnerin.get_parent() == self:
		remove_child(gegnerin)
		gegnerin.queue_free()
	gegnerin = null
	hud.gegnerinnen = []
	$Spielerin.sync = null
	orbs.sync = null
	adler.sync = null
	hud.sync = null
	hud.gegner = null
	hud.gegner_name = ""
	hud.ping = -1

func _netz_trennen() -> void:
	var n := get_node_or_null("/root/Netz")
	if n and n.get("aktiv"):
		n.trennen()
	elif multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()

# ---------------------------------------------------------------- Zuschauen (online, eigene Figur besiegt)
func zuschauen_an() -> void:
	if zuschau_kamera == null:
		zuschau_kamera = Camera3D.new()
		zuschau_kamera.name = "Zuschaukamera"
		zuschau_kamera.fov = 60
		zuschau_kamera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(zuschau_kamera)
	zuschauen = true
	zuschau_ziel = null
	_zuschau_naechste(1)
	if zuschau_ziel == null:
		zuschauen = false
		return
	zuschau_kamera.global_position = _zuschau_soll()
	zuschau_kamera.look_at(zuschau_ziel.global_position + Vector3.UP * 1.2)
	zuschau_kamera.make_current()

func zuschauen_aus() -> void:
	if zuschauen and is_instance_valid(zuschau_kamera) and zuschau_kamera.current and has_node("Spielerin"):
		$Spielerin.kamera.make_current()
	zuschauen = false
	zuschau_ziel = null
	if hud:
		hud.zuschauen_text = ""

## Naechste (r = 1) bzw. vorige lebende Kaempferin
func _zuschau_naechste(r: int) -> void:
	var l: Array = []
	var ids: Array = gegnerinnen.keys()
	ids.sort()
	for p in ids:
		var g: Node = gegnerinnen[p]
		if is_instance_valid(g) and g.lebt():
			l.append(g)
	if l.is_empty():
		return
	var i := l.find(zuschau_ziel)
	zuschau_ziel = l[(i + r + l.size()) % l.size()] if i >= 0 else l[0]
	_zuschau_wechsel = 0.0
	var p: int = sync.peer_von(zuschau_ziel)
	hud.zuschauen_text = "Du schaust zu: %s (%s)   –   Linksklick: nächste" % [sync.name_von(p), SPIELERIN.FIGUREN[zuschau_ziel.art].name]

## Kamerapunkt hinter und ueber dem Ziel, nicht durch Waende
func _zuschau_soll() -> Vector3:
	var g: Node3D = zuschau_ziel
	var vor: Vector3 = g.modell.global_basis.z
	vor.y = 0.0
	vor = vor.normalized() if vor.length() > 0.01 else Vector3.FORWARD
	var kopf := g.global_position + Vector3.UP * 1.5
	var soll := kopf - vor * 3.6 + Vector3.UP * 0.7
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(kopf, soll, 1))
	if not h.is_empty():
		soll = h.position + (kopf - soll).normalized() * 0.3
	return soll

func _zuschau_takt(delta: float) -> void:
	if not zuschauen:
		return
	if not online or not sync.runde_laeuft or ($Spielerin.lebt()):
		zuschauen_aus()
		return
	if not is_instance_valid(zuschau_ziel) or not zuschau_ziel.lebt():
		_zuschau_wechsel += delta
		if _zuschau_wechsel > 1.6 or not is_instance_valid(zuschau_ziel):
			var alt := zuschau_ziel
			_zuschau_naechste(1)
			if zuschau_ziel == alt or zuschau_ziel == null:
				return
	if not is_instance_valid(zuschau_ziel):
		return
	if not get_node("Finisher").get("laeuft") and not zuschau_kamera.current:
		zuschau_kamera.make_current()
	var k := 1.0 - exp(-delta * 5.0)
	zuschau_kamera.global_position = zuschau_kamera.global_position.lerp(_zuschau_soll(), k)
	var ziel: Vector3 = zuschau_ziel.get_global_transform_interpolated().origin + Vector3.UP * 1.2
	var b := zuschau_kamera.global_transform.looking_at(ziel, Vector3.UP).basis
	zuschau_kamera.global_basis = zuschau_kamera.global_basis.slerp(b.orthonormalized(), minf(1.0, k * 1.5)).orthonormalized()

func _unhandled_input(ev: InputEvent) -> void:
	if zuschauen and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and menue.zustand == menue.SPIEL:
		_zuschau_naechste(1)
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	_zuschau_takt(_delta)
	if _karte_laedt != "":
		var pfad: String = KARTEN.daten()[_karte_laedt].modell
		var st := ResourceLoader.load_threaded_get_status(pfad)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var n := _karte_laedt
			_karte_laedt = ""
			_karte_wechseln(n, ResourceLoader.load_threaded_get(pfad))
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			push_warning("Karte %s konnte nicht geladen werden" % _karte_laedt)
			_karte_laedt = ""
			if menue:
				menue.karte_gewechselt()
	if menue_kamera and menue_kamera.current:
		# Langsame Fahrt vor der Figur, sie steht dabei rechts im Bild
		var t := Time.get_ticks_msec() * 0.001
		var w := 0.35 + 0.22 * sin(t * 0.18)
		var m: Vector3 = $Spielerin.global_position + Vector3.UP * 0.98
		menue_kamera.global_position = m + Vector3(sin(w), 0.10 + 0.05 * sin(t * 0.23), cos(w)) * 3.3
		menue_kamera.look_at(m)
		menue_kamera.global_position -= menue_kamera.global_basis.x * 0.75
