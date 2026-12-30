extends "res://laeufer.gd"
## Steuerung, Kamera, Animation, Angriff, Schild, Flug und Haar-/Stoffphysik der Figur.

signal verletzt
signal gestorben

const EFFEKTE := preload("res://effekte.gd")
const SPEZIAL := preload("res://spezial.gd")
const ULT := preload("res://ult.gd")
const TON := preload("res://ton.gd")
const ULT_ORBS := 5 # so viele Orbs der eigenen Farbe laden die Ult auf (orbs.gd)
const SPEZIAL_ABKLINGZEIT := 25.0
# Duell-Schaden (Lebensleiste 100)
const HIEB_SCHADEN := 8
const E_SCHADEN := 50 # Vorstoss (auch Sturz-E): wer im schmalen Strahl steht
const E_DREH_SCHADEN := 10 # Drehung danach, nur ganz nah und nur wer nicht schon vom Stoss getroffen wurde
const E_KREIS := 2.55 # Reichweite der Drehung (Mitte zu Mitte): Ring der Klinge (SPEZIAL.RADIUS) plus Koerperbreite
const E_BREITE := 0.5 # so nah muss der Gegner an der Stossbahn sein (Meter, Mitte zu Mitte)
# Taste X (je Figur, FIGUREN.*.x): Daemonenkoenigin wird unsichtbar
const UNSICHTBAR_DAUER := 6.9
# Taste X hat keine Abklingzeit: sie laedt sich durch Schwerthiebe auf, die den Gegner treffen (E, Q, Stacheln zaehlen nicht)
const X_LADUNG := 200
# Taste X der Ritterin: kurzes Power-up im Ult-Koerper, leuchtende Lichtstaebe in Blickrichtung
const POWER_DAUER := 6.0
const STACHEL_SCHADEN := 10
const STACHEL_TAKT := 0.2
const STACHEL_TEMPO := 22.0
const STACHEL_RADIUS := 0.35 # Trefferradius
const STACHEL_LEBEN := 1.5 # Sekunden, danach verglueht der Stab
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
const BLICK := preload("res://blick.gd")
const UMHANG := preload("res://umhang.gd")
const FARBE := preload("res://farbe.gd")
const BOGEN := preload("res://bogen.gd")
const BOGEN_ULT := preload("res://bogen_ult.gd")
const ULT_SCHWENK := -2.27 # Goldpfeil: so weit schwenkt die Kamera beim Aufladen herum (130 Grad, an ihre linke Seite schraeg vorn: Bogen, Pfeil und Staub)
const ZUSTAND := preload("res://zustand.gd")
# Bogenschuetzinnen (PLAN_BOGEN.md 4.2): E = Dash
const DASH_WEITE := 5.5
const DASH_DAUER := 0.2
const DASH_SCHUTZ := 0.25 # so lange unverwundbar (auch gegen Adler und E)
const DASH_FOLGE := 3 # so viele Dashes hintereinander
const DASH_FENSTER := 3.0 # ... innerhalb dieser Zeit nach dem ersten, danach laedt E (SPEZIAL_ABKLINGZEIT)
const BOGEN_GEHEN := 1.6 # so schnell geht sie beim Spannen oder Zielen
const SCHWEBEN := 0.5 # spannt sie im Flug, sinkt sie so langsam (m/s)
const MAX_LEBEN := 1000 # Duell: lange Lebensleiste
const BLOCK_ABKLINGZEIT := 1.5
const FLUG := 4.2
const FLUG_SCHNELL := 7.0
const STEIGEN := 3.4
const FLUGZEIT := 10.0 # so lange tragen die Fluegel insgesamt
const FLUG_RUHE := 10.0 # danach bleiben sie so lange eingeklappt
const EINKLAPPEN := 0.95
const AUSKLAPPEN := 1.05
const KARTEN := preload("res://karten.gd") # Spielfeld und Flughoehe (decke) je Karte

const GEHEN := 1.45
const RENNEN := 4.4
const SPRUNG := 5.9
const MAUS := 0.0025
const ROCK_WIND := 0.9 # Staerke des Fahrtwinds am Rock (nur Figuren mit "rock_wind")
const ROCK_FOLGEN := Vector3(0.9, 0.95, 0.9) # so viel der Bewegung macht der Bezugspunkt des Rocks mit (Rest = Traegheit)
const ROCK_AUFTRIEB := 0.3 # wie weit der Wind den Rock dabei nach oben hebt
const ROCK_VORN_STEIF := 4.0 # Daemonin: Steifigkeit der vorderen Rockketten (hinten und seitlich 1.5)
const ROCK_BAUSCH := 1.3 # im freien Fall und bei Hieben im Stand: so stark bauscht sich der Rock rundum auf
const OBERKOERPER := ["spine", "chest", "neck", "head", "clav", "upperarm", "forearm", "hand", "wing"]

# Auswaehlbare Kaempferinnen. Klinge in der Ruhelage des Modells: 10 cm vor der Spitze, am Griff, Spitze
const FIGUREN := {
	"ritterin": {"name": "Ritterin", "modell": "res://modelle/ritterin.glb",
		"klinge_a": Vector3(-0.483, 0.105, 0.392), "klinge_0": Vector3(-0.335, 0.86, 0.185), "klinge_b": Vector3(-0.503, 0.012, 0.419),
		"koerper": "Ritterin", "ult_aus": ["Stoff_Top", "Stoff_Hose", "Knopf"], "haut_schatten": true, "x": "power"},
	"daemon": {"name": "Dämonenkönigin", "modell": "res://modelle/daemon.glb",
		"klinge_a": Vector3(-0.511, 0.101, 0.414), "klinge_0": Vector3(-0.438, 0.846, 0.331), "klinge_b": Vector3(-0.520, 0.002, 0.425),
		# Ult: zerspringt mit dem Koerper; ult_aus = Materialien im Ult-Koerper, die waehrend der Ult unsichtbar sind
		"koerper": "Daemonin", "huelle": ["Innenhaut", "Rock"], "ult_aus": ["Stoff_Top", "Stoff_Hose", "Knopf"], "violett": true, "haut_schatten": true, "x": "unsichtbar",
		"rock_wind": true, # Rock weht im Fahrtwind (gegen die Bewegung), siehe _rock
		"bein_kapsel": 0.10}, # Oberschenkel als Kapsel (Radius): sie sind kraeftiger, sonst drueckt das Bein beim Sprinten durch den Rock
	# Bogenschuetzinnen (PLAN_BOGEN.md): Linksklick spannt, Rechtsklick zielt, E = Dash, X = Eis- bzw. Feuerpfeil.
	# Beide haben eigene Modelle mit Bogen (bogen.gd; der Recurve der Frostschuetzin: die Sehne liegt an den Enden auf),
	# Aermeln als Stoff (umhang.gd, stoff_daten.gd) und zweitem Skin.
	"frost": {"name": "Frostschützin", "modell": "res://modelle/frost.glb", "waffe": "bogen",
		# klinge_*: nur fuer die Schwertspur und den Finisher, bei den Bogenschuetzinnen ohne Bedeutung (Werte wie bei der Flamme)
		"klinge_a": Vector3(-0.511, 0.101, 0.414), "klinge_0": Vector3(-0.438, 0.846, 0.331), "klinge_b": Vector3(-0.520, 0.002, 0.425),
		"koerper": "Frost", "huelle": ["AermelR", "AermelL"], "haut_schatten": true, "x": "eis", "ton": "eis",
		"rock_wind": true, "bein_kapsel": 0.085,
		"q_fetzen": Color(0.62, 0.80, 1.0), "q_form": "seide", "q_glanz": "eis", # Goldpfeil: blaue Seidenfetzen und Eiskristalle
		"effekt": Color(0.55, 0.88, 1.0), "pfeil_schaft": Color(0.94, 0.94, 0.92), "pfeil_feder": Color(0.45, 0.70, 1.0),
		"bogen_farbe": Color(0.93, 0.94, 0.96), "bogen_zier": Color(0.72, 0.80, 0.92), "sehne": Color(0.90, 0.95, 1.0)},
	"flamme": {"name": "Flammenschützin", "modell": "res://modelle/flamme.glb", "waffe": "bogen",
		"klinge_a": Vector3(-0.511, 0.101, 0.414), "klinge_0": Vector3(-0.438, 0.846, 0.331), "klinge_b": Vector3(-0.520, 0.002, 0.425),
		"koerper": "Flamme", "huelle": ["AermelR", "AermelL"], "haut_schatten": true, "x": "feuer", "ton": "feuer",
		"rock_wind": true, "bein_kapsel": 0.085,
		"q_fetzen": Color(0.80, 0.08, 0.06), "q_form": "blatt", "q_glanz": "glut", # Goldpfeil: rote Bluetenblaetter und Glut
		"effekt": Color(1.0, 0.45, 0.15), "pfeil_schaft": Color(0.09, 0.08, 0.08), "pfeil_feder": Color(0.85, 0.12, 0.08),
		"bogen_farbe": Color(0.08, 0.07, 0.07), "bogen_zier": Color(0.90, 0.70, 0.30), "sehne": Color(0.95, 0.90, 0.85)},
}
static var figur := "ritterin" # Auswahl im Hauptmenue (die gespielte Figur)
static var gegner_figur := "" # Training: Figur des Uebungsgegners ("" = passend zur eigenen, standard_gegner)

## Naechste Figur in der Reihe (Knoepfe im Menue)
static func naechste_figur(f: String) -> String:
	var l: Array = FIGUREN.keys()
	return l[(l.find(f) + 1) % l.size()]

## Uebungsgegner, wenn nichts gewaehlt ist: Schwertkaempferinnen gegeneinander, Bogenschuetzinnen gegen eine Schwertkaempferin
static func standard_gegner(f: String) -> String:
	return {"ritterin": "daemon", "daemon": "ritterin", "frost": "ritterin", "flamme": "daemon"}.get(f, "ritterin")
var art := "" # Figur dieser Instanz (leer = figur). Die Uebungspuppe ist die jeweils andere.
var puppe := false # Uebungsgegner im Training: laeuft allein herum, keine Steuerung, keine Kamera
var netz := false # Netz-Gegnerin im Online-Duell: Figur der anderen Spielerin, Zustand kommt aus sync.gd
var sync: Node = null # Online-Duell: Abgleich (sync.gd). Die eigene Figur meldet ihm ihre Aktionen.
var netz_peer := 0 # Netz-Kopie: Peer-ID der Spielerin, deren Figur sie zeigt
var violett := false # Effektfarbe dieser Figur (farbe.gd), vor jedem Bild wieder gesetzt
static var geladen := {} # bleibt im Speicher, damit der Wechsel schnell geht

var modell: Node3D
var skelett: Skeleton3D
var baum: AnimationTree
var arm: SpringArm3D
var kamera: Camera3D
var zustand := ""
var leben := MAX_LEBEN
var schutz := 0.0 # unverwundbar (Rundenstart, waehrend E, Q, Sturzhieb)
var treffer_schutz := 0.0 # kurz nach einem Treffer: nur gegen Faehigkeiten (Schwerthiebe zaehlen immer)
var blitz: ShaderMaterial = null # Aufleuchten bei Treffern (gluehender Rand wie frueher bei den Zombies)
var blitz_kraft := 0.0
var _blitz_ms := -10000
var _blitz_teile: Array = []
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
var e_vorn := {} # je Gegner: wie weit vorn er beim Stoss-Beginn stand (Stossrichtung)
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
var blick: SkeletonModifier3D # Oberkoerper folgt waehrend des Power-ups dem Blick nach oben/unten
var umhang: SkeletonModifier3D # nur bei der Daemonenkoenigin
var traegheit: Node3D
var traegheit_rock: Node3D
var rock_aussen: Array[Vector3] = [] # je Rock-Kette: waagerechte Richtung vom Becken aus (Skelett-Raum) # eigener Bezugspunkt fuer einen Rock mit Fahrtwind (folgt fast ganz, nur leichte Traegheit)
var klinge_0 := Vector3.ZERO
var zoom := 3.6
var kamera_yaw := 0.0
var kamera_pitch := -0.15
var ult_hub := 0.0 # Ult mit Bannkreis beim Gegner: Kamera etwas hoeher, damit man ueber sie hinweg den Kreis sieht
var schulter := 0.0 # Power-up: Kamera rueckt ueber die rechte Schulter, damit man die Lichtstaebe fliegen sieht
var ult_seite := 0.0 # Goldpfeil: Kamera schwenkt beim Aufladen zur Seite (0 = hinter ihr, 1 = an ihrer linken Seite)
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
var spur_gold := false # finisher.gd: goldene, breitere und laenger nachleuchtende Spur (sonst wie immer)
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
var unsichtbar_zeit := 0.0
var x_ladung := 0 # Hieb-Schaden seit dem letzten X (voll bei X_LADUNG)
var tarn := 0.0 # 0 sichtbar, 1 unsichtbar (weich ueberblendet)
var _tarn_netze: Array = []
var power_zeit := 0.0
var stachel_takt := 0.0
var stachel_seite := 0
var stacheln: Array = [] # {k: Node3D, v: Vector3, zeit: float, ring: Node3D, funken: CPUParticles3D}
static var _stachel_teile := {} # Netze und Materialien der Lichtstaebe, einmal gebaut
var ult_blitz := 0.0
var ult_effekt: Node3D
var power_effekt: Node3D # power.gd: Aufreiss-Effekt des Power-ups (Taste X der Ritterin)
var im_finisher := false # finisher.gd steuert die Figur (keine Steuerung, kein Netz-Zustand, keine Treffer)
var finisher_tod := false # durch Schwerthieb besiegt: Finisher statt Umfallen, sie bleibt bis zur naechsten Runde stehen
var bogen: Node3D = null # Bogenschuetzinnen: Bogen, Zielen und Pfeile (bogen.gd)
var bogen_ult: Node3D = null # Bogenschuetzinnen: Goldpfeil auf Q (bogen_ult.gd)
var farb_ton := "" # Effektfarbe der Bogenschuetzinnen (farbe.gd): "eis" oder "feuer"
var zustand_fx: Node = null # Eis und Feuer auf dieser Figur (zustand.gd)
var dash_zeit := 0.0 # E der Bogenschuetzinnen: laufender Dash (Sekunden seit Beginn)
var dash_nr := 0 # so viele Dashes der laufenden Folge sind verbraucht
var dash_fenster := 0.0 # so lange gehen noch weitere Dashes der Folge
var dash_richtung := Vector3.ZERO
var dash_art := "" # zurueck, links, rechts, vor, salto
var dash_boden := true # am Boden begonnen: nie von allein in den Abgrund
var dash_yaw := 0.0 # Blickrichtung des Modells beim Start
var dash_bild := 0.0 # Takt der Nachbilder

func start(p: Vector3) -> void:
	startpunkt = p
	_versetzen(p)

func _ready() -> void:
	_form(0.27, 1.72)
	collision_mask = 1 | 2 # Karte und die andere Kaempferin: man laeuft nicht durcheinander durch
	if art == "":
		art = figur
	if puppe or netz:
		add_to_group("gegner")
	# Effekte entstehen in der Farbe dieser Figur, auch bei Puppe und Netz-Gegnerin
	violett = FIGUREN[art].get("violett", false)
	farb_ton = FIGUREN[art].get("ton", "")
	FARBE.fuer(self)
	if not geladen.has(art):
		geladen[art] = load(FIGUREN[art].modell)
	modell = geladen[art].instantiate()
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
	if not puppe and not netz:
		kamera.make_current()

	_animationen()
	skelett.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	fuesse = FUSS.new()
	fuesse.einrichten(self, skelett)
	# Reihenfolge: Blick vor Haarphysik und Wippe, beide arbeiten auf der geneigten Brust weiter
	blick = BLICK.new()
	blick.einrichten(self, skelett)
	_physik_knochen()
	wippe = WIPPE.new()
	wippe.einrichten(self, skelett)
	if skelett.find_bone("wingR0_0") >= 0:
		umhang = UMHANG.new()
		umhang.einrichten(self, skelett)
	_schwertspur()
	hand_alt = modell.find_child("HandL", true, false)
	hand_neu = modell.find_child("FaustL", true, false)
	if hand_neu:
		hand_neu.visible = false
	if FIGUREN[art].get("waffe", "") == "bogen":
		# Bogenschuetzinnen haben keinen Schild (Platzhalter: der Schild der geliehenen Figur kommt ganz weg)
		var sch := modell.find_child("Schild", true, false)
		if sch:
			sch.get_parent().remove_child(sch)
			sch.queue_free()
	effekt = SPEZIAL.new()
	add_child(effekt)
	effekt.einrichten(self, klinge_0, klinge_b)
	ult_effekt = ULT.new()
	add_child(ult_effekt)
	ult_effekt.einrichten(self, klinge_0, klinge_b)
	power_effekt = preload("res://power.gd").new()
	add_child(power_effekt)
	power_effekt.einrichten(self)
	if FIGUREN[art].get("waffe", "") == "bogen":
		bogen = BOGEN.new()
		bogen.name = "Bogen"
		add_child(bogen)
		bogen.einrichten(self)
		bogen_ult = BOGEN_ULT.new()
		bogen_ult.name = "Goldpfeil"
		add_child(bogen_ult)
		bogen_ult.einrichten(self)
	zustand_fx = ZUSTAND.new()
	zustand_fx.name = "Zustand"
	add_child(zustand_fx)
	zustand_fx.einrichten(self)
	FARBE.violett = FIGUREN[figur].get("violett", false) # wieder die Farbe der eigenen Figur
	FARBE.ton = FIGUREN[figur].get("ton", "")
# ---------------------------------------------------------------- Animation
const LAGEN := ["idle", "walk", "run", "air", "fly", "glide", "death"]
var eigene_dashes := false # Modell hat eigene Dash-Bewegungen (dash_zurueck, _links, _rechts, _vor, _salto)
var eigene_ult_bogen := false # Modell hat die Goldpfeil-Haltung (ult_bogen, als "ult" abgespielt)
var eigene_ult_schuss := false # Modell hat ult_schuss (frueher Klick beim Goldpfeil: gleich in den Schuss schneiden)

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
	# Eigene Dash-Bewegungen der Bogenschuetzinnen (ganzer Koerper, Drehung und Salto stecken in der Animation)
	eigene_dashes = ap.has_animation("dash_zurueck")
	eigene_ult_bogen = ap.has_animation("ult_bogen")
	if eigene_dashes:
		for n in ["dash_zurueck", "dash_links", "dash_rechts", "dash_vor", "dash_salto"]:
			var da := AnimationNodeAnimation.new()
			da.animation = n
			bt.add_node("a_" + n, da)
			var dn := AnimationNodeOneShot.new()
			dn.fadein_time = 0.03
			dn.fadeout_time = 0.12
			bt.add_node(n, dn)
			bt.connect_node(n, 0, vorher)
			bt.connect_node(n, 1, "a_" + n)
			vorher = n
	# Goldpfeil frueh abgeschossen: die Ult-Animation zielt noch bis 5.0 s, darum eine eigene Schuss-Bewegung
	eigene_ult_schuss = ap.has_animation("ult_schuss")
	if eigene_ult_schuss:
		var ua := AnimationNodeAnimation.new()
		ua.animation = "ult_schuss"
		bt.add_node("a_ult_schuss", ua)
		var uo := AnimationNodeOneShot.new()
		uo.fadein_time = 0.05
		uo.fadeout_time = 0.2
		bt.add_node("ult_schuss", uo)
		bt.connect_node("ult_schuss", 0, vorher)
		bt.connect_node("ult_schuss", 1, "a_ult_schuss")
		vorher = "ult_schuss"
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
	if FIGUREN[art].get("rock_wind", false):
		traegheit_rock = Node3D.new()
		traegheit_rock.top_level = true
		traegheit_rock.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(traegheit_rock)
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
		sim.set_radius(i, 0.03 if traegheit_rock and not haar else 0.02)
		sim.set_enable_all_child_collisions(i, true)
		sim.set_center_from(i, SpringBoneSimulator3D.CENTER_FROM_NODE)
		sim.set_center_node(i, sim.get_path_to(traegheit_rock if traegheit_rock and not haar else traegheit))
		if not haar:
			rock_ketten.append(i)
			# Richtung der Kette vom Becken aus (waagerecht, im Modell): der Fahrtwind trifft vor allem den Rock hinten und an den Seiten
			var aussen := skelett.get_bone_global_rest(skelett.find_bone(k + "_0")).origin - skelett.get_bone_global_rest(skelett.find_bone("hips")).origin
			aussen.y = 0.0
			rock_aussen.append(aussen.normalized())
			# bei der Ritterin wehen die zwei langen Seitenteile (rock3, rock9) weniger hoch; der Rock der Daemonin ist rundum gleich
			rock_faktor.append(0.4 if art == "ritterin" and k in ["rock3", "rock9"] else 1.0)
			if traegheit_rock:
				# vorn folgt der Rock der Animation (dort geht er mit dem Oberschenkel mit) enger, sonst drueckt das Bein beim Sprinten durch
				var vorn := aussen.normalized().dot(Vector3.BACK)
				sim.set_stiffness(i, lerpf(1.5, ROCK_VORN_STEIF, smoothstep(0.2, 0.8, vorn)))
	rock_sim = sim
	# Koerper als Kapseln, damit Haare und Rock nicht hindurchfallen
	_kapsel(sim, "chest", "neck", 0.105)
	_kapsel(sim, "spine", "chest", 0.10)
	var bein: float = FIGUREN[art].get("bein_kapsel", 0.075)
	_kapsel(sim, "thighR", "shinR", bein)
	_kapsel(sim, "thighL", "shinL", bein)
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
	klinge_a = inv * FIGUREN[art].klinge_a # nur die letzten 10 cm der Klinge
	klinge_0 = inv * FIGUREN[art].klinge_0
	klinge_b = inv * FIGUREN[art].klinge_b
	skelett.skeleton_updated.connect(_spur_messen)
	spur = MeshInstance3D.new()
	spur.top_level = true
	spur.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	spur.mesh = ImmediateMesh.new()
	spur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float gold = 0.0; // 1 = goldene Finisher-Spur (finisher.gd)
void fragment() {
	// UV.x: 0 = altes Ende, 1 = an der Klinge.  UV.y: 0 = innen, 1 = Spitze
	float laengs = smoothstep(0.0, 1.0, UV.x);
	float quer = pow(smoothstep(0.0, 0.9, UV.y), 1.6) * (1.0 - smoothstep(0.90, 1.0, UV.y));
	vec3 normal = mix(vec3(0.45, 0.68, 1.0), vec3(1.0), quer * laengs);
	// Gold: kraeftiger Bernstein aussen, heller Kern zur Klinge hin, deutlich heller (leuchtet)
	float kern = pow(quer, 3.0) * laengs;
	vec3 goldfarbe = mix(vec3(0.95, 0.42, 0.04), vec3(1.0, 0.70, 0.18), quer) * 1.35 + vec3(1.0, 0.82, 0.40) * kern * 0.9;
	ALBEDO = mix(normal, goldfarbe, gold);
	ALPHA = mix(laengs * laengs * quer * 0.85, laengs * (0.25 + 0.75 * quer) * 0.95, gold);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	spur.material_override = m
	add_child(spur)

func _spur_messen() -> void:
	if angriff_zeit < hieb.von - (0.06 if spur_gold else 0.01) or angriff_zeit > hieb.bis + (0.10 if spur_gold else 0.03):
		return
	var g := skelett.global_transform * skelett.get_bone_global_pose(hand)
	var a := g * (klinge_a.lerp(klinge_0, 0.55) if spur_gold else klinge_a) # Gold: breiter, fast die halbe Klinge
	var b := g * klinge_b
	if spur_punkte.is_empty() or b.distance_to(spur_punkte[-1][1]) > 0.02:
		spur_punkte.append([a, b, 1.0, g * klinge_0])

func _drehen_zu(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.normalized().slerp(b.normalized(), t) * lerpf(a.length(), b.length(), t)

func _spur_zeichnen(delta: float) -> void:
	for p in spur_punkte:
		p[2] -= delta / (0.26 if spur_gold else 0.075)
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
			im.surface_add_vertex(aussen.lerp(innen, alter * (0.9 if spur_gold else 0.22)))
			im.surface_set_uv(Vector2(alter, 1.0))
			im.surface_add_vertex(aussen)
	im.surface_end()

# ---------------------------------------------------------------- Eingabe
func _unhandled_input(ev: InputEvent) -> void:
	if not steuerbar or im_finisher:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := MAUS * (0.6 if bogen and (bogen.zielt or bogen_ult.zielt_jetzt()) else 1.0) # beim Zielen feiner
		kamera_yaw -= ev.relative.x * m
		kamera_pitch = clampf(kamera_pitch - ev.relative.y * m, -1.2, 0.9)
	elif ev is InputEventMouseButton and not ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT and bogen:
			bogen.spannen(false) # Bogen: loslassen = Schuss
	elif ev is InputEventMouseButton and ev.pressed:
		match ev.button_index:
			MOUSE_BUTTON_LEFT:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				elif bogen and ult_zeit > 0.0:
					bogen_ult.klick() # Goldpfeil: Linksklick = Schuss (ab der Zielphase)
				elif bogen:
					bogen.spannen(true) # Bogen: halten = spannen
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
			KEY_X:
				x_faehigkeit()

## Taste E: Schild auf den Ruecken, Schwert beidhaendig, Vorstoss und Drehung
func besondere_attacke() -> void:
	if bogen:
		_dash_start()
		return
	if not lebt() or ult_zeit > 0.0 or spezial_zeit > 0.0 or hieb_sturz > 0.0 or spezial_pause > 0.0 or eingefroren():
		return
	if angriff_zeit > 0.0:
		for k in [1, 2, 3]:
			baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	fliegt = false
	stoss = Vector3.ZERO
	_tarnung_ende()
	spezial_zeit = 0.0001
	spezial_pause = SPEZIAL_ABKLINGZEIT
	_ton("e_laden", -4.0, 1.0, 0.0)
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
			var kand: Array[Vector2] = KARTEN.rettungspunkte(global_position) # Whitechapel: Hochebene
			if kand.is_empty(): # Ruinen: wie bisher zum naechsten Punkt des Navigationsnetzes
				var q := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, global_position + Vector3.DOWN * 2.0)
				var h := strahl(global_position + Vector3.UP * 0.9, q + Vector3.UP * 0.3)
				if h.is_empty() and q.distance_to(global_position) < 22.0:
					sturz = true
					sturz_ziel = q
			for z: Vector2 in kand:
				var oben := strahl(Vector3(z.x, maxf(global_position.y + 12.0, 30.0), z.y), Vector3(z.x, -6.0, z.y))
				if oben.is_empty():
					continue
				var q: Vector3 = oben.position
				if q.y < global_position.y + 1.0 and q.distance_to(global_position) < 22.0 and strahl(global_position + Vector3.UP * 0.9, q + Vector3.UP * 0.3).is_empty():
					sturz = true
					sturz_ziel = q
					break
	baum.set("parameters/%s/request" % ("sturz" if sturz else "spezial"), AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_melde("e", [sturz])

func _spezial_ziel() -> Vector3:
	# Genau in Blickrichtung der Kamera: man muss selbst zielen (schmaler Strahl).
	# Nur die Hoehe passt sie an, wenn ein Gegner fast genau im Blick ist (z. B. in der Luft)
	var r := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	for g in gegner_liste():
		if g == self or not g.lebt() or not g.sichtbar():
			continue
		var d: Vector3 = g.global_position - global_position
		var f := Vector3(d.x, 0, d.z)
		if f.length() > 12.0 or f.length() < 0.3 or r.dot(f.normalized()) < 0.985:
			continue
		if absf(d.y) > 0.9:
			var waag := r * f.length()
			return (waag + Vector3.UP * clampf(d.y, -f.length() * 0.7, f.length() * 0.7)).normalized()
	return r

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
		_ton("e_stoss", -1.0, 1.0, 0.03)
		_ton("frau_e", -3.0, 1.0, 0.02)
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

	# --- Am Gegner vorbei: steht er neben der Stossbahn, haelt sie an, sobald sie auf seiner Hoehe ist.
	# So trifft ihn wenigstens die Drehung danach (vorher stiess sie an ihm vorbei und drehte sich zu weit weg).
	if vorher_t < SPEZIAL.STOSS and t >= SPEZIAL.STOSS:
		e_vorn.clear()
		for g in gegner_liste():
			if g != self and is_instance_valid(g):
				e_vorn[g] = (g.global_position - von).dot(flach)
	if t >= SPEZIAL.STOSS and t < SPEZIAL.STOSS_ENDE and not gebremst:
		for g in gegner_liste():
			if g == self or not g.lebt() or g in aufgespiesst or float(e_vorn.get(g, -9.0)) < -0.5:
				continue
			var d: Vector3 = g.global_position - global_position
			var f := Vector3(d.x, 0, d.z)
			if f.dot(flach) < 0.35 and f.length() < E_KREIS and absf(d.y) < 2.0:
				gebremst = true
				velocity = Vector3(0, minf(velocity.y, 0.0), 0)
				break
	# --- Aufspiessen: wer auf dem Weg steht, bleibt an der Klinge haengen
	if t >= SPEZIAL.STOSS and t < SPEZIAL.DREH:
		wucht = maxf(wucht, 0.8)
		if not gebremst or t < 0.955:
			_aufspiessen(von - flach * 0.3, spezial_richtung * 1.7, E_BREITE)
	# --- Drehung: alles im Umkreis
	if vorher_t < SPEZIAL.DREH and t >= SPEZIAL.DREH:
		wucht = 2.6
		halt(0.07, 0.3)
		_ton("e_dreh", -2.0, 1.0, 0.03)
	# Wen die Klinge im Kreis erreicht (Ring bis RADIUS plus Koerperbreite), den trifft sie, sobald sie vorbeistreicht.
	# Prallt der Treffer an einem kurzen Schutz ab ("nichts"), versucht sie es bis kurz nach der Drehung weiter.
	if t >= SPEZIAL.DREH and t < SPEZIAL.DREH_ENDE + 0.3:
		var weit := TAU * dreh_fortschritt(t) + 0.5
		for g in gegner_liste():
			if g == self or not g.lebt() or g in aufgespiesst:
				continue
			var d: Vector3 = g.global_position - global_position
			var f := Vector3(d.x, 0, d.z)
			var hinter := fposmod(atan2(f.x, f.z) - winkel, TAU)
			if f.length() < E_KREIS and absf(d.y) < 2.2 and hinter < weit:
				if schlag(g, global_position, E_DREH_SCHADEN, 0.4) != "nichts":
					aufgespiesst.append(g)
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
			_ton("e_stoss", -3.0, 1.0, 0.03)
			_ton("frau_sturz", -3.0, 1.0, 0.02)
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
	_aufspiessen(von, Vector3.DOWN * 0.4, 0.9)
	if global_position.distance_to(sturz_ziel) < 0.02:
		_aufprall()

func _sturz_zielen() -> void:
	var h := strahl(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 60.0)
	if h and h.position.y > -6.0:
		sturz_ziel = h.position
	# Steht ein Gegner unten in der Naehe, landet sie direkt neben ihm (Aufprall und Drehung treffen dann sicher)
	var bester: Vector3 = Vector3.INF
	var am_naechsten := 5.0
	for g in gegner_liste():
		if g == self or not g.lebt() or not g.sichtbar():
			continue
		var p: Vector3 = g.global_position
		var waag := Vector2(p.x - global_position.x, p.z - global_position.z)
		if p.y > global_position.y + 0.5 or waag.length() > am_naechsten:
			continue
		var zu := Vector3(-waag.x, 0, -waag.y).normalized() if waag.length() > 0.05 else Vector3.ZERO
		var c := p + zu * 0.9
		var unten := strahl(c + Vector3.UP * 1.0, c + Vector3.DOWN * 3.0)
		if unten.is_empty() or not strahl(global_position + Vector3.UP * 0.9, unten.position + Vector3.UP * 0.4).is_empty():
			continue
		am_naechsten = waag.length()
		bester = unten.position
	if bester != Vector3.INF:
		sturz_ziel = bester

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
	_ton("e_aufprall", 0.0, 1.0, 0.03)
	_melde("e_aufprall", [global_position])
	for g in gegner_liste():
		if g != self and g.lebt() and not g in aufgespiesst and g.global_position.distance_to(global_position) < 1.6:
			aufgespiesst.append(g)
			schlag(g, global_position, E_SCHADEN, 0.6)

## Vorstoss: trifft nur, wer im schmalen Strahl steht (Abstand zur Stossbahn unter "weite"), jeden nur einmal
func _aufspiessen(von: Vector3, nach: Vector3, weite: float) -> void:
	for g in gegner_liste():
		if g == self or not g.lebt() or g in aufgespiesst:
			continue
		var u: Vector3 = g.global_position + Vector3.UP * 0.3
		var o: Vector3 = g.global_position + Vector3.UP * 1.5
		var n := Geometry3D.get_closest_points_between_segments(von + Vector3.UP, global_position + Vector3.UP + nach, u, o)
		if n[0].distance_to(n[1]) < weite:
			aufgespiesst.append(g)
			schlag(g, global_position, E_SCHADEN, 0.6)
			_ton("treffer_schwer", -2.0, 1.0, 0.07)
			wucht = 2.0
			halt(0.07)

func _spezial_ende() -> void:
	sturz = false
	spezial_zeit = 0.0
	Engine.time_scale = 1.0
	if hand_neu:
		hand_neu.visible = false
	if hand_alt:
		hand_alt.visible = true
	modell.rotation.y = wrapf(modell.rotation.y, -PI, PI)
	aufgespiesst.clear()

# ---------------------------------------------------------------- Dash (E der Bogenschuetzinnen)
## Kurzer Dash in Laufrichtung (ohne Taste nach hinten), bis zu drei innerhalb von 3 s, danach laedt E 25 s.
## r: Richtung von aussen (Uebungsgegner), sonst aus WASD und Kamera.
func _dash_start(r := Vector3.ZERO) -> void:
	if not lebt() or ult_zeit > 0.0 or dash_zeit > 0.0 or im_finisher or eingefroren():
		return
	if dash_nr >= DASH_FOLGE or (dash_nr == 0 and spezial_pause > 0.0) or (dash_nr > 0 and dash_fenster <= 0.0):
		return
	if r == Vector3.ZERO and (puppe or netz):
		r = -modell.global_basis.z # Uebungsgegner ohne Vorgabe: nach hinten
	elif r == Vector3.ZERO:
		var ein := Vector3(_taste(KEY_D) - _taste(KEY_A), 0, _taste(KEY_S) - _taste(KEY_W))
		if ein.length() < 0.1:
			ein = Vector3.BACK # ohne Taste: nach hinten
		r = ein.normalized().rotated(Vector3.UP, kamera_yaw)
	r.y = 0.0
	if r.length() < 0.01:
		return
	dash_richtung = r.normalized()
	dash_nr += 1
	if dash_nr == 1:
		dash_fenster = DASH_FENSTER
	dash_zeit = 0.0001
	dash_bild = 0.0
	schutz = maxf(schutz, DASH_SCHUTZ)
	dash_boden = boden
	# Art der Bewegung zur Blickrichtung: zurueck gleiten, zur Seite drehen, vor springen, der dritte zurueck ist ein Salto
	var vor := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var dv := dash_richtung.dot(vor)
	if dv < -0.5:
		dash_art = "salto" if dash_nr == DASH_FOLGE else "zurueck"
	elif dv > 0.5:
		dash_art = "vor"
	else:
		dash_art = "rechts" if dash_richtung.dot(vor.cross(Vector3.UP)) > 0.0 else "links"
	dash_yaw = modell.rotation.y
	if dash_art == "vor":
		dash_yaw = atan2(dash_richtung.x, dash_richtung.z)
	blockt = false
	stoss = Vector3.ZERO
	if eigene_dashes:
		baum.set("parameters/dash_%s/request" % dash_art, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if bogen:
		_ton("dash_wusch", -4.0, 1.0, 0.08)
	else:
		_ton("schwung", -5.0, 1.4, 0.06)
		_ton("fluegel", -12.0, 1.6, 0.06)
	_melde("dash", [dash_richtung, dash_art])

func _dash_takt(delta: float) -> void:
	dash_zeit += delta
	var k := clampf(dash_zeit / DASH_DAUER, 0.0, 1.0)
	block_kraft = 0.0
	baum.set("parameters/block/blend_amount", 0.0)
	var tempo := DASH_WEITE / DASH_DAUER
	velocity.x = dash_richtung.x * tempo
	velocity.z = dash_richtung.z * tempo
	if not boden:
		velocity.y = 0.0 # in der Luft waagerecht
	if dash_boden:
		# Vom Boden aus nie von allein in den Abgrund (ueber eine Kante auf tieferen Boden geht)
		var o := global_position + dash_richtung * 0.9 + Vector3.UP * 0.7
		var unten := strahl(o, o + Vector3.DOWN * 60.0)
		if unten.is_empty() or unten.position.y < -6.0:
			velocity.x = 0.0
			velocity.z = 0.0
	folge = 16.0
	var von := global_position
	laufen(delta)
	_traegheit_folgen(global_position - von, false)
	_dash_haltung(k)
	fuesse.soll = 1.0 if boden and dash_art == "zurueck" else 0.0
	dash_bild -= delta
	if dash_bild <= 0.0 and bogen and dash_zeit < DASH_DAUER * 0.9:
		dash_bild = 0.055
		bogen.nachbild()
	if dash_zeit >= DASH_DAUER or not lebt():
		_dash_ende()

## Haltung im Dash (bis die Modelle eigene Bewegungen haben): zur Seite drehen, tief gleiten, vor springen, Salto
func _dash_haltung(k: float) -> void:
	if eigene_dashes:
		# eigene Animation: nur die Blickrichtung halten
		modell.basis = Basis(Vector3.UP, dash_yaw)
		modell.position = Vector3.ZERO
		return
	var w := smoothstep(0.0, 1.0, k)
	var yaw := dash_yaw
	var flip := 0.0
	var hub := 0.0
	var neig := 0.0
	match dash_art:
		"links":
			yaw = dash_yaw + TAU * w
		"rechts":
			yaw = dash_yaw - TAU * w
		"zurueck":
			hub = -0.22 * sin(PI * k)
			neig = -0.30 * sin(PI * k)
		"vor":
			hub = 0.30 * sin(PI * k)
			neig = 0.45 * sin(PI * k)
		"salto":
			flip = -TAU * w
			hub = 0.45 * sin(PI * k)
	var b := Basis(Vector3.UP, yaw)
	if flip != 0.0:
		# Drehung um die Hueftmitte
		var dreh := Basis(b.x.normalized(), flip)
		var mitte := Vector3.UP * 0.95
		modell.basis = dreh * b
		modell.position = mitte - dreh * mitte + Vector3.UP * hub
	else:
		modell.basis = b * Basis(Vector3.RIGHT, neig)
		modell.position = Vector3.UP * hub

func _dash_ende() -> void:
	dash_zeit = 0.0
	modell.position = Vector3.ZERO
	modell.basis = Basis(Vector3.UP, wrapf(dash_yaw, -PI, PI))
	# kaum Schwung danach: die Weite bleibt bei 5,5 m
	velocity.x = dash_richtung.x * 1.2
	velocity.z = dash_richtung.z * 1.2

## Dash-Folge: nach dem dritten Dash oder 3 s nach dem ersten laedt E wieder (SPEZIAL_ABKLINGZEIT)
func _dash_folge(delta: float) -> void:
	if dash_nr <= 0:
		return
	dash_fenster = maxf(0.0, dash_fenster - delta)
	if dash_zeit <= 0.0 and (dash_fenster <= 0.0 or dash_nr >= DASH_FOLGE):
		dash_nr = 0
		dash_fenster = 0.0
		spezial_pause = SPEZIAL_ABKLINGZEIT

## Wie viele Dashes gehen gerade noch (HUD)?
func dash_rest() -> int:
	if dash_nr > 0:
		return DASH_FOLGE - dash_nr if dash_fenster > 0.0 else 0
	return DASH_FOLGE if spezial_pause <= 0.0 else 0

## Eispfeil (zustand.gd): eingefroren, keine Bewegung und keine Faehigkeiten
func eingefroren() -> bool:
	return zustand_fx != null and zustand_fx.eingefroren()

## Eis oder Feuer: Fluegel bzw. Umhang sind weg, bis die Kleidung nachgewachsen ist
func flug_gesperrt() -> bool:
	return zustand_fx != null and zustand_fx.flug_gesperrt()

## zustand.gd: ein Eispfeil hat getroffen. Alles bricht ab, in der Luft haengt sie fest.
func eis_start() -> void:
	for n in ["attack1", "attack2", "attack3", "blockhit", "hit", "spezial", "sturz", "aufprall", "hsturz", "haufprall"]:
		baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	block_kraft = 0.0
	baum.set("parameters/block/blend_amount", 0.0)
	fliegt = false
	faellt = false
	stoss = Vector3.ZERO
	velocity = Vector3.ZERO
	if spezial_zeit > 0.0:
		_spezial_ende()
	hieb_sturz = 0.0
	if dash_zeit > 0.0:
		_dash_ende()
	if bogen:
		bogen.abbrechen()

## zustand.gd: ein Feuerpfeil hat getroffen. Fliegt sie, faellt sie (Laufen, Angriff und Block gehen weiter).
func brand_start() -> void:
	if fliegt:
		fliegt = false
		faellt = true

## zustand.gd: Brandschaden (jede Sekunde). Kein Finisher, laedt kein X, Leben kommt online ueber sync.gd an.
func brand_schaden(n: int) -> void:
	if not lebt() or im_finisher or netz:
		return
	leben = maxi(0, leben - n)
	verletzt.emit()
	_blitzen()
	if leben <= 0:
		_tarnung_ende()
		_sterben(false)

## Mitte des Kopfes (Welt): Trefferkugel fuer Kopftreffer (pfeil.gd)
var _kopf_k := -2
func kopf_mitte() -> Vector3:
	if _kopf_k == -2:
		_kopf_k = skelett.find_bone("head")
	if _kopf_k < 0:
		return global_position + Vector3.UP * (1.62 + modell.position.y)
	var g := skelett.global_transform * skelett.get_bone_global_pose(_kopf_k)
	return g.origin + g.basis.y.normalized() * 0.10

## bogen.gd: ein Pfeil ist abgeschossen (online fliegt bei der anderen eine Kopie zum Ansehen)
func melde_schuss(p: Vector3, v: Vector3, a: String) -> void:
	_melde("schuss", [p, v, a])

## Taste X: Faehigkeit der Figur. Daemonenkoenigin: 6,9 s unsichtbar (ein eigener Angriff beendet es frueher, Treffer nicht).
## Keine Abklingzeit: X geht nur, wenn die Ladung voll ist (X_LADUNG Hieb-Schaden am Gegner).
func x_faehigkeit() -> void:
	if bogen:
		# Bogenschuetzinnen: der naechste Pfeil wird zum Eis- bzw. Feuerpfeil (PLAN_BOGEN.md 4.4)
		if lebt() and x_ladung >= X_LADUNG and bogen.x_pfeil == "" and ult_zeit <= 0.0 and not eingefroren():
			x_ladung = 0
			bogen.x_laden(String(FIGUREN[art].x))
			_ton("e_laden", -6.0, 1.5, 0.0)
			_melde("x")
		return
	if FIGUREN[art].get("x", "") == "power":
		_power_start()
		return
	if FIGUREN[art].get("x", "") != "unsichtbar":
		return
	if not lebt() or x_ladung < X_LADUNG or ult_zeit > 0.0 or unsichtbar_zeit > 0.0 or eingefroren():
		return
	unsichtbar_zeit = UNSICHTBAR_DAUER
	x_ladung = 0
	_tarn_effekt()
	_melde("x")

func _tarn_effekt() -> void:
	_ton("seele", -3.0, 0.55, 0.0)
	EFFEKTE.stoss(get_parent(), global_position + Vector3.UP * 1.0, Color(0.35, 0.12, 0.55), 44, 2.6, 0.14, false)
	EFFEKTE.stoss(get_parent(), global_position + Vector3.UP * 1.0, Color(0.70, 0.35, 1.0), 20, 4.0, 0.05)

## Ein Schwerthieb hat wirklich getroffen: laedt X auf (nicht waehrend X laeuft)
func _x_laden(schaden: int) -> void:
	if unsichtbar_zeit > 0.0 or power_zeit > 0.0 or x_ladung >= X_LADUNG or (bogen and bogen.x_pfeil != ""):
		return
	x_ladung = mini(X_LADUNG, x_ladung + schaden)
	if x_ladung >= X_LADUNG:
		_ton("q_bereit", -6.0, 1.35, 0.0)

## Ritterin: Ruestung springt ab, 6 s im Ult-Koerper, leuchtende Lichtstaebe fliegen in Blickrichtung
func _power_start() -> void:
	if not lebt() or x_ladung < X_LADUNG or ult_zeit > 0.0 or power_zeit > 0.0 or spezial_zeit > 0.0 or eingefroren():
		return
	zustand_fx.zuruecksetzen() # Power-up braucht dieselben Netze
	power_zeit = POWER_DAUER
	x_ladung = 0
	stachel_takt = 0.35
	power_effekt.an()
	wucht = maxf(wucht, 1.5)
	_ton("e_laden", -4.0, 1.3, 0.0)
	_melde("x")

func _power_ende() -> void:
	if power_zeit <= 0.0:
		return
	power_zeit = 0.0
	power_effekt.aus()
	_ton("fluegel_falten", -6.0, 1.2, 0.05)
	_melde("x_ende")

## Zielpunkt der Kamera: worauf die Bildmitte zeigt (Wand oder weit weg)
## Kamera fuer Zielen und Blick: [Ort, Richtung]. Beim Goldpfeil schwenkt die Kamera zum Aufladen zur Seite (ult_seite);
## gezielt und geschaut wird trotzdem, als stuende sie hinter ihr, sonst dreht sich die Figur mit der Kamera mit.
func kamera_strahl() -> Array:
	var kp := kamera.global_position
	var kv := -kamera.global_basis.z
	if ult_seite > 0.0:
		var w := -ULT_SCHWENK * smoothstep(0.0, 1.0, ult_seite)
		kp = arm.global_position + (kp - arm.global_position).rotated(Vector3.UP, w)
		kv = kv.rotated(Vector3.UP, w)
	return [kp, kv]

func _kamera_ziel() -> Vector3:
	var kp := kamera.global_position
	var kv := -kamera.global_basis.z
	var h := strahl(kp + kv * 0.5, kp + kv * 60.0)
	return h.position if h else kp + kv * 60.0

func _stachel_schiessen(delta: float) -> void:
	stachel_takt -= delta
	if stachel_takt > 0.0:
		return
	stachel_takt = STACHEL_TAKT
	stachel_seite = 1 - stachel_seite
	var b := skelett.find_bone("brustL" if stachel_seite == 0 else "brustR")
	if b < 0:
		return
	var pose := skelett.global_transform * skelett.get_bone_global_pose(b)
	var vor := modell.global_basis.z.normalized()
	# vor der Brust starten, damit der Stab nie durch den eigenen Koerper fliegt
	var p := pose.origin + vor * 0.16
	# Die Staebe fliegen dorthin, wohin SIE schaut (nicht die Kamera): man kann sie dabei von vorn ansehen
	var ziel := Vector3(vor.x, 0.0, vor.z).normalized()
	ziel = ziel.rotated(Vector3.UP, randf_range(-0.012, 0.012)).normalized()
	p += ziel * 0.08
	var k := _stachel_bauen()
	get_parent().add_child(k)
	k.global_transform = Transform3D(_zeigt(ziel), p)
	stacheln.append({"k": k, "v": ziel * STACHEL_TEMPO, "zeit": 0.0, "ring": k.get_node("Ring"), "schweif": k.get_node("Schweif"), "funken": k.get_node("Funken")})
	_ton("feder_wurf", -9.0, 1.45, 0.08)
	_ton("e_stoss", -20.0, 2.2, 0.1)

## Ein Lichtstab: heller abgerundeter Kern, Gluehhuelle, Schein, Schweif, Runenring, Funkenspur und kleines Licht.
## Netze und Materialien werden nur einmal gebaut und von allen Staeben geteilt.
func _stachel_bauen() -> Node3D:
	var t := _stachel_teile
	if t.is_empty():
		var kern := CapsuleMesh.new()
		kern.radius = 0.04
		kern.height = 0.42
		kern.radial_segments = 12
		kern.rings = 4
		kern.material = _stachel_mat("""render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
void fragment() {
	float m = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(vec3(1.0, 0.66, 0.22) * 3.2, vec3(1.0, 0.97, 0.90) * 6.0, pow(m, 1.2));
}""")
		t.kern = kern
		var huelle := CapsuleMesh.new()
		huelle.radius = 0.11
		huelle.height = 0.62
		huelle.radial_segments = 16
		huelle.rings = 6
		huelle.material = _stachel_mat("""render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float m = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rand = pow(1.0 - m, 4.0); // feine helle Kante (Fresnel)
	float fl = 0.85 + 0.15 * sin(TIME * 47.0 + UV.y * 30.0);
	ALBEDO = mix(vec3(1.0, 0.55, 0.12), vec3(1.0, 0.90, 0.62), m) * (pow(m, 2.0) * 1.7 + rand * 1.3) * fl;
	ALPHA = 1.0;
}""")
		t.huelle = huelle
		var schein := QuadMesh.new()
		schein.size = Vector2(1.5, 1.5)
		schein.material = _stachel_mat("""render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// in der Ferne waechst der Schein mit, damit der Stab im Bild nie zu klein wird
	VERTEX *= clamp(length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz) / 7.0, 1.0, 2.3);
}
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q);
	float strahl = exp(-abs(q.y) * 70.0) * exp(-abs(q.x) * 2.6) * 0.9 + exp(-abs(q.x) * 70.0) * exp(-abs(q.y) * 4.5) * 0.4;
	float f = exp(-r * r * 9.0) * 0.85 + exp(-r * r * 60.0) * 1.6 + strahl;
	ALBEDO = mix(vec3(1.0, 0.55, 0.14), vec3(1.0, 0.95, 0.82), clamp(f - 0.6, 0.0, 1.0)) * 1.6;
	ALPHA = clamp(f, 0.0, 1.0) * smoothstep(1.0, 0.7, r);
}""")
		t.schein = schein
		# Schweif: Band hinter dem Stab (lokal -Y), dreht sich um die Flugachse zur Kamera
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var e := [[Vector3(-0.5, 0, 0), Vector2(0, 0)], [Vector3(0.5, 0, 0), Vector2(1, 0)], [Vector3(0.5, -1, 0), Vector2(1, 1)], [Vector3(-0.5, -1, 0), Vector2(0, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(e[i][1])
			st.add_vertex(e[i][0])
		var band := st.commit()
		band.surface_set_material(0, _stachel_mat("""render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
instance uniform float lang = 0.0;
void vertex() {
	vec3 achse = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 mitte = (MODELVIEW_MATRIX * vec4(0.0, VERTEX.y * lang - 0.12, 0.0, 1.0)).xyz;
	vec3 seite = normalize(cross(achse, mitte) + vec3(0.0001, 0.0, 0.0));
	VERTEX = mitte + seite * VERTEX.x * 0.34 * (1.0 - UV.y * 0.75) * clamp(length(mitte) / 7.0, 1.0, 2.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0; float y = UV.y;
	float kern = exp(-x * x * 28.0); float schein = exp(-x * x * 4.0) * 0.55;
	float fl = 0.75 + 0.25 * sin(y * 40.0 - TIME * 60.0);
	ALBEDO = mix(vec3(1.0, 0.50, 0.10) * 1.8, vec3(1.0, 0.95, 0.80) * 3.0, kern * (1.0 - y));
	ALPHA = clamp((kern + schein * fl) * pow(1.0 - y, 1.7), 0.0, 1.0) * smoothstep(1.0, 0.8, x) * step(0.01, lang);
}"""))
		t.band = band
		var ring := QuadMesh.new()
		ring.size = Vector2(0.52, 0.52)
		ring.orientation = PlaneMesh.FACE_Y
		ring.material = _stachel_mat("""render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p); float a = atan(p.y, p.x);
	float ringe = exp(-pow((r - 0.86) * 30.0, 2.0)) * 1.3 + exp(-pow((r - 0.50) * 38.0, 2.0)) * 0.8;
	float w = (a + TIME * 7.0) / TAU * 10.0;
	float zeichen = step(0.18, fract(w)) * step(fract(w), 0.82) * step(0.5, fract(w * 2.0 + floor(w) * 0.37));
	float runen = zeichen * smoothstep(0.58, 0.62, r) * smoothstep(0.78, 0.74, r);
	float f = ringe + runen * 1.1 + exp(-r * r * 12.0) * 0.25;
	ALBEDO = mix(vec3(1.0, 0.58, 0.16), vec3(1.0, 0.95, 0.80), clamp(ringe, 0.0, 1.0)) * 2.2;
	ALPHA = clamp(f, 0.0, 1.0) * smoothstep(1.0, 0.94, r);
}""")
		t.ring = ring
		var funke := BoxMesh.new()
		funke.size = Vector3(0.014, 0.10, 0.014)
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(2.6, 1.8, 0.75)
		funke.material = fm
		t.funke = funke
		var ku := Curve.new()
		ku.add_point(Vector2(0, 1))
		ku.add_point(Vector2(1, 0))
		t.kurve = ku
	var k := Node3D.new()
	k.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n in [["Kern", t.kern], ["Huelle", t.huelle], ["Schein", t.schein], ["Schweif", t.band]]:
		var i := MeshInstance3D.new()
		i.name = n[0]
		i.mesh = n[1]
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.extra_cull_margin = 3.0
		k.add_child(i)
	var r := MeshInstance3D.new()
	r.name = "Ring"
	r.mesh = t.ring
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.position.y = 0.02
	k.add_child(r)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.42)
	l.light_energy = 2.2
	l.omni_range = 3.6
	l.light_specular = 0.6
	k.add_child(l)
	var c := CPUParticles3D.new()
	c.name = "Funken"
	c.amount = 26
	c.lifetime = 0.42
	c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	c.emission_sphere_radius = 0.05
	c.direction = Vector3.DOWN
	c.spread = 28.0
	c.initial_velocity_min = 0.8
	c.initial_velocity_max = 3.2
	c.gravity = Vector3(0, -5.0, 0)
	c.damping_min = 2.0
	c.damping_max = 5.0
	c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	c.scale_amount_curve = t.kurve
	c.scale_amount_min = 0.5
	c.mesh = t.funke
	c.position.y = -0.18
	k.add_child(c)
	return k

func _stachel_mat(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\n" + code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

func _zeigt(r: Vector3) -> Basis:
	var x := r.cross(Vector3.UP if absf(r.y) < 0.95 else Vector3.RIGHT).normalized()
	return Basis(x, r, x.cross(r))

func _stacheln_fliegen(delta: float) -> void:
	var bleibt := []
	for q in stacheln:
		var k: Node3D = q.k
		var a := k.global_position
		var b: Vector3 = a + q.v * delta
		q.zeit += delta
		var weg: bool = q.zeit > STACHEL_LEBEN
		if weg:
			_stachel_ende(q, a, -q.v.normalized(), 0)
		if not weg:
			for g in gegner_liste():
				if g == self or not g.lebt():
					continue
				var n := Geometry3D.get_closest_points_between_segments(a, b, g.global_position + Vector3.UP * 0.2, g.global_position + Vector3.UP * 1.6)
				if n[0].distance_to(n[1]) < STACHEL_RADIUS:
					schlag(g, n[0], STACHEL_SCHADEN, 0.0)
					_stachel_ende(q, n[0], -q.v.normalized(), 2)
					weg = true
					break
		if not weg:
			var h := strahl(a, b + q.v.normalized() * 0.2)
			if h:
				_stachel_ende(q, h.position, h.normal, 1)
				weg = true
		if not weg:
			k.global_position = b
			q.schweif.set_instance_shader_parameter("lang", minf(q.zeit * STACHEL_TEMPO * 0.9, 3.2))
			q.ring.rotate_object_local(Vector3.UP, delta * 9.0)
			var s := 1.0 + 0.12 * sin(q.zeit * 30.0)
			q.ring.scale = Vector3(s, 1.0, s)
			bleibt.append(q)
	stacheln = bleibt

## Stab verschwindet: art 0 = verglueht in der Luft, 1 = Wand, 2 = Gegner getroffen
func _stachel_ende(q: Dictionary, p: Vector3, n: Vector3, art_: int) -> void:
	var k: Node3D = q.k
	var c: CPUParticles3D = q.funken
	# Die Funkenspur darf noch ausklingen, alles andere ist sofort weg
	for x in k.get_children():
		if x != c:
			x.visible = false
	c.emitting = false
	get_tree().create_timer(0.5).timeout.connect(k.queue_free)
	var w := get_parent()
	var gold := Color(1.0, 0.74, 0.30)
	if art_ == 0:
		EFFEKTE.stoss(w, p, gold, 10, 1.6, 0.04)
		return
	ult_effekt._stern(p, 2.4 if art_ == 2 else 1.6, 0.22 if art_ == 2 else 0.18)
	EFFEKTE.funken(w, p, n, gold, 22 if art_ == 2 else 16, 8.0, 65.0)
	EFFEKTE.stoss(w, p, Color(1.0, 0.88, 0.6), 18, 3.6, 0.05)
	_stachel_welle(p, n, 1.4 if art_ == 2 else 1.0, art_ == 1)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.42)
	l.omni_range = 4.5
	l.light_energy = 5.0
	w.add_child(l)
	l.global_position = p + n * 0.25
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.28)
	tw.tween_callback(l.queue_free)
	if art_ == 1:
		TON.ort("q_pfeil", p, -14.0, 1.5, 0.15)

## Lichtwelle beim Aufprall, quer zur Flugrichtung; an Waenden bleibt ein gluehender Fleck kurz zurueck
func _stachel_welle(p: Vector3, n: Vector3, g: float, wand: bool) -> void:
	var m := EFFEKTE._shader("stachel_welle", """uniform float t = 0.0; uniform float fleck = 0.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float r = length(q); float R = 1.0 - pow(1.0 - min(t * 2.2, 1.0), 3.0);
	float welle = exp(-pow((r - R * 0.9) * 14.0, 2.0)) * clamp(1.0 - t * 2.0, 0.0, 1.0);
	float glut = exp(-r * r * 22.0) * fleck * pow(clamp(1.0 - t, 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(1.0, 0.55, 0.12) * 2.0, vec3(1.0, 0.94, 0.78) * 3.0, clamp(welle + glut - 0.4, 0.0, 1.0));
	ALPHA = clamp(welle + glut, 0.0, 1.0) * step(r, 1.0);
}""")
	m.set_shader_parameter("fleck", 1.0 if wand else 0.0)
	var i := EFFEKTE._platte(get_parent(), Vector2(g, g), m, false)
	var z := n.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	i.global_transform = Transform3D(Basis(x, z.cross(x), z), p + z * 0.03)
	EFFEKTE._ablauf(i, m, 1.1 if wand else 0.45)
func sichtbar() -> bool:
	return unsichtbar_zeit <= 0.0

func _tarnung_ende() -> void:
	if unsichtbar_zeit > 0.0 or tarn > 0.5:
		_tarn_ende_effekt()
		_melde("tarn_ende")
	unsichtbar_zeit = 0.0

func _tarn_ende_effekt() -> void:
	_ton("fluegel_falten", -6.0, 0.8, 0.05)
	EFFEKTE.stoss(get_parent(), global_position + Vector3.UP * 1.0, Color(0.70, 0.35, 1.0), 24, 3.0, 0.06)

## Hieb eines Gegners (gleiche Schnittstelle wie frueher bei den Zombies)
## Antwort wie treffer(): "getroffen", "geblockt" oder "nichts"
func getroffen(von: Vector3, _zug: Vector3, _punkt: Vector3, _schaden = 0, _kraft = 0.0) -> String:
	return treffer(von, HIEB_SCHADEN, 0.35, true)

## Farbe der Orbs, die sie sammeln darf (Ritterin gold, Daemonenkoenigin violett, Frostschuetzin eis, Flammenschuetzin feuer)
func orb_farbe() -> String:
	var d: Dictionary = FIGUREN[art if art != "" else figur]
	if String(d.get("ton", "")) != "":
		return String(d.ton) # Bogenschuetzinnen: "eis" bzw. "feuer"
	return "violett" if d.get("violett", false) else "gold"

## Taste Q: Ult, laedt sich durch Orbs der eigenen Farbe auf. Antwort: wurde der Orb genommen?
func orb() -> bool:
	if ult_zeit > 0.0 or ult_ladung >= ULT_ORBS:
		return false
	ult_ladung += 1
	if ult_ladung == ULT_ORBS:
		_ton("q_bereit", -5.0, 1.0, 0.0)
	return true

func ulti() -> void:
	if not lebt() or not (steuerbar or puppe) or ult_zeit > 0.0 or spezial_zeit > 0.0 or hieb_sturz > 0.0 or ult_ladung < ULT_ORBS or eingefroren():
		return
	if bogen and (dash_zeit > 0.0 or im_finisher):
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
	_tarnung_ende()
	if power_zeit > 0.0:
		power_zeit = 0.0
		power_effekt.sofort_aus()
	zustand_fx.zuruecksetzen() # die Verwandlung loescht auch Feuer (und braucht dieselben Netze)
	ult_zeit = 0.0001
	if bogen_ult:
		bogen_ult.start() # Goldpfeil (bogen_ult.gd)
		if eigene_ult_bogen:
			baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE) # schwebende Haltung
	else:
		ult_effekt.start()
		baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_melde("q")

func _ult_takt(delta: float) -> void:
	ult_zeit += delta
	var t := ult_zeit
	# Waehrend der Ult verwundbar (machen beide die Ult, treffen sich beide)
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

## Goldpfeil der Bogenschuetzinnen (bogen_ult.gd): sie schwebt am Platz und dreht sich zum Ziel (die linke Schulter
## vorn), angreifbar wie bei der Ult der Ritterin. Den Ablauf (Schuss, Ende) bestimmt bogen_ult.gd.
func _bogen_ult_takt(delta: float) -> void:
	ult_zeit += delta
	block_kraft = 0.0
	velocity = velocity.move_toward(Vector3.ZERO, 40.0 * delta)
	folge = 16.0
	var von := global_position
	laufen(delta)
	_traegheit_folgen(global_position - von, false)
	modell.position.y = bogen_ult.hub()
	modell.rotation.x = lerpf(modell.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
	if bogen.richtet():
		var b: Vector3 = bogen.blick_richtung()
		modell.rotation.y = lerp_angle(modell.rotation.y, atan2(b.x, b.z), 1.0 - exp(-18.0 * delta))
	fuesse.soll = 1.0 if boden and modell.position.y < 0.05 else 0.0
	rock_hoch = lerpf(rock_hoch, 0.0, 1.0 - exp(-20.0 * delta))
	for i in rock_ketten:
		rock_sim.set_gravity(i, 0.35)
		rock_sim.set_gravity_direction(i, Vector3.DOWN)
	bogen_ult.takt(delta)
	if bogen_ult.fertig() or not lebt():
		_ult_ende()

func _ult_ende() -> void:
	ult_zeit = 0.0
	Engine.time_scale = 1.0
	modell.position.y = 0.0
	ult_effekt.stopp()
	if bogen_ult:
		bogen_ult.stopp()
		if eigene_ult_bogen:
			baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

func angreifen() -> void:
	if bogen:
		return # Bogenschuetzinnen schiessen (bogen.gd)
	if not lebt() or spezial_zeit > 0.0 or ult_zeit > 0.0 or hieb_sturz > 0.0 or eingefroren():
		return
	if unsichtbar_zeit > 0.0:
		_tarnung_ende()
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
	_melde("hieb", [hieb_nr])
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
	_ton("schwung_schwer", -7.0, 0.95, 0.04)
	_melde("hsturz")
	return true

## Kleine Zielhilfe: ein Gegner schraeg unter ihr, hoechstens 2,6 m daneben
func _sturzhieb_ziel() -> Node3D:
	var blick := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var bester: Node3D = null
	var wert := 2.6
	for g in gegner_liste():
		var d: Vector3 = g.global_position - global_position
		var f := Vector3(d.x, 0, d.z)
		if g == self or not g.lebt() or not g.sichtbar() or d.y > 0.6 or f.length() > 2.6:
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
	# (kein Schutz mehr: wer dauernd Sprung + Hieb macht, war sonst unverwundbar)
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
	for g in gegner_liste():
		if g == self or not g.lebt() or g in getroffene:
			continue
		var u: Vector3 = g.global_position + Vector3.UP * 0.3
		var n := Geometry3D.get_closest_points_between_segments(von + Vector3.UP * 1.3, global_position - Vector3.UP * 0.1, u, u + Vector3.UP * 1.3)
		if n[0].distance_to(n[1]) < 0.85:
			getroffene.append(g)
			var r: Vector3 = g.global_position - global_position
			r.y = 0.0
			_ton("treffer_schwer", -2.0, 1.0, 0.07)
			if schlag(g, global_position, HIEB_SCHADEN, 0.35, true) == "getroffen":
				_x_laden(HIEB_SCHADEN)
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
	_ton("krach", -6.0)
	EFFEKTE.krater(get_parent(), global_position)
	_melde("hsturz_auf", [global_position])

func _sturzhieb_ende() -> void:
	hieb_sturz = 0.0
	for n in ["hsturz", "haufprall"]:
		baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
## Kurzes Einfrieren im Moment des Treffers, das macht den Schlag schwer
func halt(sekunden: float, tempo := 0.05) -> void:
	# Online haelt die Welt nicht an (sonst stockt auch die Uebertragung): nur ein kurzes, leichtes Abbremsen
	var n := get_node_or_null("/root/Netz")
	if n and n.aktiv:
		tempo = maxf(tempo, 0.45)
		sekunden *= 0.5
	Engine.time_scale = tempo
	halt_bis = Time.get_ticks_msec() + int(sekunden * 1000.0)
func _naechster_gegner() -> Node3D:
	# Hilft beim Zielen: der naechste Gegner ungefaehr in Blickrichtung
	var blick := Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	var bester: Node3D = null
	var wert := 3.4 if fliegt else 2.9
	for g in gegner_liste():
		if g == self or not g.lebt() or not g.sichtbar():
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
	for f in gegner_liste():
		if f == self or f in getroffene or not f.lebt():
			continue
		# Trefferzone folgt dem Modell (in der Ult schwebt sie 0,6 m ueber dem Boden)
		var hub: float = f.modell.position.y if is_instance_valid(f.get("modell")) else 0.0
		var u: Vector3 = f.global_position + Vector3.UP * (0.25 + hub)
		var o: Vector3 = f.global_position + Vector3.UP * (1.65 + hub)
		var n := Geometry3D.get_closest_points_between_segments(a, b, u, o)
		if n[0].distance_to(n[1]) < (0.80 if hieb_nr == 3 else 0.70):
			getroffene.append(f)
			_ton("treffer_schwer" if hieb_nr == 3 else "treffer", -2.0 if hieb_nr == 3 else -4.0, 1.0, 0.07)
			if f.getroffen(global_position, zug, n[1], hieb.schaden, hieb.kraft) == "getroffen":
				_x_laden(HIEB_SCHADEN)
			wucht = 3.0 if hieb_nr == 3 else 2.0
			if getroffene.size() == 1:
				halt(0.10 if hieb_nr == 3 else 0.06)
	# Der dritte Hieb kracht auf den Boden
	if hieb_nr == 3 and boden and not aufgeschlagen and angriff_zeit > 0.42:
		_aufschlag()

func _aufschlag() -> void:
	aufgeschlagen = true
	wucht = maxf(wucht, 2.2)
	_ton("krach", -10.0)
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
	_ton("herz", -3.0, 1.0, 0.0)
	return true

## Ein Gegner trifft. Antwort: "geblockt", "getroffen" oder "nichts".
## hieb: Schwerthieb (laedt bei "getroffen" die X-Ladung der Angreiferin)
## art: Pfeile der Bogenschuetzinnen: "pfeil" (Koerper), "kopf", "eis", "feuer" (X) und "gold" (Q, nicht blockbar).
## punkt: wo der Pfeil eingeschlagen ist (Eis und Feuer breiten sich von dort aus)
func treffer(aus: Vector3, schaden := 10, schutzzeit := 1.0, hieb := false, art_ := "", punkt := Vector3.INF) -> String:
	if im_finisher:
		return "nichts" # waehrend des Finishers trifft nichts mehr
	if netz:
		return _netz_treffer(aus, schaden, schutzzeit, hieb, art_, punkt)
	if not lebt() or schutz > 0.0:
		return "nichts"
	# Jeder Schwerthieb zaehlt (doppelt pro Schwung verhindert schon die Angreiferin mit "getroffene").
	# Faehigkeiten pruefen jeden Takt, die brauchen den kurzen Schutz nach einem Treffer.
	# Pfeile pruefen nur einmal beim Einschlag: fuer sie gilt dieser Schutz nicht.
	if not hieb and art_ == "" and treffer_schutz > 0.0:
		return "nichts"
	var zu := aus - global_position
	zu.y = 0.0
	zu = zu.normalized()
	var vor := modell.global_basis.z
	vor.y = 0.0
	if blockt and block_kraft > 0.45 and vor.normalized().dot(zu) > 0.2 and art_ != "gold":
		block_pause = BLOCK_ABKLINGZEIT
		blockt = false
		treffer_schutz = 0.35
		stoss = -zu * 2.6
		wucht = 1.3
		_block_effekt(zu)
		_melde("getroffen", ["geblockt", aus, schutzzeit, true])
		return "geblockt"
	leben = maxi(0, leben - schaden)
	# Unsichtbarkeit bleibt bei Treffern bestehen (endet nur durch eigenen Angriff oder Zeitablauf)
	if leben <= 0:
		_tarnung_ende()
	if puppe:
		puppe_rennt = 2.0
		puppe_warte = 0.0
	if not hieb:
		treffer_schutz = maxf(treffer_schutz, schutzzeit)
	# Pfeile (ohne Schutzzeit) stossen kaum zurueck
	stoss = -zu * (3.4 if schutzzeit > 0.0 else 0.8)
	wucht = 2.0
	verletzt.emit()
	_melde("getroffen", ["getroffen", aus, schutzzeit, leben > 0])
	if leben <= 0:
		_sterben(hieb) # Schwerthieb: Finisher (finisher.gd); Pfeile und Faehigkeiten: kein Finisher
	else:
		_treffer_effekt(schutzzeit)
		if (art_ == "eis" or art_ == "feuer") and zustand_fx:
			zustand_fx.treffer(art_, punkt if punkt != Vector3.INF else global_position + Vector3.UP * 1.0)
	return "getroffen"

func _block_effekt(zu: Vector3) -> void:
	_einmal("blockhit")
	_ton("block", -3.0)
	EFFEKTE.stoss(get_parent(), global_position + Vector3.UP * 1.15 + zu * 0.55, Color(1.0, 0.82, 0.4), 26, 5.0, 0.035)

func _treffer_effekt(schutzzeit: float) -> void:
	_blitzen()
	_ton("treffer", -8.0, 0.85)
	if schutzzeit > 0.0 or randf() < 0.3:
		_ton("frau_schmerz", -14.0, 1.0, 0.04)
	if angriff_zeit <= 0.0 and schutzzeit > 0.0:
		_einmal("hit")

func _sterben(finisher := false) -> void:
	# Finisher nur, wenn finisher.gd ihn starten kann (Siegerin da, Boden unter ihr)
	var f := get_parent().get_node_or_null("Finisher") if finisher else null
	finisher_tod = f != null and f.starten(self)
	_tod_effekt()
	blockt = false
	fliegt = false
	_melde("tod", [abgestuerzt, finisher_tod])
	gestorben.emit()

## Finisher (finisher.gd): laufende Bewegungen und Faehigkeiten sofort beenden, ab jetzt fuehrt die Regie
func finisher_bereit() -> void:
	im_finisher = true
	angriff_zeit = 0.0
	vorgemerkt = false
	blockt = false
	block_kraft = 0.0
	baum.set("parameters/block/blend_amount", 0.0)
	fliegt = false
	faellt = false
	stoss = Vector3.ZERO
	velocity = Vector3.ZERO
	for n in ["attack1", "attack2", "attack3", "blockhit", "hit", "spezial", "sturz", "aufprall", "ult", "hsturz", "haufprall", "ult_schuss", "dash_zurueck", "dash_links", "dash_rechts", "dash_vor", "dash_salto"]:
		baum.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if spezial_zeit > 0.0:
		_spezial_ende()
	hieb_sturz = 0.0
	if ult_zeit > 0.0 or ult_effekt.laeuft:
		_ult_ende()
	if power_zeit > 0.0 or power_effekt.zustand != "":
		power_zeit = 0.0
		power_effekt.sofort_aus()
	for q in stacheln:
		q.k.queue_free()
	stacheln.clear()
	unsichtbar_zeit = 0.0
	if dash_zeit > 0.0:
		_dash_ende()
	if bogen:
		bogen.zuruecksetzen()
	if zustand_fx:
		zustand_fx.zuruecksetzen()
	_netz_an.clear()
	Engine.time_scale = 1.0

func _tod_effekt() -> void:
	if not abgestuerzt:
		_blitzen()
	zeit_tot = 0.0
	angriff_zeit = 0.0
	if not abgestuerzt:
		_ton("treffer", -7.0, 0.85)
	_ton("frau_absturz" if abgestuerzt else ("frau_schmerz" if finisher_tod else "frau_tod"), -5.0, 1.0, 0.0)

func neu_anfangen() -> void:
	# Finisher: Szene beenden, Kleidung wieder an, liegende Stoffteile weg
	var f := get_parent().get_node_or_null("Finisher") if is_inside_tree() else null
	if f:
		f.aufraeumen(self)
	im_finisher = false
	finisher_tod = false
	wippe.zuruecksetzen()
	leben = MAX_LEBEN
	schutz = 2.0
	treffer_schutz = 0.0
	block_pause = 0.0
	puppe_block = 0.0
	puppe_folge = 0
	puppe_pause = 1.5
	puppe_seite = 0.0
	puppe_sprung = 0.0
	puppe_flug = false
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
	x_ladung = 0
	unsichtbar_zeit = 0.0
	_power_ende()
	for q in stacheln:
		q.k.queue_free()
	stacheln.clear()
	faellt = false
	dash_zeit = 0.0
	dash_nr = 0
	dash_fenster = 0.0
	if bogen:
		bogen.zuruecksetzen()
	if zustand_fx:
		zustand_fx.zuruecksetzen()
	modell.rotation = Vector3.ZERO
	modell.position = Vector3.ZERO
	start(startpunkt)
	_melde("neu", [startpunkt])

## Fluegelschlag hoeren: immer wenn die Fluegelspitze nach unten schwingt
func _fluegel_ton(delta: float) -> void:
	if fluegel_knochen < 0:
		fluegel_knochen = skelett.find_bone("wingR2")
	var y := (skelett.get_bone_global_pose(fluegel_knochen) * Vector3(0, 0.35, 0)).y if fluegel_knochen >= 0 else 0.0
	var v := (y - fluegel_y) / maxf(delta, 0.001)
	fluegel_y = y
	if v > 0.3:
		fluegel_oben = true
	elif v < -1.2 and fluegel_oben:
		fluegel_oben = false
		if fliegt or ult_zeit > 0.0:
			_ton("fluegel", -9.0 if fliegt else -12.0, 1.0, 0.08)
	if flug_ruhe > 0.0 and falt_alt <= 0.0:
		_ton("fluegel_falten", -12.0)
	elif falt_alt >= AUSKLAPPEN and flug_ruhe < AUSKLAPPEN:
		_ton("fluegel", -12.0, 0.9)
	falt_alt = flug_ruhe

func _schritt_ton(weg: float, laenge: float, db: float) -> void:
	schritt_weg += weg
	if schritt_weg >= laenge:
		schritt_weg = fmod(schritt_weg, laenge)
		_ton("schritt", db, 1.0, 0.08)
## Die Flugzeit laeuft nur in der Luft ab und fuellt sich beim Landen nicht auf.
## Ist sie leer, klappen die Fluegel ein und nach der Ruhezeit wieder aus.
func _fluegel(delta: float) -> void:
	if netz:
		pass # Zeiten kommen aus dem Netz
	elif fliegt and dash_zeit <= 0.0: # der Dash kostet keine Flugzeit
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

func _ton(n: String, db := 0.0, hoehe := 1.0, streu := 0.05, nr := 0) -> void:
	if puppe or netz:
		TON.ort(n, global_position + Vector3.UP, db, hoehe, streu, nr)
	else:
		TON.spiel(n, db, hoehe, streu, nr)

# ---------------------------------------------------------------- Uebungspuppe: laeuft in der Naehe ihres Startpunkts herum
var puppe_ziel := Vector3.ZERO
var puppe_warte := 1.5
var puppe_rennt := 0.0
func _puppe_weg(delta: float) -> Vector3:
	puppe_rennt = maxf(0.0, puppe_rennt - delta)
	if puppe_warte > 0.0:
		puppe_warte -= delta
		return Vector3.ZERO
	var d := puppe_ziel - global_position
	d.y = 0.0
	if puppe_ziel == Vector3.ZERO or d.length() < 0.6:
		for versuch in 8:
			puppe_ziel = startpunkt + Vector3(randf_range(-7.0, 7.0), 0, randf_range(-7.0, 7.0))
			if KARTEN.zum_rand(puppe_ziel) > 1.0:
				break
		puppe_warte = randf_range(0.4, 2.2)
		if randf() < 0.3:
			puppe_rennt = 2.5
		return Vector3.ZERO
	var r := d.normalized()
	var o := global_position + r * 0.9 + Vector3.UP * 0.7
	if strahl(o, o + Vector3.DOWN * 2.5).is_empty() or not strahl(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 0.9 + r * 0.8).is_empty():
		puppe_ziel = Vector3.ZERO
		return Vector3.ZERO
	return r

# ---------------------------------------------------------------- Uebungsgegner im Kampf: verfolgt die Spielerin,
# schlaegt Hiebfolgen, setzt die E-Attacke ein und blockt manche Hiebe. Sieht sie niemanden, laeuft sie herum.
const PUPPE_SICHT := 30.0 # so weit sieht sie die Spielerin
const PUPPE_BLOCKEN := 0.6 # Anteil der Hiebe, die sie mit dem Schild abfaengt
var puppe_block := 0.0 # so lange haelt sie den Schild noch oben
var puppe_reaktion := -1.0 # Zeit bis zur Antwort auf einen Hieb der Spielerin
var puppe_hieb_alt := 0.0
var puppe_e_alt := 0.0
var puppe_pause := 1.0 # Atempause zwischen ihren Hiebfolgen
var puppe_folge := 0 # so viele Hiebe dieser Folge kommen noch
var puppe_hoch := false # haelt "Leertaste": springen und fliegen
var puppe_sprung := 0.0 # so lange haelt sie die Leertaste noch (Graben, Mauer, Stufe)
var puppe_takt := 1.0 # Pruefzeitraum: kommt sie beim Verfolgen naeher?
var puppe_abstand_alt := 0.0 # Abstand zu Beginn des Zeitraums
var puppe_ziel_alt := Vector3.ZERO # wo die Spielerin zu Beginn stand
var puppe_seite := 0.0 # so lange weicht sie noch seitlich aus
var puppe_seite_r := 1.0
var puppe_flug := false # sie fliegt gerade gezielt (hoch zur Spielerin oder ueber einen Graben)

func _puppe_gegnerin():
	var s = get_parent().get_node_or_null("Spielerin")
	if s == null or s == self or not s.steuerbar or not s.lebt() or not s.sichtbar() or s.im_finisher:
		return null
	if s.global_position.distance_to(global_position) > PUPPE_SICHT:
		return null
	return s

func _puppe_kampf(delta: float) -> Vector3:
	puppe_block = maxf(0.0, puppe_block - delta)
	puppe_pause = maxf(0.0, puppe_pause - delta)
	puppe_sprung = maxf(0.0, puppe_sprung - delta)
	puppe_hoch = puppe_sprung > 0.0
	var s = _puppe_gegnerin()
	if s == null:
		puppe_folge = 0
		if bogen:
			bogen.abbrechen()
		return _puppe_weg(delta)
	puppe_rennt = maxf(0.0, puppe_rennt - delta)
	var d: Vector3 = s.global_position - global_position
	var flach := Vector3(d.x, 0, d.z)
	var weit := flach.length()
	if weit > 0.05:
		kamera_yaw = atan2(-d.x, -d.z) # sie schaut zur Spielerin (Hiebe, E und Schild zielen dorthin)
	if bogen:
		puppe_block = 0.0 # kein Schild
		puppe_reaktion = -1.0
		var w = _puppe_bogen(delta, s, d, flach, weit)
		if w != null:
			return w
		# sonst (zu weit weg oder eine Mauer dazwischen): verfolgen wie die anderen
	# Schild: auf jeden neuen Hieb oder eine E-Attacke in der Naehe antwortet sie nach kurzer Zeit, oft mit Block
	var sa: float = s.angriff_zeit
	var se: float = s.spezial_zeit
	if (sa > 0.0 and (puppe_hieb_alt <= 0.0 or sa < puppe_hieb_alt) and weit < 4.0) or (se > 0.0 and puppe_e_alt <= 0.0 and weit < 9.0):
		puppe_reaktion = randf_range(0.06, 0.14)
	puppe_hieb_alt = sa
	puppe_e_alt = se
	if puppe_reaktion >= 0.0:
		puppe_reaktion -= delta
		# Blocken geht auch, solange ihr eigener Hieb noch ausholt (dann bricht sie ihn ab)
		if puppe_reaktion < 0.0 and (angriff_zeit <= 0.0 or angriff_zeit < float(hieb.von) - 0.06) and block_pause <= 0.0 \
				and randf() < (0.6 if se > 0.0 else PUPPE_BLOCKEN):
			if angriff_zeit > 0.0:
				for k in [1, 2, 3]:
					baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
				angriff_zeit = 0.0
				vorgemerkt = false
				puppe_folge = 0
			puppe_block = randf_range(0.45, 0.85)
	if puppe_block > 0.0:
		return Vector3.ZERO
	# Fliegen: hoch zur Spielerin (Dach, Mauer), nur wenn sie dort steht, nicht einer Fliegenden hinterher.
	# In der Luft haelt sie die Fluegel offen, bis sie hoch genug ueber festem Boden ist; faellt sie in einen Graben,
	# fliegt sie wieder heraus.
	if boden and puppe_sprung <= 0.0:
		puppe_flug = false
	if flug_ruhe <= 0.0:
		if (boden and s.boden and d.y > 1.4 and weit < 14.0) or puppe_sprung > 0.0:
			puppe_flug = true
			puppe_hoch = true
		elif not boden and (puppe_flug or velocity.y < -1.0):
			var unten := strahl(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 3.0)
			if d.y > 0.3 or unten.is_empty(): # hoeher hinauf, oder unter ihr ist kein Boden
				puppe_flug = true
				puppe_hoch = true
	# (in der Luft unter ihr: weiter hinauf statt eines Sturzhiebs ins Leere)
	if weit > 1.7 or absf(d.y) > 1.6 or (not boden and d.y > 0.4):
		puppe_rennt = 0.3 if weit > 3.5 else 0.0
		# E-Attacke aus mittlerer Entfernung (die Abklingzeit bremst sie wie die Spielerin)
		if bogen == null and spezial_pause <= 0.0 and boden and weit > 3.0 and weit < 9.0 and absf(d.y) < 1.2 and randf() < delta * 0.7:
			besondere_attacke()
			return Vector3.ZERO
		var richtung := flach / maxf(weit, 0.001)
		# Unter einem Dachvorsprung: erst ein Stueck zurueck, dann weiter hinauf
		if not boden and puppe_hoch and d.y > 1.0 and not strahl(global_position + Vector3.UP * 1.6, global_position + Vector3.UP * 2.6).is_empty():
			return -richtung
		# Kommt sie eine Sekunde lang nicht naeher, obwohl die Spielerin stillsteht (Saeule, Mauer, Graben),
		# geht sie seitlich um das Hindernis herum oder springt
		puppe_takt -= delta
		if puppe_takt <= 0.0:
			if boden and puppe_abstand_alt - weit < 0.5 and s.global_position.distance_to(puppe_ziel_alt) < 1.0:
				if flug_ruhe <= 0.0 and randf() < 0.4 and _puppe_landeplatz(richtung):
					puppe_sprung = 0.35
					puppe_hoch = true
				else:
					puppe_seite = 1.0
					var links := _puppe_schritt(richtung.rotated(Vector3.UP, 1.2), 0.0) != Vector3.ZERO
					var rechts := _puppe_schritt(richtung.rotated(Vector3.UP, -1.2), 0.0) != Vector3.ZERO
					puppe_seite_r = (1.0 if links else -1.0) if links != rechts else -puppe_seite_r
			puppe_takt = 1.0
			puppe_abstand_alt = weit
			puppe_ziel_alt = s.global_position
		if puppe_sprung > 0.0:
			return richtung
		if puppe_seite > 0.0:
			puppe_seite -= delta
			var seite := _puppe_schritt(richtung.rotated(Vector3.UP, 1.2 * puppe_seite_r), 0.0)
			if seite != Vector3.ZERO:
				return seite
		return _puppe_schritt(richtung, d.y)
	# Nah dran: Hiebfolgen von 1 bis 3 Hieben, dazwischen kurz Luft holen
	if puppe_pause <= 0.0:
		if angriff_zeit <= 0.0:
			if puppe_folge <= 0:
				puppe_folge = randi_range(1, 3)
			angreifen()
			puppe_folge -= 1
		elif angriff_zeit > 0.15 and puppe_folge > 0 and not vorgemerkt:
			angreifen() # naechster Hieb der Folge (vorgemerkt)
			puppe_folge -= 1
		if puppe_folge <= 0 and angriff_zeit > 0.0:
			puppe_pause = randf_range(0.8, 1.7)
	return Vector3.ZERO

## Uebungsgegner als Bogenschuetzin (PLAN_BOGEN.md 7): haelt 10 bis 20 m Abstand, spannt und schiesst mit etwas
## Streuung (selten auf den Kopf), dasht weg, wenn man naeher als 4 m kommt, und nutzt X.
## Antwort null: verfolgen wie die anderen (zu weit weg oder keine freie Sicht).
var puppe_spannt := 0.0 # so lange spannt sie noch
var puppe_kopf := false # zielt diesmal auf den Kopf
var puppe_streu := Vector3.ZERO
var puppe_adler := 0 # Adler greift sie an: 0 noch offen, 1 sie schiesst ihn ab, 2 sie bemerkt ihn nicht
var puppe_orb := Vector3.INF # zielt gerade auf diesen Orb ihrer Farbe (Q aufladen)
var puppe_orb_warte := 2.0 # bis sie wieder nach einem Orb schaut
func _puppe_bogen(delta: float, s: Node3D, _d: Vector3, flach: Vector3, weit: float):
	bogen.ziel_von_aussen = true
	var auge := global_position + Vector3.UP * 1.45
	# Greift sie ein Adler an, schiesst sie ihn meistens ab (kurz gespannt, mit Vorhalt), sobald sie ihn sieht
	var ad: Node = get_parent().get_node_or_null("Adler")
	var adler_kommt: bool = ad != null and ad.greift_an(self)
	if not adler_kommt:
		puppe_adler = 0
	elif puppe_adler == 0:
		puppe_adler = 1 if randf() < 0.5 else 2
		puppe_streu = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.6 # trifft nicht immer
	if adler_kommt and puppe_adler == 1 and ult_zeit <= 0.0 and float(ad.flug_zeit) > 0.5:
		var ap: Vector3 = ad.pos
		var zp: Vector3 = ap + ad.geschw * (auge.distance_to(ap) / 38.0) + puppe_streu
		if strahl(auge, zp).is_empty():
			var dz := zp - global_position
			kamera_yaw = atan2(-dz.x, -dz.z)
			bogen.ziel = zp
			if bogen.haelt:
				puppe_spannt -= delta
				if puppe_spannt <= 0.0:
					bogen.spannen(false)
					puppe_pause = 0.3
			elif bogen.nachlegen <= 0.0 and dash_zeit <= 0.0:
				bogen.spannen(true)
				puppe_spannt = randf_range(0.25, 0.4)
			return Vector3.ZERO
	var ziel_p: Vector3 = s.kopf_mitte() if puppe_kopf else s.global_position + Vector3.UP * 1.15
	var flug := auge.distance_to(ziel_p) / 45.0
	ziel_p += s.velocity * flug * 0.7 + Vector3.UP * (0.5 * BOGEN.PFEIL.SCHWERE * flug * flug) + puppe_streu
	bogen.ziel = ziel_p
	var frei := strahl(auge, ziel_p).is_empty()
	# Goldpfeil (Q): bei freier Sicht aus mittlerer Entfernung; waehrend der Ult zielt sie nur (bogen_ult.gd schiesst)
	if ult_zeit > 0.0:
		puppe_orb = Vector3.INF
		return Vector3.ZERO
	# Q aufladen: ab und zu einen Orb ihrer Farbe abschiessen (frei zu sehen, bis 30 m), meist wenn die Spielerin weiter weg ist
	puppe_orb_warte -= delta
	if puppe_orb == Vector3.INF and not bogen.haelt and ult_ladung < ULT_ORBS and puppe_orb_warte <= 0.0:
		puppe_orb_warte = randf_range(1.2, 2.5)
		var ob: Node = get_parent().get_node_or_null("Orbs")
		if ob and ob.has_method("naechster") and (weit > 12.0 or randf() < 0.35):
			var op: Vector3 = ob.naechster(orb_farbe(), auge, 30.0)
			if op != Vector3.INF and strahl(auge, op).is_empty():
				puppe_orb = op
	if puppe_orb != Vector3.INF:
		var fo := auge.distance_to(puppe_orb) / 45.0
		var zo: Vector3 = puppe_orb + Vector3.UP * (0.5 * BOGEN.PFEIL.SCHWERE * fo * fo)
		var dz := zo - global_position
		kamera_yaw = atan2(-dz.x, -dz.z)
		bogen.ziel = zo
		if bogen.haelt:
			puppe_spannt -= delta
			if puppe_spannt <= 0.0:
				bogen.spannen(false)
				puppe_pause = randf_range(0.2, 0.5)
				puppe_orb = Vector3.INF
		elif bogen.nachlegen <= 0.0 and dash_zeit <= 0.0 and puppe_pause <= 0.0:
			bogen.spannen(true)
			puppe_spannt = 0.65 # voll gespannt: flacher, gerader Flug
		return Vector3.ZERO
	if ult_ladung >= ULT_ORBS and frei and weit > 6.0 and weit < 45.0 and dash_zeit <= 0.0:
		bogen.abbrechen()
		ulti()
		return Vector3.ZERO
	if x_ladung >= X_LADUNG and bogen.x_pfeil == "":
		x_faehigkeit()
	if bogen.haelt:
		puppe_spannt -= delta
		if puppe_spannt <= 0.0:
			if frei:
				bogen.spannen(false)
				puppe_pause = randf_range(0.25, 0.8)
			elif puppe_spannt < -1.5:
				bogen.abbrechen()
	elif frei and weit < 40.0 and puppe_pause <= 0.0 and bogen.nachlegen <= 0.0 and dash_zeit <= 0.0:
		bogen.spannen(true)
		puppe_spannt = randf_range(0.35, 0.7)
		puppe_kopf = randf() < 0.15
		puppe_streu = Vector3(randf_range(-1.0, 1.0), randf_range(-0.8, 0.6), randf_range(-1.0, 1.0)) * 0.35 * clampf(weit / 15.0, 0.5, 1.6)
	# Zu nah: wegdashen
	if weit < 4.0 and boden and dash_rest() > 0 and randf() < delta * 5.0:
		_dash_start(-flach.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)))
		return Vector3.ZERO
	if not frei and not bogen.haelt:
		return null
	if weit > 20.0:
		return null
	if weit < 10.0:
		puppe_rennt = 0.4 if weit < 6.0 else 0.0
		return _puppe_schritt(-flach / maxf(weit, 0.001), 0.0)
	return Vector3.ZERO

## Liegt in Richtung r in 1,5 bis 4 m fester Boden (kein Abgrund, nicht viel tiefer)? Dann lohnt ein Sprung.
func _puppe_landeplatz(r: Vector3) -> bool:
	for weit: float in [1.5, 2.5, 3.5, 4.0]:
		var o := global_position + r * weit + Vector3.UP * 3.0
		var h := strahl(o, o + Vector3.DOWN * 6.0)
		if not h.is_empty() and h.position.y > -6.0 and h.position.y > global_position.y - 2.5:
			return true
	return false

## Ein Schritt Richtung r: an Waenden seitlich vorbei, an Kanten nur hinunter, wenn unten Boden ist und die Spielerin
## tiefer steht. In der Luft ohne Pruefung.
func _puppe_schritt(r: Vector3, hoehe: float) -> Vector3:
	for winkel: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var w := r.rotated(Vector3.UP, winkel)
		var quer := Vector3(-w.z, 0, w.x) * 0.24
		var frei := true
		for o: Vector3 in [Vector3.ZERO, quer, -quer]:
			var a := global_position + Vector3.UP * 0.9 + o
			if not strahl(a, a + w * 0.8).is_empty():
				frei = false
				break
		if not frei:
			continue
		if not boden:
			return w # in der Luft nur um Hindernisse herum
		var o := global_position + w * 0.9 + Vector3.UP * 0.7
		if strahl(o, o + Vector3.DOWN * 2.5).is_empty():
			var tief := strahl(o, o + Vector3.DOWN * 20.0)
			if hoehe > -1.5 or tief.is_empty() or tief.position.y < -6.0:
				continue
		return w
	return r if not boden else Vector3.ZERO
func _taste(k: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(k) else 0.0

# ---------------------------------------------------------------- Bewegung
func _physics_process(delta: float) -> void:
	FARBE.fuer(self)
	if im_finisher:
		_blitz_takt(delta) # Bewegung und Animation macht finisher.gd
		return
	if netz:
		_netz_takt(delta)
		return
	_wand_abstand(delta)
	schutz = maxf(0.0, schutz - delta)
	treffer_schutz = maxf(0.0, treffer_schutz - delta)
	_blitz_takt(delta)
	block_pause = maxf(0.0, block_pause - delta)
	if angriff_zeit > 0.0:
		angriff_zeit += delta
		if not hieb_ton and angriff_zeit > hieb.von - 0.08:
			hieb_ton = true
			_ton("schwung_schwer" if hieb_nr == 3 else "schwung", -8.0, 1.0, 0.04)
			# Sie ruft nur ab und zu, nie zweimal direkt hintereinander: sonst wird es eintoenig
			if not gerufen and randf() < (0.75 if hieb_nr == 3 else 0.35):
				gerufen = true
				_ton("frau_schwer" if hieb_nr == 3 else "frau_hieb", -9.0, 1.0, 0.03)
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
	if puppe and lebt() and not eingefroren():
		ein = _puppe_kampf(delta)
	if power_zeit > 0.0:
		power_zeit -= delta
		if power_zeit <= 0.0:
			power_zeit = 0.0001
			_power_ende()
		elif lebt() and not eingefroren():
			_stachel_schiessen(delta)
	if not stacheln.is_empty():
		_stacheln_fliegen(delta)
	if unsichtbar_zeit > 0.0:
		unsichtbar_zeit -= delta
		if unsichtbar_zeit <= 0.0:
			_tarnung_ende()
	if not lebt():
		zeit_tot += delta
	_fluegel(delta)
	_fluegel_ton(delta)
	spezial_pause = maxf(0.0, spezial_pause - delta)
	if bogen:
		_dash_folge(delta)
		bogen.takt(delta)
	if zustand_fx and zustand_fx.eingefroren():
		# Eispfeil: Bewegung und Animation stehen still, in der Luft haengt sie fest (zustand.gd)
		velocity = Vector3.ZERO
		blockt = false
		block_kraft = 0.0
		fliegt = false
		_grenzen()
		return
	if ult_zeit > 0.0:
		if bogen_ult:
			_bogen_ult_takt(delta)
		else:
			_ult_takt(delta)
		_grenzen()
		return
	if dash_zeit > 0.0:
		_dash_takt(delta)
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
	var richtung := ein if puppe else ein.rotated(Vector3.UP, kamera_yaw)
	var hoch := lebt() and ((steuerbar and Input.is_physical_key_pressed(KEY_SPACE)) or (puppe and puppe_hoch))
	var will_blocken := puppe_block > 0.0 if puppe else (steuerbar and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	blockt = lebt() and will_blocken and power_zeit <= 0.0 and block_pause <= 0.0 and angriff_zeit <= 0.0 and bogen == null
	block_kraft = move_toward(block_kraft, 1.0 if blockt else 0.0, delta * (9.0 if blockt else 6.0))
	baum.set("parameters/block/blend_amount", smoothstep(0.0, 1.0, block_kraft))

	# --- Tempo
	var rennt := puppe_rennt > 0.0 if puppe else Input.is_physical_key_pressed(KEY_SHIFT)
	var tempo := RENNEN if rennt else GEHEN
	if fliegt:
		tempo = FLUG_SCHNELL if rennt else FLUG
	if blockt:
		tempo = minf(tempo, 2.6 if fliegt else GEHEN)
	if bogen and bogen.bremst():
		tempo = minf(tempo, 2.6 if fliegt else BOGEN_GEHEN) # spannen oder zielen: langsam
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
		var spannt: bool = bogen != null and bogen.spannt()
		if spannt:
			steig = -SCHWEBEN # Bogen im Flug: sie schwebt und sinkt langsam
		velocity.y = move_toward(velocity.y, steig, (13.0 if velocity.y > 0.0 else 32.0) * delta)
		velocity.y = minf(velocity.y, (float(KARTEN.k().decke) - global_position.y) * 3.0)
		if not hoch and not spannt:
			# Losgelassen: sofort fallen
			fliegt = false
			faellt = true
			velocity.y = minf(velocity.y, -1.5)
	else:
		velocity.y -= schwerkraft * (1.9 if faellt else 1.0) * delta
		if hoch and velocity.y < 2.6 and flug_ruhe <= 0.0 and not flug_gesperrt():
			fliegt = true
	hoch_vorher = hoch
	# Unsichtbare Grenze rund um die Karte (Rechteck oder Strassenrand, karten.gd)
	KARTEN.grenze(self)

	# --- Blickrichtung (das Modell schaut nach +Z)
	var blick := richtung
	var dreh_tempo := 16.0 if zum_gegner != Vector3.ZERO else 12.0
	if zum_gegner != Vector3.ZERO:
		blick = zum_gegner
	elif bogen and bogen.richtet():
		blick = bogen.blick_richtung() # seitlich zum Ziel, die linke Schulter vorn
		dreh_tempo = 18.0
	elif blockt:
		blick = Vector3(-sin(kamera_yaw), 0, -cos(kamera_yaw))
	if Vector2(blick.x, blick.z).length() > 0.1 and lebt():
		modell.rotation.y = lerp_angle(modell.rotation.y, atan2(blick.x, blick.z), 1.0 - exp(-dreh_tempo * delta))
	var neig := clampf(flach.length() / FLUG_SCHNELL, 0.0, 1.0) * 0.38 if fliegt and not (bogen and bogen.richtet()) else 0.0
	modell.rotation.x = lerpf(modell.rotation.x, neig, 1.0 - exp(-6.0 * delta))

	var vorher := global_position
	var in_luft := not boden
	var fall := velocity.y
	laufen(delta)
	if in_luft and boden and fall < -2.5 and lebt():
		_ton("landung", clampf(-22.0 - fall, -17.0, -7.0))
	_traegheit_folgen(global_position - vorher, false)
	if angriff_zeit > hieb.von and angriff_zeit < hieb.bis:
		_hieb_pruefen()
	_grenzen()

	# --- Passende Bewegung waehlen
	var v := Vector2(velocity.x, velocity.z).length()
	fuesse.soll = 1.0 if boden and (lebt() or finisher_tod) else 0.0
	if not lebt():
		_setze("idle" if finisher_tod else ("death" if boden else "air")) # nach dem Finisher bleibt sie stehen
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
	_rock(delta)

## Rock: fliegt bei Hieben und im Fall etwas hoch
func _rock(delta: float) -> void:
	var hoch_ziel := 0.0
	var fart := Vector2(velocity.x, velocity.z).length()
	if angriff_zeit > 0.0:
		hoch_ziel = 1.0
	elif not boden and not fliegt and velocity.y < -1.0 and lebt():
		hoch_ziel = 1.0
	elif netz:
		# Netz-Gegnerin: laeuft schnell (Sprint) oder faellt
		if (boden and fart > 3.0) or (not boden and velocity.y < -1.0):
			hoch_ziel = 1.0
	elif boden and lebt():
		# Sprinten (Shift bzw. bei der Puppe ihr Rennen): der Rock weht nach hinten hoch
		if (puppe_rennt > 0.0 if puppe else Input.is_physical_key_pressed(KEY_SHIFT)) and fart > 2.4:
			hoch_ziel = 1.0
	rock_hoch = lerpf(rock_hoch, hoch_ziel, 1.0 - exp(-(12.0 if hoch_ziel > rock_hoch else 26.0) * delta))
	if rock_sim:
		var wind: bool = FIGUREN[art].get("rock_wind", false)
		var vl := velocity.length()
		# Anteil der Bewegung, der waagerecht ist (Sprint: 1, freier Fall oder Hieb im Stand: 0)
		var waag := Vector2(velocity.x, velocity.z).length() / maxf(vl, 0.001) if vl > 1.0 else 0.0
		var gegen := (Vector3(-velocity.x, 0.0, -velocity.z).normalized() + Vector3.UP * ROCK_AUFTRIEB).normalized() if waag > 0.0 else Vector3.UP
		var gegen_flach := Vector3(gegen.x, 0.0, gegen.z).normalized() if waag > 0.0 else Vector3.ZERO
		for j in rock_ketten.size():
			var h := rock_hoch * rock_faktor[j]
			if wind:
				# Fahrtwind: beim Sprinten weht der Rock hinten und an den Seiten nach hinten hoch, vorn liegt er an den Beinen.
				# Im freien Fall und bei Hieben im Stand bauscht er sich rundum etwas auf. Dazu die Schwerkraft, solange kein Wind weht.
				var o := skelett.global_basis * rock_aussen[j]
				o.y = 0.0
				o = o.normalized()
				var seite := smoothstep(-0.35, 0.5, o.dot(gegen_flach))
				var kraft := gegen * ROCK_WIND * seite * waag + (o + Vector3.UP * 0.5).normalized() * ROCK_BAUSCH * (1.0 - waag)
				kraft = Vector3.DOWN * 0.35 * (1.0 - h * (seite * waag + 1.0 - waag)) + kraft * h
				rock_sim.set_gravity(rock_ketten[j], maxf(kraft.length(), 0.01))
				rock_sim.set_gravity_direction(rock_ketten[j], kraft.normalized() if kraft.length() > 0.01 else Vector3.DOWN)
			else:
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
		traegheit.global_position += weg if ganz else weg * (Vector3(0.88, 0.95, 0.88) if spezial_zeit > 0.0 or dash_zeit > 0.0 else Vector3(0.55, 0.86, 0.55))
	if traegheit_rock:
		traegheit_rock.global_position += weg if ganz else weg * ROCK_FOLGEN

func _tarnung_zeichnen(delta: float) -> void:
	var soll := 1.0 if unsichtbar_zeit > 0.0 else 0.0
	if tarn == soll:
		return
	tarn = move_toward(tarn, soll, delta * (6.0 if soll > 0.0 else 4.0))
	if _tarn_netze.is_empty():
		for g in modell.find_children("*", "GeometryInstance3D", true, false):
			_tarn_netze.append([g, g.cast_shadow])
	# Fuer den Gegner ganz weg, die Spielerin sieht sich selbst noch schwach
	var w := tarn * (1.0 if puppe or netz else 0.85)
	for e in _tarn_netze:
		var g: GeometryInstance3D = e[0]
		g.transparency = w
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tarn > 0.4 else e[1]
	if spur:
		spur.visible = tarn < 0.5

func _process(delta: float) -> void:
	FARBE.fuer(self)
	_tarnung_zeichnen(delta)
	if halt_bis > 0 and Time.get_ticks_msec() >= halt_bis:
		halt_bis = 0
		Engine.time_scale = 1.0
	if netz:
		# Keine Kamera: die Figur ist immer zu sehen, ausser wenn sie unsichtbar ist (Taste X der Daemonin)
		modell.visible = tarn < 0.99
		_spur_zeichnen(delta)
		return
	var p := get_global_transform_interpolated().origin
	kamera_y = lerpf(kamera_y, p.y, 1.0 - exp(-(16.0 if fliegt else 11.0) * delta))
	# Beim Sturz in den Abgrund bleibt die Kamera oben und schaut hinterher
	# Bogen: Rechtsklick = zielen, Kamera rueckt ueber die rechte Schulter und naeher heran
	# Goldpfeil (Q der Bogenschuetzinnen): beim Verwandeln etwas naeher, beim Zielen ueber die Schulter wie mit Rechtsklick
	var bu: bool = bogen_ult != null and bogen_ult.laeuft
	var bu_zielt: bool = bu and bogen_ult.zielt_jetzt()
	var zielt: bool = bogen != null and lebt() and ((bogen.zielt and ult_zeit <= 0.0) or bu_zielt)
	schulter = lerpf(schulter, 0.55 if zielt else 0.0, 1.0 - exp(-(10.0 if zielt else 4.0) * delta))
	var weit_weg: bool = not bu and ult_zeit > 0.25 and ult_zeit < 5.0 and ult_effekt.mitte.distance_to(ult_effekt.sie) > 3.0
	ult_hub = lerpf(ult_hub, 1.3 if weit_weg else 0.0, 1.0 - exp(-2.5 * delta))
	if not abgestuerzt:
		arm.global_position = Vector3(p.x, kamera_y + 1.45 + modell.position.y * 0.7 + ult_hub, p.z)
		if schulter > 0.01:
			# nie in eine Wand hinein verschieben
			var rechts := Vector3(cos(kamera_yaw), 0.0, -sin(kamera_yaw)) * schulter + Vector3.UP * schulter * 0.2
			var h := strahl(arm.global_position, arm.global_position + rechts * 1.4)
			arm.global_position += rechts * (minf(1.0, (h.position.distance_to(arm.global_position) / (rechts.length() * 1.4))) if h else 1.0)
	else:
		kamera_pitch = lerpf(kamera_pitch, -1.1, 1.0 - exp(-2.5 * delta))
	# Kurzer Kamerastoss im Moment des Treffers
	wucht = maxf(0.0, wucht - delta * 6.0)
	# Goldpfeil: waehrend der Staub in den Pfeil stroemt, schwenkt die Kamera zur Seite (man sieht das Aufladen),
	# zum Zielen (zielt_jetzt, 0,3 s vor ZIELEN) wieder hinter sie ueber die Schulter
	var seite_soll := 1.0 if bu and not bu_zielt and bogen_ult.schuss_zeit < 0.0 and ult_zeit > BOGEN_ULT.STAUB - 0.1 else 0.0
	ult_seite = move_toward(ult_seite, seite_soll, delta / (0.6 if seite_soll > ult_seite else 0.4))
	var sw := smoothstep(0.0, 1.0, ult_seite)
	arm.rotation = Vector3(lerpf(kamera_pitch, -0.10, sw) - 0.012 * wucht * wucht, kamera_yaw + ULT_SCHWENK * sw, 0.008 * wucht * wucht)
	if not abgestuerzt:
		arm.global_position.y -= 0.28 * sw # seitlich auf Hoehe von Brust und Pfeil
	# Bei der Ult geht die Kamera zurueck, damit man den ganzen Kreis sieht
	var in_ult := ult_zeit > 0.25 and ult_zeit < 5.4 and not bu
	# Bei der Verwandlung und beim Anlegen der Ruestung geht sie nah heran
	var nah := ((ult_zeit > 0.7 and ult_zeit < 1.9) or ult_zeit > 4.55) and not bu
	var laenge := zoom + ((-0.5 if nah else 2.8) if in_ult else (0.9 if fliegt else 0.0))
	var bu_nah: bool = bu and not bu_zielt and bogen_ult.schuss_zeit < 0.0 and ult_zeit > 0.3
	if bu_nah:
		laenge = zoom - 0.6
	if zielt:
		laenge = maxf(1.5, laenge - 1.4)
	laenge = lerpf(laenge, 2.4, sw) # seitlich nah heran
	arm.spring_length = lerpf(arm.spring_length, laenge, 1.0 - exp(-(3.0 if ult_zeit > 0.0 and not bu_zielt else (9.0 if zielt else 5.0)) * delta))
	var im_stoss := spezial_zeit > SPEZIAL.STOSS and spezial_zeit < SPEZIAL.STOSS_ENDE
	var fov_soll: float = 84.0 if im_stoss else (56.0 if nah else 76.0) if in_ult else (58.0 if spezial_zeit > 0.25 and spezial_zeit < SPEZIAL.STOSS else 65.0)
	if bu_nah:
		fov_soll = 58.0
	if zielt:
		fov_soll = 48.0 # engerer Blick
	fov_soll = lerpf(fov_soll, 50.0, sw)
	kamera.fov = lerpf(kamera.fov, fov_soll, 1.0 - exp(-(16.0 if im_stoss else (10.0 if zielt else 7.0)) * delta))
	# Steht die Kamera wegen einer Wand zu nah, wird die Figur kurz ausgeblendet
	modell.visible = arm.get_hit_length() > 0.75 or im_finisher
	_spur_zeichnen(delta)

# ---------------------------------------------------------------- Online-Duell
## Wen diese Figur angreifen kann. Die Netz-Gegnerin zielt nur zum Ansehen auf die eigene Spielerin
## (Pfeile der Ult, Lichtstaebe): Schaden teilt ihre echte Figur auf der anderen Seite aus.
func gegner_liste() -> Array:
	if netz or puppe: # Netz-Gegnerin und Uebungsgegner kaempfen gegen die Spielerin
		var s := get_parent().get_node_or_null("Spielerin")
		return [s] if s else []
	return get_tree().get_nodes_in_group("gegner")

## Schaden austeilen (alle Angriffe laufen hier durch). Die Netz-Gegnerin teilt nie selbst aus.
func schlag(g: Node, aus: Vector3, schaden: int, schutzzeit: float, hieb := false, art_ := "", punkt := Vector3.INF) -> String:
	if netz:
		return "nichts"
	return g.treffer(aus, schaden, schutzzeit, hieb, art_, punkt)

## Aktion der eigenen Figur an die andere Seite melden (nur im Online-Duell)
func _melde(n: String, werte := []) -> void:
	if sync and not netz:
		sync.melden(n, werte)

## Die Netz-Gegnerin wird getroffen: Treffer an die andere Seite schicken, dort entscheidet ihre echte Figur
## (Block, Schutz) und zieht die Leben ab. Die Antwort hier ist nur geschaetzt; bei Schwerthieben kommt die
## X-Ladung erst mit der echten Antwort (sync.gd), darum dort "gesendet".
func _netz_treffer(aus: Vector3, schaden: int, schutzzeit: float, hieb: bool, art_ := "", punkt := Vector3.INF) -> String:
	if not lebt() or sync == null:
		return "nichts"
	sync.treffer_senden(aus, schaden, schutzzeit, hieb, art_, punkt, self)
	if hieb:
		return "gesendet"
	if art_ == "gold":
		return "getroffen"
	var zu := aus - global_position
	zu.y = 0.0
	var vor := modell.global_basis.z
	vor.y = 0.0
	if blockt and block_kraft > 0.45 and vor.normalized().dot(zu.normalized()) > 0.2:
		return "geblockt"
	return "getroffen"

## Netz-Gegnerin: Zustand weich aus sync.gd uebernehmen, Bewegungsart und Effekte daraus ableiten.
## E, Q und X enden erst, wenn der Zustand sie schon laufen sah (das Start-Ereignis kann vor dem Zustand kommen).
var _netz_fall := 0.0
var _netz_an := {}
func _netz_takt(delta: float) -> void:
	schutz = maxf(0.0, schutz - delta)
	_blitz_takt(delta)
	var s: Dictionary = sync.abtasten(self) if sync else {}
	if s.is_empty():
		return
	var von := global_position
	var ziel: Vector3 = s.pos
	global_position = ziel
	if von.distance_to(ziel) > 2.5:
		# Startpunkt der neuen Runde: springen statt gleiten
		reset_physics_interpolation()
		_traegheit_folgen(ziel - von, true)
	else:
		_traegheit_folgen(ziel - von, false)
	velocity = s.v
	modell.rotation.y = s.dreh
	modell.rotation.x = s.neig
	modell.position.y = s.hub
	var war_boden := boden
	boden = s.boden
	fliegt = s.fliegt
	blockt = s.blockt
	sturz = s.sturz
	abgestuerzt = s.ab
	leben = s.leben
	flug_ruhe = s.flug_ruhe
	flug_rest = s.flug_rest
	ult_ladung = s.ult_ladung
	x_ladung = s.x_ladung
	unsichtbar_zeit = s.tarn
	if not lebt():
		zeit_tot += delta
	# --- E
	var e: float = s.e
	if e > 0.0:
		if spezial_zeit < SPEZIAL.STOSS and e >= SPEZIAL.STOSS:
			_ton("e_stoss", -1.0, 1.0, 0.03)
			_ton("frau_e", -3.0, 1.0, 0.02)
		if spezial_zeit < SPEZIAL.DREH and e >= SPEZIAL.DREH and not sturz:
			_ton("e_dreh", -2.0, 1.0, 0.03)
		spezial_zeit = e
		_netz_an.e = true
	elif _netz_an.get("e", false):
		_netz_an.e = false
		_spezial_ende()
	if hand_neu:
		hand_neu.visible = s.hand
	if hand_alt:
		hand_alt.visible = not s.hand
	# --- Q
	var q: float = s.q
	if q > 0.0:
		ult_zeit = q
		_netz_an.q = true
	elif _netz_an.get("q", false):
		_netz_an.q = false
		_ult_ende()
	modell.position.y = s.hub
	# --- Dash und Bogen der Bogenschuetzinnen
	if dash_zeit > 0.0:
		dash_zeit += delta
		_dash_haltung(clampf(dash_zeit / DASH_DAUER, 0.0, 1.0))
		dash_bild -= delta
		if dash_bild <= 0.0 and bogen and dash_zeit < DASH_DAUER * 0.9:
			dash_bild = 0.055
			bogen.nachbild()
		if dash_zeit >= DASH_DAUER:
			dash_zeit = 0.0
			modell.position = Vector3.ZERO
	if bogen:
		bogen.netz_zustand(bool(s.get("spannt", false)), bool(s.get("zielt", false)), float(s.get("spann", 0.0)), s.get("ziel", Vector3.ZERO))
		bogen.takt(delta)
	# --- X: Power-up der Ritterin (Lichtstaebe fliegen auch hier, nur zum Ansehen)
	var pz: float = s.power
	if pz > 0.0:
		power_zeit = pz
		_netz_an.x = true
		if lebt():
			_stachel_schiessen(delta)
	elif _netz_an.get("x", false):
		_netz_an.x = false
		power_zeit = 0.0001
		_power_ende()
	if not stacheln.is_empty():
		_stacheln_fliegen(delta)
	# --- Hieb und Sturzhieb
	hieb_nr = clampi(s.hieb_nr, 1, 3)
	hieb = HIEBE[hieb_nr - 1]
	angriff_zeit = s.hieb
	if angriff_zeit > 0.0:
		if not hieb_ton and angriff_zeit > hieb.von - 0.08:
			hieb_ton = true
			_ton("schwung_schwer" if hieb_nr == 3 else "schwung", -8.0, 1.0, 0.04)
		if hieb_nr == 3 and boden and not aufgeschlagen and angriff_zeit > 0.42:
			_aufschlag()
	var hs: float = s.hsturz
	if hs > 0.0:
		if not hieb_unten and hs >= HIEBSTURZ_AB:
			baum.set("parameters/hsturz_tempo/scale", 1.0)
	elif hieb_sturz > 0.0:
		baum.set("parameters/haufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	hieb_sturz = hs
	# --- Schild, Fuesse, Fluegel
	block_kraft = s.block
	baum.set("parameters/block/blend_amount", smoothstep(0.0, 1.0, block_kraft))
	fuesse.soll = s.fuesse
	_fluegel(delta)
	_fluegel_ton(delta)
	# --- Bewegungsart wie bei der echten Figur, Tempo aus der Geschwindigkeit
	var lage: String = LAGEN[clampi(s.lage, 0, LAGEN.size() - 1)]
	_setze(lage)
	var v := Vector2(velocity.x, velocity.z).length()
	match lage:
		"fly":
			baum.set("parameters/tempo_fly/scale", 1.25 if velocity.y > 1.0 else 1.0)
		"walk":
			_schritt_ton(v * delta, 0.57, -24.0)
			var rueck := -1.0 if Vector3(velocity.x, 0, velocity.z).dot(modell.global_basis.z) < -0.2 * v else 1.0
			baum.set("parameters/tempo_walk/scale", rueck * clampf(v / 1.133, 0.6, 1.7))
		"run":
			_schritt_ton(v * delta, 1.08, -20.0)
			baum.set("parameters/tempo_run/scale", clampf(v / 3.61, 0.75, 1.4))
	if not war_boden and boden and _netz_fall < -2.5 and lebt():
		_ton("landung", clampf(-22.0 - _netz_fall, -17.0, -7.0))
	_netz_fall = velocity.y if not boden else 0.0
	if ult_zeit > 0.0:
		rock_hoch = lerpf(rock_hoch, 0.0, 1.0 - exp(-20.0 * delta))
		for i in rock_ketten:
			rock_sim.set_gravity(i, 0.35)
			rock_sim.set_gravity_direction(i, Vector3.DOWN)
	else:
		_rock(delta)

## Netz-Gegnerin: Aktion der echten Figur nachspielen (sync.gd ruft das zum passenden Zeitpunkt auf)
func netz_ereignis(n: String, werte: Array) -> void:
	FARBE.fuer(self)
	match n:
		"hieb":
			hieb_nr = clampi(int(werte[0]), 1, 3)
			hieb = HIEBE[hieb_nr - 1]
			angriff_zeit = 0.0001
			aufgeschlagen = false
			hieb_ton = false
			spur_punkte.clear()
			_einmal("attack%d" % hieb_nr)
		"e":
			for k in [1, 2, 3]:
				baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			angriff_zeit = 0.0
			sturz = werte[0]
			_ton("e_laden", -4.0, 1.0, 0.0)
			baum.set("parameters/%s/request" % ("sturz" if sturz else "spezial"), AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		"e_aufprall":
			baum.set("parameters/aufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			baum.set("parameters/sturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			effekt.aufprall(werte[0])
			_ton("e_aufprall", 0.0, 1.0, 0.03)
		"hsturz":
			for k in [1, 2, 3]:
				baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			angriff_zeit = 0.0
			hieb_unten = false
			baum.set("parameters/hsturz_tempo/scale", 0.46 / HIEBSTURZ_AB)
			baum.set("parameters/hsturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			_ton("schwung_schwer", -7.0, 0.95, 0.04)
		"hsturz_auf":
			hieb_unten = true
			baum.set("parameters/haufprall_tempo/scale", 0.35)
			baum.set("parameters/haufprall/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			baum.set("parameters/hsturz/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			_ton("krach", -6.0)
			EFFEKTE.krater(get_parent(), werte[0])
		"q":
			for k in [1, 2, 3]:
				baum.set("parameters/attack%d/request" % k, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			angriff_zeit = 0.0
			if power_zeit > 0.0:
				power_zeit = 0.0
				_netz_an.x = false
				power_effekt.sofort_aus()
			zustand_fx.zuruecksetzen()
			if bogen_ult:
				bogen_ult.start(true) # Goldpfeil: nur die Bilder, der Ablauf folgt ult_zeit aus dem Netz
				if eigene_ult_bogen:
					baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			else:
				ult_effekt.start()
				baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		"q_schuss":
			if bogen_ult:
				bogen_ult.netz_schuss(werte[0], werte[1], bool(werte[2]))
		"q_mitte":
			ult_effekt.mitte_festlegen(werte[0])
		"x":
			if bogen:
				bogen.x_laden(String(FIGUREN[art].get("x", "eis")))
			elif FIGUREN[art].get("x", "") == "power":
				stachel_takt = 0.35
				zustand_fx.zuruecksetzen()
				power_effekt.an()
				_ton("e_laden", -4.0, 1.3, 0.0)
			else:
				_tarn_effekt()
		"tarn_ende":
			_tarn_ende_effekt()
		"schuss":
			if bogen:
				bogen.netz_schuss(werte[0], werte[1], String(werte[2]))
		"zustand":
			# Eis- oder Feuerpfeil hat sie getroffen (die Getroffene hat entschieden): nur die Bilder
			zustand_fx.treffer(String(werte[0]), werte[1], true)
		"dash":
			dash_richtung = werte[0]
			dash_art = String(werte[1])
			dash_yaw = modell.rotation.y
			if dash_art == "vor":
				dash_yaw = atan2(dash_richtung.x, dash_richtung.z)
			dash_zeit = 0.0001
			dash_bild = 0.0
			if eigene_dashes:
				baum.set("parameters/dash_%s/request" % dash_art, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			if bogen:
				_ton("dash_wusch", -4.0, 1.0, 0.08)
			else:
				_ton("schwung", -5.0, 1.4, 0.06)
				_ton("fluegel", -12.0, 1.6, 0.06)
		"getroffen":
			var aus: Vector3 = werte[1]
			var zu := aus - global_position
			zu.y = 0.0
			if werte[0] == "geblockt":
				_block_effekt(zu.normalized())
			elif werte[3]:
				_treffer_effekt(werte[2])
		"tod":
			abgestuerzt = werte[0]
			# Finisher (finisher.gd): auch hier abspielen, mit der eigenen Spielerin als Siegerin
			var f := get_parent().get_node_or_null("Finisher") if werte.size() > 1 and werte[1] else null
			finisher_tod = f != null and f.starten(self)
			_tod_effekt()
		"neu":
			startpunkt = werte[0]
			_netz_an.clear()
			neu_anfangen()
# ---------------------------------------------------------------- Aufleuchten bei Treffern
static var _glut_shader: Shader
static func _glut() -> Shader:
	if _glut_shader == null:
		_glut_shader = Shader.new()
		_glut_shader.code = """shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;
uniform float kraft = 0.0;
void fragment() {
	float rand = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	ALBEDO = mix(vec3(0.75, 0.05, 0.01), vec3(1.0, 0.50, 0.12), rand) * (0.7 + 1.8 * rand);
	ALPHA = clamp(kraft * (0.18 + 1.1 * rand), 0.0, 1.0);
}"""
	return _glut_shader

## Gluehender Rand ueber der ganzen Figur, klingt in gut 0,2 s ab.
## Bei der Netz-Gegnerin kommt die Treffer-Bestaetigung (sync.gd) meist vor dem Ereignis: dann nicht doppelt.
func _blitzen(sofort := false) -> void:
	var jetzt := Time.get_ticks_msec()
	if netz and not sofort and jetzt - _blitz_ms < 350:
		return
	if unsichtbar_zeit > 0.0 or tarn > 0.5:
		return # unsichtbar: das Aufleuchten wuerde sie verraten
	_blitz_ms = jetzt
	if blitz == null:
		blitz = ShaderMaterial.new()
		blitz.shader = _glut()
	if not is_instance_valid(modell):
		return
	_blitz_aus()
	for m in modell.find_children("*", "MeshInstance3D", true, false):
		# Nur der Koerper und was sie traegt (keine Effekt-Flaechen wie das Leuchten am Goldpfeil: die waeren sonst ein Viereck)
		if m.material_overlay == null and m.visible and not (m.mesh is PrimitiveMesh):
			m.material_overlay = blitz
			_blitz_teile.append(m)
	blitz_kraft = 1.0
	blitz.set_shader_parameter("kraft", 1.0)

func _blitz_takt(delta: float) -> void:
	if blitz_kraft <= 0.0:
		return
	blitz_kraft = maxf(0.0, blitz_kraft - delta * 4.5)
	blitz.set_shader_parameter("kraft", blitz_kraft)
	if blitz_kraft == 0.0:
		_blitz_aus()

func _blitz_aus() -> void:
	for m in _blitz_teile:
		if is_instance_valid(m) and m.material_overlay == blitz:
			m.material_overlay = null
	_blitz_teile.clear()

## Treffer wurde von der anderen Seite bestaetigt (sync.gd): Netz-Gegnerin sofort aufleuchten lassen
func treffer_bestaetigt() -> void:
	_blitzen(true)

# ---------------------------------------------------------------- Abstand zur Wand
## Die Kapsel ist schmal (0,27 m), Fluegel, Schild, Schultern und das Schwert ragen weiter hinaus. Damit nichts
## davon in einer Wand steckt, wird jeden Takt von der Koerperachse zu diesen Punkten getastet. Steckt ein Punkt
## in der Wand, schiebt sie sich sanft davon weg (mit der Kapsel, also nie in eine andere Wand hinein), und der
## Teil der Geschwindigkeit, der in die Wand zeigt, entfaellt (sonst zittert sie zwischen Laufen und Schieben).
const WAND_LUFT := 0.05
var _wand_knochen: PackedInt32Array = []
var _wand_hand := -1

func _wand_punkte_suchen() -> void:
	_wand_knochen.clear()
	var fluegel := 0
	for i in skelett.get_bone_count():
		var n := skelett.get_bone_name(i)
		if n in ["chest", "head", "neck", "hips", "schild", "faust"] or n.begins_with("clav") or n.begins_with("forearm") or n.begins_with("hand"):
			_wand_knochen.append(i)
		elif n.begins_with("wing"):
			# Die Daemonin hat ueber 160 Fluegelknochen: jeder sechste reicht
			if fluegel % 6 == 0 or skelett.get_bone_children(i).is_empty():
				_wand_knochen.append(i)
			fluegel += 1
	_wand_hand = hand

var wand_abstand_an := true
func _wand_abstand(delta: float) -> void:
	if not wand_abstand_an or not is_instance_valid(skelett) or not lebt():
		return
	if _wand_knochen.is_empty():
		_wand_punkte_suchen()
	var raum := get_world_3d().direct_space_state
	var mitte := global_position
	var welt := skelett.global_transform
	var punkte: Array[Vector3] = []
	for k in _wand_knochen:
		punkte.append((welt * skelett.get_bone_global_pose(k)).origin)
	# Schwert nur in Ruhe und beim Laufen: beim Zuschlagen darf es die Wand streifen, sonst ruckt sie zurueck
	if _wand_hand >= 0 and angriff_zeit <= 0.0 and spezial_zeit <= 0.0 and ult_zeit <= 0.0 and hieb_sturz <= 0.0:
		var g := welt * skelett.get_bone_global_pose(_wand_hand)
		punkte.append(g * klinge_b)
		punkte.append(g * klinge_b.lerp(klinge_0, 0.5))
	var schub := Vector3.ZERO
	for p in punkte:
		var o := Vector3(p.x - mitte.x, 0.0, p.z - mitte.z)
		var weit := o.length()
		if weit < 0.24 or p.y < mitte.y + 0.15:
			continue
		var r := o / weit
		var von := Vector3(mitte.x, p.y, mitte.z)
		var h := raum.intersect_ray(PhysicsRayQueryParameters3D.create(von, p + r * WAND_LUFT, 1, [get_rid()]))
		if h.is_empty():
			continue
		var tief: float = weit + WAND_LUFT - von.distance_to(h.position)
		var n: Vector3 = h.normal
		n.y = 0.0
		if tief <= 0.0 or n.length() < 0.3:
			continue # Boden oder Decke: darum kuemmert sich die Kapsel
		n = n.normalized()
		# je Richtung nur das tiefste Stueck (mehrere Punkte an derselben Wand addieren sich nicht)
		var schon := schub.dot(n)
		if tief > schon:
			schub += n * (tief - schon)
	if schub.length() < 0.002:
		return
	var weg := schub.limit_length(0.25) * minf(1.0, 30.0 * delta)
	move_and_collide(weg)
	var richtung := schub.normalized()
	var hinein := velocity.dot(-richtung)
	if hinein > 0.0:
		velocity += richtung * hinein
