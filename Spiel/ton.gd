extends Node
## Alle Geraeusche und die Musik. Aufruf von ueberall: TON.spiel("treffer"), TON.ort("zombie", punkt).
## Dateien mit Nummer am Ende (treffer1, treffer2 ...) sind Varianten, es wird zufaellig gewaehlt.

const DATEI := "user://einstellungen.cfg"
# Mindestabstand in Millisekunden, damit sich gleiche Toene nicht stapeln
const ABSTAND := {"zombie": 1600, "zombie_wut": 350, "zombie_tod": 90, "seele": 120, "q_pfeil": 60, "treffer": 60, "portal_auf": 200, "portal_zu": 200, "umfallen": 90, "fluegel": 70}
const MUSIK_DB := -3.0

static var ich: Node

var toene := {}
var zuletzt := {}
var letzte_wahl := {}
var flach: Array[AudioStreamPlayer] = []
var raum: Array[AudioStreamPlayer3D] = []
var knopf: AudioStreamPlayer
var band: Array[AudioStreamPlayer] = []
var an := 0
var stueck := ""
var folge := 0
var gedimmt := false
var blenden: Array = [null, null]
var laut := {"Gesamt": 1.0, "Musik": 0.7, "Effekte": 1.0}

func _ready() -> void:
	ich = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["Musik", "Effekte"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	var ende := RegEx.create_from_string("\\d+$")
	for f in ResourceLoader.list_directory("res://ton"):
		if f.ends_with(".ogg"):
			var n := ende.sub(f.get_basename(), "")
			if not toene.has(n):
				toene[n] = []
			toene[n].append(load("res://ton/" + f))
	# Effekte halten in der Pause an, Musik und Menue nicht
	var halter := Node.new()
	halter.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(halter)
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "Effekte"
		halter.add_child(p)
		flach.append(p)
	for i in 28:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Effekte"
		p.unit_size = 7.0
		p.max_distance = 48.0
		p.panning_strength = 0.8
		halter.add_child(p)
		raum.append(p)
	knopf = AudioStreamPlayer.new()
	knopf.bus = "Effekte"
	add_child(knopf)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Musik"
		p.finished.connect(_weiter)
		add_child(p)
		band.append(p)
	var c := ConfigFile.new()
	if c.load(DATEI) == OK:
		for n in laut:
			laut[n] = clampf(float(c.get_value("ton", n, laut[n])), 0.0, 1.0)
	for n in laut:
		_bus(n)

# ---------------------------------------------------------------- Lautstaerke
func _bus(n: String) -> void:
	var i := 0 if n == "Gesamt" else AudioServer.get_bus_index(n)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(laut[n] * laut[n], 0.0001)))
	AudioServer.set_bus_mute(i, laut[n] <= 0.0)

func stellen(n: String, wert: float) -> void:
	laut[n] = clampf(wert, 0.0, 1.0)
	_bus(n)

func sichern() -> void:
	var c := ConfigFile.new()
	c.load(DATEI)
	for n in laut:
		c.set_value("ton", n, laut[n])
	c.save(DATEI)

# ---------------------------------------------------------------- Geraeusche
func _waehle(n: String, nr: int) -> AudioStream:
	if not toene.has(n):
		push_warning("Ton fehlt: " + n)
		return null
	var jetzt := Time.get_ticks_msec()
	if jetzt - int(zuletzt.get(n, -99999)) < int(ABSTAND.get(n, 25)):
		return null
	zuletzt[n] = jetzt
	var l: Array = toene[n]
	var i := nr - 1 if nr > 0 else randi() % l.size()
	if nr <= 0 and l.size() > 1 and i == int(letzte_wahl.get(n, -1)):
		i = (i + 1) % l.size()
	letzte_wahl[n] = i
	return l[i % l.size()]

## Direkt am Ohr, fuer alles was die Spielerin selbst macht
static func spiel(n: String, db := 0.0, hoehe := 1.0, streu := 0.05, nr := 0) -> void:
	if not is_instance_valid(ich):
		return
	var s: AudioStream = ich._waehle(n, nr)
	if s == null:
		return
	for p in ich.flach:
		if not p.playing:
			p.stream = s
			p.volume_db = db
			p.pitch_scale = hoehe * randf_range(1.0 - streu, 1.0 + streu)
			p.play()
			return

## Von einer Stelle in der Welt: wird mit der Entfernung leiser
static func ort(n: String, wo: Vector3, db := 0.0, hoehe := 1.0, streu := 0.07, nr := 0) -> void:
	if not is_instance_valid(ich):
		return
	var k: Camera3D = ich.get_viewport().get_camera_3d()
	if k and k.global_position.distance_to(wo) > 48.0:
		return
	for p in ich.raum:
		if not p.playing:
			var s: AudioStream = ich._waehle(n, nr)
			if s:
				p.stream = s
				p.volume_db = db
				p.pitch_scale = hoehe * randf_range(1.0 - streu, 1.0 + streu)
				p.global_position = wo
				p.play()
			return

static func klick(n := "klick") -> void:
	if is_instance_valid(ich) and ich.toene.has(n):
		ich.knopf.stream = ich.toene[n][0]
		ich.knopf.volume_db = -14.0 if n == "klick" else -10.0
		ich.knopf.play()

## Alle laufenden Effekte beenden, zum Beispiel beim Neustart
static func stille() -> void:
	if is_instance_valid(ich):
		for p in ich.flach + ich.raum:
			p.stop()

# ---------------------------------------------------------------- Musik
static func musik(n: String) -> void:
	if is_instance_valid(ich) and ich.stueck != n:
		ich.stueck = n
		ich.folge = randi() % maxi(1, ich.toene.get(n, []).size())
		ich._auflegen(1.6)

func _auflegen(dauer: float) -> void:
	var alt := band[an]
	an = 1 - an
	var neu := band[an]
	_blende(1 - an, -60.0, dauer, true)
	if not toene.has(stueck):
		return
	neu.stream = toene[stueck][folge % toene[stueck].size()]
	neu.volume_db = -40.0 if alt.playing else _ziel()
	neu.play()
	_blende(an, _ziel(), dauer, false)

func _ziel() -> float:
	return MUSIK_DB - (7.0 if gedimmt else 0.0)

func _blende(i: int, db: float, dauer: float, aus: bool) -> void:
	if blenden[i]:
		blenden[i].kill()
	var t := create_tween()
	blenden[i] = t
	t.tween_property(band[i], "volume_db", db, dauer)
	if aus:
		t.tween_callback(band[i].stop)

func _weiter() -> void:
	if not band[an].playing:
		folge += 1
		band[an].stream = toene[stueck][folge % toene[stueck].size()]
		band[an].volume_db = _ziel()
		band[an].play()

## In der Pause wird die Musik leiser
static func dimmen(ja: bool) -> void:
	if is_instance_valid(ich) and ich.gedimmt != ja:
		ich.gedimmt = ja
		ich._blende(ich.an, ich._ziel(), 0.4, false)
