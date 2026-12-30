extends Node3D
## Taste Q der Bogenschuetzinnen (PLAN_BOGEN.md 4.3): der Goldpfeil.
## 0,0-0,5 s sie schwebt 0,6 m hoch, ab 0,15 s Risse in der Kleidung, bei 0,62 s zerspringt sie (Seide und Eiskristalle
## bzw. Bluetenblaetter und Glut), darunter der zweite Skin. 1,1-2,6 s goldener Staub stroemt aus ihrer Brust in den
## Pfeil, seine Aura waechst. Ab 2,6 s zielen: der goldene Ring rastet auf die Gegnerin ein (frei zu sehen, bis 60 m,
## nicht unsichtbar). Linksklick = Schuss, sonst geht er bei 5,0 s von selbst los. Danach Nachleuchten, die Kleidung
## setzt sich aus Licht von unten wieder zusammen, sie landet.
## Der Pfeil (pfeil.gd, Art "gold"): 40 m/s, lenkt zur eingerasteten Gegnerin, solange sie frei zu sehen ist (nicht um
## Ecken), nicht blockbar, 100 Schaden, bleibt in Waenden stecken. Sie selbst ist die ganze Zeit angreifbar.
## Die Verwandlung (Ruestungs-Shader mit Rissen und Naht, Ult-Koerper, Reif) gehoert ult.gd (spielerin.ult_effekt).
## Online: "q" startet die Bilder, der Ablauf folgt ult_zeit aus dem Netz, "q_schuss" bringt den Pfeil (nur zum Ansehen).

const PFEIL := preload("res://pfeil.gd")
const EFFEKTE := preload("res://effekte.gd")
const TON := preload("res://ton.gd")
const FARBE := preload("res://farbe.gd")

const HOCH := 0.6 # so hoch schwebt sie
const STEIGEN := 0.5 # bis hier ist sie oben
const RISSE := 0.15 # Risse in der Kleidung ab hier
const BERST := 0.62 # die Kleidung zerspringt
const STAUB := 1.1 # goldener Staub stroemt in den Pfeil
const STAUB_ENDE := 2.6
const ZIELEN := 2.6 # ab hier: Linksklick = Schuss
const AUTO := 5.0 # spaetestens hier geht er von selbst los
const NACH := 0.9 # nach dem Schuss: Nachleuchten, Kleidung kehrt zurueck, sie landet
const RUECK := 0.08 # (nach dem Schuss) Kleidung waechst von unten ...
const RUECK_ENDE := 0.72 # ... bis hier
const REICHWEITE := 60.0
const FANG := 0.30 # rad: so nah an der Bildmitte rastet der Ring ein ...
const HALTEN := 0.55 # ... und so weit darf sie danach wandern
const TEMPO := 40.0
const LENKUNG := 3.2 # rad/s
const SCHADEN := 100
const GOLD := Color(1.0, 0.78, 0.30)
const GOLD_HELL := Color(1.0, 0.93, 0.70)
const STAUB_ZAHL := 72 # Staubkoerner (je eines mit zwei kleineren Nachzueglern: so wirken sie wie Spuren)
const STAUB_SPUR := 3

const STAUB_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	// immer zur Kamera, Groesse aus der Instanz
	float g = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * g, INV_VIEW_MATRIX[1] * g, INV_VIEW_MATRIX[2] * g, MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float kern = exp(-r * r * 90.0);
	ALBEDO = mix(COLOR.rgb * 2.0, vec3(1.0, 0.93, 0.75) * 2.2, clamp(kern, 0.0, 1.0) * 0.7);
	ALPHA = clamp((exp(-r * r * 6.0) + kern) * COLOR.a * 1.4, 0.0, 1.0) * step(r, 1.0);
}"""

var s: Node3D # die Figur (spielerin.gd)
var u: Node3D # ult.gd der Figur: Verwandlung
var laeuft := false
var nur_bild := false # Netz-Gegnerin: nur die Bilder (Schaden macht ihre echte Figur)
var alt := 0.0 # ult_zeit im letzten Bild
var schuss_zeit := -1.0 # ult_zeit beim Schuss (-1: noch nicht)
var ziel: Node3D = null # eingerastete Gegnerin
var einrasten := 0.0 # 0..1 weich (HUD)
var puppe_warte := 0.0 # Uebungsgegnerin: so lange nach Beginn des Zielens schiesst sie (wenn eingerastet)
var pfeil: Node3D = null # zuletzt geschossener Goldpfeil (Tests)
var gold_netz: Mesh
var staub: MultiMeshInstance3D
var staub_mm: MultiMesh
var staub_daten: Array = [] # je Korn [Brust 0/1, Phase, Tempo, Groesse, Drehung, Seite, Ziel am Schaft 0..1]
var aura: MeshInstance3D
var aura_mat: ShaderMaterial
var schaft: MeshInstance3D
var schaft_mat: ShaderMaterial
var licht: OmniLight3D
var brust: Array[Node3D] = [] # Halter an brustL/brustR (nach allen Modifiern: mit Drehung und Wippen)
var _rueck := 0 # 0 noch nicht, 1 Kleidung waechst, 2 fertig

static var _shader_je_art := {}
static var _bilder := {}

static func _geteilt(n: String, code: String) -> Shader:
	if not _shader_je_art.has(n):
		var sh := Shader.new()
		sh.code = code
		_shader_je_art[n] = sh
	return _shader_je_art[n]

func einrichten(figur: Node3D) -> void:
	s = figur
	u = s.ult_effekt
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var b: Node3D = s.bogen
	gold_netz = PFEIL.netz(Color(1.0, 0.80, 0.36), Color(1.0, 0.90, 0.55), 3.0, Color(1.0, 0.70, 0.22))
	b.x_netze["gold"] = gold_netz
	var sk: Skeleton3D = s.skelett
	for n: String in ["brustL", "brustR"]:
		var k := sk.find_bone(n)
		if k < 0:
			k = sk.find_bone("chest")
		var h := BoneAttachment3D.new()
		h.name = "Goldstaub_" + n
		sk.add_child(h)
		if k >= 0:
			h.bone_idx = k
		brust.append(h)
	# Goldstaub: viele kleine Lichtpunkte, je Bild auf ihrer Bahn von der Brust zum Pfeil gesetzt
	staub_mm = MultiMesh.new()
	staub_mm.transform_format = MultiMesh.TRANSFORM_3D
	staub_mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	staub_mm.mesh = q
	staub_mm.instance_count = STAUB_ZAHL * STAUB_SPUR
	staub_mm.visible_instance_count = 0
	staub = MultiMeshInstance3D.new()
	staub.name = "Goldstaub"
	staub.multimesh = staub_mm
	var sm := ShaderMaterial.new()
	sm.shader = _geteilt("staub", STAUB_SHADER)
	staub.material_override = sm
	staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	staub.top_level = true
	staub.custom_aabb = AABB(Vector3(-3000, -600, -3000), Vector3(6000, 1200, 6000))
	staub.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(staub)
	staub.global_transform = Transform3D.IDENTITY
	for i in STAUB_ZAHL:
		staub_daten.append([i % 2, randf(), randf_range(1.0, 1.5), randf_range(0.035, 0.065), randf() * TAU, randf_range(-1.0, 1.0), randf_range(0.2, 0.85)])
	# Aura, Leuchten entlang des Schafts und Licht: am Pfeil in der Hand (verschwinden mit ihm)
	var hand: MeshInstance3D = b.pfeil_hand
	aura = MeshInstance3D.new()
	aura.name = "GoldAura"
	var aq := QuadMesh.new()
	aq.size = Vector2.ONE
	aura.mesh = aq
	aura_mat = ShaderMaterial.new()
	aura_mat.shader = PFEIL.aura_shader()
	aura.material_override = aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.extra_cull_margin = 1.5
	aura.position = Vector3(0, 0, PFEIL.LAENGE * 0.42)
	aura.visible = false
	hand.add_child(aura)
	schaft = MeshInstance3D.new()
	schaft.name = "GoldSchaft"
	var sq := QuadMesh.new()
	sq.size = Vector2.ONE
	schaft.mesh = sq
	schaft_mat = ShaderMaterial.new()
	schaft_mat.shader = PFEIL.streif_shader()
	schaft_mat.set_shader_parameter("farbe", GOLD)
	schaft_mat.set_shader_parameter("laenge", PFEIL.LAENGE + 0.16)
	schaft_mat.set_shader_parameter("breite", 0.03)
	schaft_mat.set_shader_parameter("staerke", 0.0)
	schaft.material_override = schaft_mat
	schaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schaft.extra_cull_margin = 2.0
	schaft.position = Vector3(0, 0, -0.08)
	schaft.visible = false
	hand.add_child(schaft)
	licht = OmniLight3D.new()
	licht.light_color = GOLD
	licht.omni_range = 4.5
	licht.light_energy = 0.0
	licht.shadow_enabled = false
	licht.position = Vector3(0, 0, PFEIL.LAENGE * 0.4)
	licht.visible = false
	hand.add_child(licht)

func _ton(n: String, db: float, hoehe := 1.0) -> void:
	if s.puppe or s.netz:
		TON.ort(n, s.global_position + Vector3.UP * 1.4, db, hoehe, 0.0)
	else:
		TON.spiel(n, db, hoehe, 0.0)

## Gold bleibt Gold: Effekte nicht in die Farbe der Figur umfaerben (farbe.gd)
func _gold(f: Callable) -> void:
	FARBE.violett = false
	f.call()
	FARBE.fuer(s)

# ---------------------------------------------------------------- Ablauf
## Beginn (spielerin.ulti bzw. Netz-Ereignis "q" mit bild = true)
func start(bild := false) -> void:
	laeuft = true
	nur_bild = bild
	alt = 0.0
	schuss_zeit = -1.0
	ziel = null
	einrasten = 0.0
	_rueck = 0
	puppe_warte = randf_range(0.35, 1.3)
	var b: Node3D = s.bogen
	b.abbrechen()
	b.ult = true
	b.ult_halt = true
	b.nachlegen = 0.0
	if u.verwandlung:
		for x: MeshInstance3D in u.huelle:
			var l: Array = x.get_meta("ult")
			for i in l.size():
				x.set_surface_override_material(i, l[i])
		u._setz("kante", 0.0)
		u._setz("risse", 0.0)
		u._setz("glanz", 0.0)
	_ton("q_schweben", -10.0, 1.15)
	_gold(func() -> void:
		EFFEKTE.ring(s.get_parent(), s.global_position + Vector3.UP * 0.06, 2.4, GOLD, 0.6)
		EFFEKTE.stoss(s.get_parent(), s.global_position + Vector3.UP * 0.4, GOLD_HELL, 16, 2.0, 0.03))

func stopp() -> void:
	laeuft = false
	ziel = null
	einrasten = 0.0
	staub_mm.visible_instance_count = 0
	aura.visible = false
	schaft.visible = false
	licht.visible = false
	var b: Node3D = s.bogen
	b.ult = false
	b.ult_halt = false
	b.abbrechen()
	b.nachlegen = 0.0
	b.pfeil_hand.mesh = b.x_netze.get(b.x_pfeil, b.pfeil_netz) if b.x_pfeil != "" else b.pfeil_netz

## Hoehe ueber dem Boden (modell.position.y): hoch, schweben, nach dem Schuss landen
func hub() -> float:
	var t: float = s.ult_zeit
	var h := HOCH * smoothstep(0.0, STEIGEN, t)
	if schuss_zeit >= 0.0:
		h *= 1.0 - smoothstep(schuss_zeit + 0.25, schuss_zeit + NACH - 0.05, t)
	return h

## Ende erreicht (nach dem Schuss und dem Nachleuchten)
func fertig() -> bool:
	return schuss_zeit >= 0.0 and s.ult_zeit >= schuss_zeit + NACH

## Zielphase (Kamera ueber die Schulter, Ring)
func zielt_jetzt() -> bool:
	return laeuft and schuss_zeit < 0.0 and s.ult_zeit >= ZIELEN - 0.3

## Linksklick der Spielerin
func klick() -> void:
	if laeuft and not nur_bild and schuss_zeit < 0.0 and s.ult_zeit >= ZIELEN:
		schiessen()

## Je Physik-Takt (nur die echte Figur, spielerin._bogen_ult_takt)
func takt(delta: float) -> void:
	if not laeuft:
		return
	var t: float = s.ult_zeit
	var b: Node3D = s.bogen
	if schuss_zeit < 0.0:
		if t >= ZIELEN - 0.3:
			_einrasten_pruefen()
		if t >= STAUB:
			# Der Goldpfeil liegt auf der Sehne und wird gespannt, waehrend der Staub hineinstroemt
			b.haelt = true
			b.spann = smoothstep(STAUB, STAUB_ENDE, t)
		if t >= AUTO:
			schiessen()
		elif s.puppe and t >= ZIELEN + puppe_warte and is_instance_valid(ziel):
			schiessen()
	elif is_instance_valid(ziel) and not ziel.lebt():
		ziel = null
	einrasten = move_toward(einrasten, 1.0 if is_instance_valid(ziel) and schuss_zeit < 0.0 else 0.0, delta * 7.0)
	b.ult_halt = schuss_zeit < 0.0 or t < schuss_zeit + 0.35

## Ring: die Gegnerin nahe der Bildmitte (bzw. dem Ziel der Uebungsgegnerin), frei zu sehen, bis 60 m, nicht unsichtbar
func _einrasten_pruefen() -> void:
	var von: Vector3
	var vor: Vector3
	var bogen_p: Vector3 = s.global_position + Vector3.UP * (1.4 + s.modell.position.y)
	if s.puppe or s.kamera == null:
		von = bogen_p
		vor = (s.bogen.ziel - von).normalized()
	else:
		var ks: Array = s.kamera_strahl()
		von = ks[0]
		vor = (ks[1] as Vector3).normalized()
	var beste: Node3D = null
	var bester := INF
	for g in s.gegner_liste():
		if not is_instance_valid(g) or g == s or not g.lebt() or g.get("im_finisher"):
			continue
		if float(g.get("unsichtbar_zeit")) > 0.0 or float(g.get("tarn")) > 0.3:
			continue # unsichtbar (Daemonin X): der Ring findet sie nicht
		var c: Vector3 = g.global_position + Vector3.UP * 1.15
		if bogen_p.distance_to(c) > REICHWEITE:
			continue
		var w := vor.angle_to(c - von)
		if w > (HALTEN if g == ziel else FANG):
			continue
		if not s.strahl(bogen_p, c).is_empty():
			continue # Mauer oder Haus dazwischen
		if w < bester:
			bester = w
			beste = g
	if beste != null and beste != ziel:
		_ton("q_bereit", -13.0, 1.8)
	ziel = beste

func schiessen() -> void:
	if schuss_zeit >= 0.0 or not laeuft or nur_bild:
		return
	var b: Node3D = s.bogen
	schuss_zeit = s.ult_zeit
	var start: Vector3 = b.pfeil_hand.global_position if b.pfeil_hand.visible else s.global_position + Vector3.UP * (1.4 + s.modell.position.y)
	var frei_ziel := is_instance_valid(ziel)
	var zp: Vector3 = (ziel.global_position + Vector3.UP * 1.15) if frei_ziel else b.ziel
	var d := zp - start
	if d.length() < 1.0 or (not frei_ziel and d.normalized().dot(b.richtung) < 0.3):
		d = b.richtung
	var v := d.normalized() * TEMPO
	var p := PFEIL.new()
	s.get_parent().add_child(p)
	p.getroffen_cb = b.getroffen
	p.einschlag_cb = _einschlag
	p.starten(s, start, v, "gold", SCHADEN, SCHADEN, true, gold_netz)
	if frei_ziel:
		p.ziel = ziel
		p.lenkung = LENKUNG
	pfeil = p
	s._melde("q_schuss", [start, v, frei_ziel])
	_schuss_bild(start, v.normalized())
	b.haelt = false
	b.spann = 0.0
	b.spann_zeit = 0.0
	b.nachlegen = NACH + 1.0 # kein neuer Pfeil in der Hand bis zum Ende

## Netz-Gegnerin: ihr Goldpfeil nur zum Ansehen (lenkt zur eigenen Spielerin, wenn er auf sie eingerastet war)
func netz_schuss(start: Vector3, v: Vector3, gesperrt: bool) -> void:
	if not laeuft:
		return
	if schuss_zeit < 0.0:
		schuss_zeit = maxf(s.ult_zeit, ZIELEN)
	var p := PFEIL.new()
	s.get_parent().add_child(p)
	p.einschlag_cb = _einschlag
	p.starten(s, start, v, "gold", 0, 0, false, gold_netz)
	if gesperrt:
		var l: Array = s.gegner_liste()
		if not l.is_empty():
			p.ziel = l[0]
			p.lenkung = LENKUNG
	pfeil = p
	_schuss_bild(start, v.normalized())

func _schuss_bild(start: Vector3, dir: Vector3) -> void:
	if s.eigene_ult_schuss and s.ult_zeit < AUTO - 0.1:
		# frueher Klick: die Ult-Animation zielt noch bis 5.0 s, also gleich in die Schuss-Bewegung schneiden
		s.baum.set("parameters/ult/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		s.baum.set("parameters/ult_schuss/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_ton("q_grosser_pfeil", -3.0, 1.15)
	_ton("schwung", -5.0, 0.75)
	var w := s.get_parent()
	_gold(func() -> void:
		u._stern(start, 3.5, 0.3)
		EFFEKTE.funken(w, start, dir, GOLD, 40, 9.0, 25.0)
		EFFEKTE.stoss(w, start, GOLD_HELL, 24, 3.0, 0.04)
		EFFEKTE.ring(w, s.global_position + Vector3.UP * 0.06, 3.5, GOLD, 0.5))
	if not s.puppe and not s.netz:
		s.wucht = 2.2

## Der Goldpfeil schlaegt ein (pfeil.gd): in einer Kaempferin (gross) oder in Wand und Boden (Funken, Risse)
func _einschlag(p: Vector3, n: Vector3, koerper: bool) -> void:
	if not is_inside_tree():
		return
	var w := s.get_parent()
	_gold(func() -> void:
		u._stern(p, 5.5 if koerper else 3.0, 0.45 if koerper else 0.3)
		EFFEKTE.funken(w, p, n, GOLD, 70 if koerper else 45, 12.0 if koerper else 8.0, 70.0 if koerper else 55.0)
		EFFEKTE.stoss(w, p, GOLD_HELL, 40 if koerper else 22, 5.0 if koerper else 3.0, 0.05)
		if koerper:
			EFFEKTE.ring(w, Vector3(p.x, p.y - 1.0, p.z), 4.0, GOLD, 0.6)
		else:
			EFFEKTE.risse(w, p + n * 0.03, 1.3, n))
	var l := OmniLight3D.new()
	l.light_color = GOLD
	l.omni_range = 9.0 if koerper else 6.0
	l.light_energy = 7.0 if koerper else 4.0
	l.shadow_enabled = false
	w.add_child(l)
	l.global_position = p + n * 0.4
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.55)
	tw.tween_callback(l.queue_free)
	TON.ort("q_finale" if koerper else "krach", p, -2.0 if koerper else -6.0, 1.0 if koerper else 1.3, 0.0)

# ---------------------------------------------------------------- Bilder (echte Figur und Netz-Gegnerin)
func _process(_delta: float) -> void:
	if not laeuft:
		return
	FARBE.fuer(s)
	var t: float = s.ult_zeit
	if t <= 0.0:
		return
	var b: Node3D = s.bogen
	if nur_bild:
		b.ult_halt = schuss_zeit < 0.0 or t < schuss_zeit + 0.35
	if alt < STAUB and t >= STAUB and schuss_zeit < 0.0:
		# Der Pfeil entsteht aus Licht auf der Sehne
		b.pfeil_hand.mesh = gold_netz
		var hp: Vector3 = b.pfeil_hand.global_position if b.pfeil_hand.visible else s.global_position + Vector3.UP * (1.4 + s.modell.position.y)
		_gold(func() -> void: EFFEKTE.stoss(s.get_parent(), hp, GOLD_HELL, 22, 2.0, 0.03))
		_ton("q_laden", -5.0, 1.3)
		_ton("goldstaub", -6.0, 1.0)
	if alt < ZIELEN and t >= ZIELEN and schuss_zeit < 0.0:
		_ton("q_bereit", -10.0, 1.35)
	_kleidung(t)
	_staub_takt(t)
	_aura_takt(t)
	alt = t

## Kleidung: Risse, Zerspringen, nach dem Schuss Rueckkehr von unten mit leuchtender Naht (wie die Ult der Ritterin)
func _kleidung(t: float) -> void:
	if not u.verwandlung:
		return
	if t < BERST:
		u._setz("risse", smoothstep(RISSE, BERST, t))
	elif alt < BERST:
		u._setz("risse", 0.0)
		_bersten()
	# Randlicht auf dem Koerper: waechst mit dem Pfeil, nach dem Schuss ein kurzes Nachleuchten
	var glanz := 0.0
	if schuss_zeit < 0.0:
		glanz = 0.40 * smoothstep(STAUB, STAUB_ENDE, t) * (0.85 + 0.15 * sin(t * 8.0))
	else:
		glanz = 1.1 * exp(-(t - schuss_zeit) * 3.2)
	u._setz("glanz", glanz)
	if schuss_zeit < 0.0:
		return
	var n := t - schuss_zeit
	var fuss: float = s.modell.global_position.y
	if n >= RUECK and n < RUECK_ENDE:
		var sch := lerpf(-0.10, 2.05, smoothstep(RUECK, RUECK_ENDE, n))
		if _rueck == 0:
			_rueck = 1
			for x: MeshInstance3D in u.huelle:
				x.visible = true
			for a: Array in u.alle:
				a[0].set_shader_parameter("seite", 1.0 if a[1] else -1.0)
			u._setz("kante", 1.0)
			_ton("q_ruestung", -5.0, 1.1)
		u._setz("boden", fuss)
		u._setz("schnitt", sch)
		u.reif.visible = true
		u.reif.global_position = Vector3(s.modell.global_position.x, fuss + sch, s.modell.global_position.z)
		u.reif.material_override.set_shader_parameter("kraft", 0.55 * smoothstep(-0.1, 0.1, sch) * (1.0 - smoothstep(1.75, 2.05, sch)))
		if randf() < 0.5:
			EFFEKTE.funken(s.get_parent(), u.reif.global_position, Vector3.UP, u.GOLD, 4, 4.0, 85.0)
	elif n >= RUECK_ENDE and _rueck < 2:
		_rueck = 2
		u.koerper.visible = false
		u.rest.visible = false
		u.reif.visible = false
		u._setz("kante", 0.0)
		for x: MeshInstance3D in u.huelle:
			x.visible = true
			for i in x.mesh.get_surface_count():
				x.set_surface_override_material(i, null)
		u._stern(Vector3(s.modell.global_position.x, fuss + 1.2, s.modell.global_position.z), 3.0, 0.3, true)

func _bersten() -> void:
	_ton("q_bersten", -3.0, 1.12)
	_ton("frau_q", -6.0, 1.05)
	for x: MeshInstance3D in u.huelle:
		x.visible = false
	u.koerper.visible = true
	u.rest.visible = true
	var p: Vector3 = s.modell.global_position + Vector3.UP * 0.95
	var d: Dictionary = s.FIGUREN[s.art]
	var f: Color = d.get("q_fetzen", Color(0.9, 0.9, 0.95))
	fetzen(s.get_parent(), p, f, String(d.get("q_form", "seide")), 70)
	if String(d.get("q_glanz", "")) == "glut":
		glut(s.get_parent(), p, 60)
	else:
		u._splitter(p, Color(0.82, 0.94, 1.0), 0.9, 60, 7.0, Vector3(0.025, 0.07, 0.012))
	EFFEKTE.ring(s.get_parent(), s.global_position + Vector3.UP * 0.08, 3.2, FARBE.c(Color(1.0, 0.72, 0.25)), 0.6)
	u._stern(p, 4.5, 0.35, true)
	if not s.puppe and not s.netz:
		s.wucht = 1.6

## Goldstaub: zwei Stroeme von der Brust in den Pfeil (verteilt ueber den ganzen Schaft), mit kleinen Wirbeln.
## Jedes Korn zieht zwei kleinere Nachzuegler hinter sich her: so sieht man die Bahnen.
func _staub_takt(t: float) -> void:
	var b: Node3D = s.bogen
	var k := smoothstep(STAUB, STAUB + 0.25, t) * (1.0 - smoothstep(STAUB_ENDE - 0.25, STAUB_ENDE + 0.1, t))
	if k <= 0.001 or schuss_zeit >= 0.0 or not b.pfeil_hand.visible or brust.size() < 2:
		staub_mm.visible_instance_count = 0
		return
	staub_mm.visible_instance_count = STAUB_ZAHL * STAUB_SPUR
	var ht: Transform3D = b.pfeil_hand.global_transform
	for i in STAUB_ZAHL:
		var d: Array = staub_daten[i]
		var hin: Vector3 = ht * Vector3(0, 0, PFEIL.LAENGE * float(d[6]))
		var von: Vector3 = brust[d[0]].global_position
		von += (hin - von).normalized() * 0.06 # knapp vor der Brust
		var achse := (hin - von).normalized()
		var q1 := achse.cross(Vector3.UP)
		q1 = q1.normalized() if q1.length() > 0.01 else Vector3.RIGHT
		var q2 := achse.cross(q1).normalized()
		var mitte := (von + hin) * 0.5 + Vector3.UP * 0.08 + q1 * float(d[5]) * 0.12
		for j in STAUB_SPUR:
			var w := fmod(t * float(d[2]) + float(d[1]) - j * 0.035 + 10.0, 1.0)
			var p := von.lerp(mitte, w).lerp(mitte.lerp(hin, w), w)
			var r := 0.04 * (1.0 - w)
			p += (q1 * cos(w * 12.0 + float(d[4])) + q2 * sin(w * 12.0 + float(d[4]))) * r
			var a := k * smoothstep(0.0, 0.1, w) * (1.0 - smoothstep(0.8, 1.0, w)) * (1.0 - 0.3 * j)
			var g: float = float(d[3]) * (1.0 - 0.35 * w) * (1.0 - 0.25 * j)
			var n := i * STAUB_SPUR + j
			staub_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * g), p))
			staub_mm.set_instance_color(n, Color(1.0, 0.70, 0.22, a))

## Aura des Pfeils: waechst mit dem Staub, pulsiert beim Zielen, geht mit dem Schuss
func _aura_takt(t: float) -> void:
	var laden := smoothstep(STAUB, STAUB_ENDE, t)
	var an := laden > 0.0 and schuss_zeit < 0.0
	aura.visible = an
	schaft.visible = an
	licht.visible = an
	if not an:
		return
	var puls := 0.08 * sin(t * 9.0) * float(t > ZIELEN)
	aura.scale = Vector3.ONE * lerpf(0.12, 0.85, laden) * (1.0 + puls)
	aura_mat.set_shader_parameter("staerke", lerpf(0.3, 1.0, laden))
	aura_mat.set_shader_parameter("strahlen", laden)
	schaft_mat.set_shader_parameter("staerke", laden * 0.9)
	schaft_mat.set_shader_parameter("breite", lerpf(0.02, 0.06, laden))
	licht.light_energy = lerpf(0.4, 2.6, laden) * (1.0 + puls)

# ---------------------------------------------------------------- Teilchen beim Zerspringen
## Fetzen der Kleidung: Seide (Frostschuetzin) bzw. Bluetenblaetter (Flammenschuetzin), flattern davon
static func fetzen(wo: Node, p: Vector3, f: Color, form: String, menge: int) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.9
	c.amount = menge
	c.lifetime = 2.2
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.22, 0.7, 0.16)
	c.direction = Vector3.UP
	c.spread = 180.0
	c.initial_velocity_min = 1.0
	c.initial_velocity_max = 4.5
	c.gravity = Vector3(0, -1.2, 0)
	c.damping_min = 1.5
	c.damping_max = 3.0
	c.angle_max = 360.0
	c.angular_velocity_min = -260.0
	c.angular_velocity_max = 260.0
	c.scale_amount_min = 0.6
	c.scale_amount_max = 1.3
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(0.7, 0.9))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	var fa := Gradient.new()
	fa.set_color(0, Color(1, 1, 1, 1))
	fa.set_color(1, Color(1, 1, 1, 0))
	fa.add_point(0.75, Color(1, 1, 1, 0.9))
	c.color_ramp = fa
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = f
	m.albedo_texture = _form_bild(form)
	m.emission_enabled = true
	m.emission = f * 0.3
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.11) if form == "blatt" else Vector2(0.11, 0.08)
	q.material = m
	c.mesh = q
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wo.add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)
	return c

## Glut, die aufsteigt (Flammenschuetzin)
static func glut(wo: Node, p: Vector3, menge: int) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.85
	c.amount = menge
	c.lifetime = 1.8
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.25, 0.7, 0.2)
	c.direction = Vector3.UP
	c.spread = 70.0
	c.initial_velocity_min = 0.6
	c.initial_velocity_max = 3.0
	c.gravity = Vector3(0, 1.4, 0)
	c.damping_min = 0.8
	c.damping_max = 2.0
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.2
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1))
	ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	var fa := Gradient.new()
	fa.set_color(0, Color(1.0, 0.80, 0.35, 1.0))
	fa.set_color(1, Color(0.55, 0.08, 0.02, 0.0))
	fa.add_point(0.45, Color(1.0, 0.38, 0.06, 0.9))
	c.color_ramp = fa
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	var k := SphereMesh.new()
	k.radius = 0.012
	k.height = 0.024
	k.radial_segments = 6
	k.rings = 3
	k.material = m
	c.mesh = k
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wo.add_child(c)
	c.global_position = p
	c.emitting = true
	c.finished.connect(c.queue_free)
	return c

## Form der Fetzen als kleines Bild: "blatt" (Bluetenblatt mit Spitze und heller Mitte) oder "seide" (gerissener Stoff mit Falten)
static func _form_bild(form: String) -> ImageTexture:
	if _bilder.has(form):
		return _bilder[form]
	var bw := 32
	var bh := 48
	var img := Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	for y in bh:
		for x in bw:
			var fx := (x + 0.5) / bw * 2.0 - 1.0 # -1..1 quer
			var fy := (y + 0.5) / bh # 0 oben .. 1 unten
			var a := 0.0
			var hell := 1.0
			if form == "blatt":
				# Blatt: unten schmal (Ansatz), oben breit und rund, kleine Kerbe an der Spitze
				var breit := 0.92 * pow(sin(PI * clampf(1.0 - fy, 0.0, 1.0)), 0.55) * (0.55 + 0.45 * (1.0 - fy))
				var kerbe := 0.10 * exp(-fx * fx * 40.0) * smoothstep(0.25, 0.0, fy)
				a = clampf((breit - absf(fx)) * 9.0, 0.0, 1.0) * clampf((fy - 0.04 - kerbe) * 20.0, 0.0, 1.0)
				hell = 0.78 + 0.22 * exp(-fx * fx * 30.0) # helle Mittelrippe
			else:
				# Seide: unregelmaessig gerissene Kanten, schraeg, mit hellen Faltenbaendern
				var rand_q := 0.78 + 0.12 * sin(fy * 23.0 + 1.3) + 0.08 * sin(fy * 51.0)
				var rand_l := 0.08 + 0.06 * sin(fx * 19.0 + 0.4) + 0.05 * sin(fx * 43.0 + 2.0)
				a = clampf((rand_q - absf(fx + (fy - 0.5) * 0.35)) * 10.0, 0.0, 1.0) * clampf((fy - rand_l) * 14.0, 0.0, 1.0) * clampf((1.0 - rand_l * 0.8 - fy) * 14.0, 0.0, 1.0)
				hell = 0.75 + 0.25 * pow(0.5 + 0.5 * sin((fx * 0.6 + fy) * 13.0), 3.0)
			img.set_pixel(x, y, Color(hell, hell, hell, a))
	var tex := ImageTexture.create_from_image(img)
	_bilder[form] = tex
	return tex

## Vorwaermen (vorwaermen.gd): Teilchen, die erst beim Zerspringen entstehen, einmal im Lager anlegen
func vorwaermen(wo: Node, p: Vector3) -> void:
	for f: String in ["seide", "blatt"]:
		fetzen(wo, p, Color(1, 1, 1), f, 4)
	glut(wo, p, 4)