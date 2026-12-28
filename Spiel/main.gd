extends Node3D
## Duell-Fassung: Karte, Licht, eine Kaempferin. Im Training laeuft die andere Figur als Uebungsgegner herum,
## im Online-Duell ist die andere Figur die Netz-Gegnerin (spielerin.gd netz = true, Abgleich in sync.gd).

const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
const SPIELERIN := preload("res://spielerin.gd")
const START := Vector3(0, 0.1, 0)
var hud: CanvasLayer
var menue: CanvasLayer
var menue_kamera: Camera3D
var erster_start := true
var orbs: Node3D
var adler: Node3D # goldener Adler (adler.gd), einmal pro Runde
var puppe: CharacterBody3D = null # Uebungsgegner im Training: die jeweils andere Figur
var sync: Node # Abgleich fuers Online-Duell (sync.gd), immer da, damit RPCs ihr Ziel finden
var gegnerin: CharacterBody3D = null # Online-Duell: Figur der anderen Spielerin
var online := false # ein Online-Duell laeuft

func _ready() -> void:
	add_child(TON.new())
	var karte: Node3D = load("res://modelle/karte.glb").instantiate()
	add_child(karte)
	_oberflaechen(karte)
	GRAFIK.karte = karte
	GRAFIK.karten_texturen()
	preload("res://obergeschoss.gd").bauen(karte)
	_kollision(karte)
	_verdecker(karte)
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
	_licht()
	$Spielerin.start(START)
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
	ResourceLoader.load_threaded_request(SPIELERIN.FIGUREN.daemon.modell) # im Hintergrund vorladen
	menue_kamera = Camera3D.new()
	menue_kamera.fov = 42
	menue_kamera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(menue_kamera)
	_hauptmenue()
	menue.start_zeigen()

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

func _kollision(karte: Node3D) -> void:
	# Punkte in Weltkoordinaten umrechnen: Die Physik vertraegt keine skalierten Koerper.
	var koerper := StaticBody3D.new()
	add_child(koerper)
	for m: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
		var punkte := m.global_transform * m.mesh.get_faces()
		if punkte.is_empty():
			continue
		var form := ConcavePolygonShape3D.new()
		form.backface_collision = true
		form.set_faces(punkte)
		var c := CollisionShape3D.new()
		c.shape = form
		koerper.add_child(c)

## Verdecker: grosse Waende und Boeden der Karte. Was dahinter liegt, zeichnet Godot nicht.
## (Die Karte ist dafuer in Kacheln zerlegt, siehe minigame/Quellen/bau/karte_teilen.py)
func _verdecker(karte: Node3D) -> void:
	var punkte := PackedVector3Array()
	var ecken := PackedInt32Array()
	for m: MeshInstance3D in karte.find_children("*", "MeshInstance3D", true, false):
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
	oi.occluder = o
	add_child(oi)


## Licht, Himmel, Nebel und Fackeln der Karte (karte.gd)
func _licht() -> void:
	var k := preload("res://karte.gd").new()
	k.name = "Kartenlicht"
	add_child(k)

func _hinweis() -> void:
	var c := CanvasLayer.new()
	add_child(c)
	var t := Label.new()
	t.text = "W A S D  laufen    Shift  schnell    Leertaste  springen, halten: fliegen    Linksklick  Angriff    Rechtsklick  Schild    E  besondere Attacke    Q  Ult (5 Orbs deiner Farbe)    X  Fähigkeit (200 Hieb-Schaden)    F  Adler rekrutieren    Y  Adler    Esc  Maus frei    F11  Vollbild"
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

## Andere Kaempferin auswaehlen: die Figur wird komplett neu aufgebaut
func _figur_wechseln() -> void:
	SPIELERIN.figur = "daemon" if SPIELERIN.figur == "ritterin" else "ritterin"
	_figur_bauen()
	_hauptmenue()
	menue.start_zeigen(1)

## Figur nach SPIELERIN.figur neu aufbauen
func _figur_bauen() -> void:
	var alt: Node = $Spielerin
	remove_child(alt)
	alt.queue_free()
	var neu := CharacterBody3D.new()
	neu.set_script(SPIELERIN)
	neu.name = "Spielerin"
	add_child(neu)
	neu.start(START)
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
	# Training: Orbs sammeln laedt die Ult, die andere Kaempferin laeuft als Uebungsgegner herum
	var gold: bool = $Spielerin.orb_farbe() == "gold"
	hud.melden("Training", "Sammle 5 %s Orbs für die Ult. %s Orbs verletzen dich. Der Übungsgegner läuft in der Nähe herum." % (["goldene", "Violette"] if gold else ["violette", "Goldene"]))
	if erster_start:
		erster_start = false
		_hinweis()

## Uebungsgegner: die andere Figur, laeuft in der Naehe herum, kommt nach dem Besiegen zurueck
func _puppe_neu() -> void:
	_puppe_weg()
	puppe = CharacterBody3D.new()
	puppe.set_script(SPIELERIN)
	puppe.name = "Puppe"
	puppe.art = "ritterin" if SPIELERIN.figur == "daemon" else "daemon"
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
	for o in [Vector3(0, 0, -7), Vector3(5, 0, -5), Vector3(-4, 0, -6), Vector3(6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -4)]:
		var p: Vector3 = START + o
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 4.0))
		if not h.is_empty() and h.normal.y > 0.8 and absf(h.position.y - START.y) < 1.5:
			return h.position + Vector3.UP * 0.1
	return START + Vector3(0, 0, -3)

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
		sync.ich_tot() # Runde vorbei, der Host entscheidet ueber den Rundenstand
		return
	var sturz: bool = $Spielerin.abgestuerzt
	await get_tree().create_timer((1.8 if sturz else 2.4) + (preload("res://finisher.gd").DAUER if $Spielerin.finisher_tod else 0.0), false).timeout
	if not $Spielerin.lebt() and menue.zustand == menue.SPIEL:
		TON.musik("musik_menue")
		menue.ende_zeigen("Besiegt", "Du bist in den Abgrund gestürzt." if sturz else "Du hast keine Lebenskraft mehr.")

# ---------------------------------------------------------------- Online-Duell
## Vom Netz-Autoload auf beiden Seiten aufgerufen, sobald die Host-Spielerin "Start" drueckt
func duell_beginnen(meine: String, gegner: String) -> void:
	if online:
		_duell_aufraeumen()
	if SPIELERIN.FIGUREN.has(meine):
		SPIELERIN.figur = meine
		if $Spielerin.art != meine:
			_figur_bauen()
	if not SPIELERIN.FIGUREN.has(gegner):
		gegner = "ritterin" if SPIELERIN.figur == "daemon" else "daemon"
	_puppe_weg()
	_zuruecksetzen()
	online = true
	var s: CharacterBody3D = $Spielerin
	s.sync = sync
	orbs.sync = sync
	adler.sync = sync
	hud.sync = sync
	gegnerin = CharacterBody3D.new()
	gegnerin.set_script(SPIELERIN)
	gegnerin.name = "Gegnerin"
	gegnerin.art = gegner
	gegnerin.netz = true
	gegnerin.sync = sync
	add_child(gegnerin)
	gegnerin.start(sync.STARTPUNKTE[1 if multiplayer.is_server() else 0])
	hud.gegner = gegnerin
	var n := get_node_or_null("/root/Netz")
	hud.gegner_name = String(n.get("gegner_name")) if n and n.get("gegner_name") else ""
	if menue.zustand != menue.SPIEL:
		menue.weiter()
	TON.musik("musik_kampf")
	hud.visible = true
	s.steuerbar = false # bis der Host die erste Runde startet
	s.kamera_pitch = -0.15
	s.kamera.make_current()
	sync.beginnen(gegnerin)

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
	var a := _boden_bei(mein)
	var d := _boden_bei(ihr) - a
	s.startpunkt = a
	s.neu_anfangen()
	s.modell.rotation.y = atan2(d.x, d.z)
	s.kamera_yaw = atan2(-d.x, -d.z)
	s.kamera_pitch = -0.15
	s.steuerbar = menue.zustand == menue.SPIEL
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
	sync.beenden()
	if is_instance_valid(gegnerin):
		remove_child(gegnerin)
		gegnerin.queue_free()
	gegnerin = null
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

func _process(_delta: float) -> void:
	if menue_kamera and menue_kamera.current:
		# Langsame Fahrt vor der Figur, sie steht dabei rechts im Bild
		var t := Time.get_ticks_msec() * 0.001
		var w := 0.35 + 0.22 * sin(t * 0.18)
		var m: Vector3 = $Spielerin.global_position + Vector3.UP * 0.98
		menue_kamera.global_position = m + Vector3(sin(w), 0.10 + 0.05 * sin(t * 0.23), cos(w)) * 3.3
		menue_kamera.look_at(m)
		menue_kamera.global_position -= menue_kamera.global_basis.x * 0.75
