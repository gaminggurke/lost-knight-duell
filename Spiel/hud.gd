extends CanvasLayer
## Anzeige: Lebensleiste, Schild, Faehigkeiten, Meldungen.

var spielerin: Node3D
var flaeche: Control
var meldung: Label
var unter: Label
var schaden: ColorRect
var schaden_mat: ShaderMaterial
var puls := 0.0
var schrift: Font
var tw: Tween
var blende: ColorRect

const ORBS := preload("res://orbs.gd")
var gegner: Node = null # Uebungspuppe bzw. spaeter der andere Spieler: Leiste rechts
var sync: Node = null # Online-Duell (sync.gd): Rundenstand oben in der Mitte
var gegner_name := "" # Online: Name der Gegnerin ueber ihrer Leiste
var ping := -1 # Online: Ping in ms (klein oben rechts), -1 = unbekannt
var gegnerinnen: Array = [] # Online mit mehr als zwei: alle anderen (kleine Leisten rechts)
var zuschauen_text := "" # Online: eigene Figur besiegt, wem man gerade zuschaut
var _kills: Array = [] # [Text, Restzeit, eigener Kill]

func _ready() -> void:
	schrift = ThemeDB.fallback_font
	schaden = ColorRect.new()
	schaden.set_anchors_preset(Control.PRESET_FULL_RECT)
	schaden.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float s = 0.0; void fragment(){ float r = length((UV-0.5)*vec2(1.25,1.15)); COLOR = vec4(0.55,0.0,0.02, smoothstep(0.28,0.85,r)*s); }"
	schaden_mat = ShaderMaterial.new()
	schaden_mat.shader = sh
	schaden.material = schaden_mat
	add_child(schaden)
	blende = ColorRect.new()
	blende.set_anchors_preset(Control.PRESET_FULL_RECT)
	blende.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blende.color = Color(1.0, 0.95, 0.84, 0.0)
	add_child(blende)
	flaeche = Control.new()
	flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flaeche.draw.connect(_malen)
	add_child(flaeche)
	meldung = _text(64, 0.30)
	unter = _text(26, 0.40)

func _text(groesse: int, hoehe: float) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.anchor_top = hoehe
	l.anchor_bottom = hoehe
	l.offset_bottom = 90
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", groesse)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 12)
	l.modulate.a = 0.0
	add_child(l)
	return l

func melden(gross: String, klein := "", bleibt := false) -> void:
	if tw:
		tw.kill()
	meldung.text = gross
	unter.text = klein
	tw = create_tween()
	for l in [meldung, unter]:
		tw.parallel().tween_property(l, "modulate:a", 1.0, 0.25)
	if not bleibt:
		tw.tween_interval(1.9)
		tw.tween_property(meldung, "modulate:a", 0.0, 0.6)
		tw.parallel().tween_property(unter, "modulate:a", 0.0, 0.6)

## Kurze Zeile oben rechts: wer wen besiegt hat (online)
func kill_melden(t: String, eigen := false) -> void:
	_kills.append([t, 5.0, eigen])
	if _kills.size() > 5:
		_kills.pop_front()

func ausblenden() -> void:
	if tw:
		tw.kill()
	meldung.modulate.a = 0.0
	unter.modulate.a = 0.0

func _process(delta: float) -> void:
	puls = maxf(0.0, puls - delta * 1.6)
	for k in _kills:
		k[1] -= delta
	_kills = _kills.filter(func(k: Array) -> bool: return k[1] > 0.0)
	var arg := 0.35 if spielerin.leben <= spielerin.MAX_LEBEN / 5 else 0.0
	schaden_mat.set_shader_parameter("s", maxf(puls * 0.6, arg))
	spielerin.ult_blitz = maxf(0.0, spielerin.ult_blitz - delta * 3.2)
	blende.color.a = pow(spielerin.ult_blitz, 1.5)
	flaeche.queue_redraw()

func _herz(m: Vector2, g: float, farbe: Color) -> void:
	var p := PackedVector2Array()
	for i in 36:
		var t := TAU * i / 36.0
		p.append(m + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * g / 16.0)
	flaeche.draw_colored_polygon(p, farbe)
	p.append(p[0])
	flaeche.draw_polyline(p, Color(0.06, 0.0, 0.01, 0.9), 2.5, true)

func _schreib(p: Vector2, t: String, g: int, f := Color.WHITE, breit := -1.0, aus := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	flaeche.draw_string_outline(schrift, p, t, aus, breit, g, 6, Color(0, 0, 0, 0.85))
	flaeche.draw_string(schrift, p, t, aus, breit, g, f)

func _malen() -> void:
	var b := flaeche.size
	_leiste(Vector2(40, 74), spielerin.FIGUREN[spielerin.art].name, float(spielerin.leben) / spielerin.MAX_LEBEN, false)
	var viele: bool = sync != null and sync.aktiv and sync.anzahl() > 2
	if viele:
		_leisten_klein(b)
	elif is_instance_valid(gegner):
		var gn: String = gegner.FIGUREN[gegner.art].name
		if sync and sync.aktiv:
			# Online duerfen beide dieselbe Figur spielen: die Leiste traegt darum auch den Namen
			gn = "%s (%s)" % [gegner_name if gegner_name != "" else "Gegnerin", gn]
		_leiste(Vector2(b.x - 560, 74), gn, float(gegner.leben) / gegner.MAX_LEBEN, true)
	if sync and sync.aktiv:
		if viele:
			_runden_viele(b)
		else:
			_runden(b)
		_kills_malen(b)
		if zuschauen_text != "":
			_schreib(Vector2(0, b.y - 128.0), zuschauen_text, 26, Color(0.9, 0.92, 1.0), b.x, HORIZONTAL_ALIGNMENT_CENTER)
	# Unsichtbar: leichter violetter Schleier am Bildrand
	if spielerin.tarn > 0.0:
		for i in 6:
			flaeche.draw_rect(Rect2(Vector2.ZERO, b).grow(-i * 14.0), Color(0.45, 0.15, 0.75, 0.05 * spielerin.tarn), false, 14.0)
	var mit_x: bool = spielerin.FIGUREN[spielerin.art].has("x")
	var y := b.y - 96.0
	var x := b.x * 0.5 - (202.0 if mit_x else 160.0)
	if mit_x:
		_x_feld(Vector2(x + 336, y))
	_fluegel_feld(Vector2(x, y))
	x += 84.0
	if spielerin.bogen:
		_ziel_feld(Vector2(x, y))
	else:
		var schild: float = spielerin.block_pause / spielerin.BLOCK_ABKLINGZEIT
		_feld(Vector2(x, y), "Rechtsklick", "Schild", schild, spielerin.blockt)
	_spezial_feld(Vector2(x + 84, y))
	_ult_feld(Vector2(x + 168, y))
	if spielerin.bogen and spielerin.lebt() and not spielerin.im_finisher:
		var bu: Node = spielerin.bogen_ult
		if bu and bu.laeuft and bu.schuss_zeit < 0.0:
			_goldring(b, bu)
		else:
			_fadenkreuz(b)

## Bogenschuetzinnen: Fadenkreuz in der Bildmitte. Beim Spannen ruecken die Striche zusammen und ein Ring fuellt sich.
## Trefferzeichen: weiss bei einem Koerpertreffer, golden bei einem Kopftreffer.
func _fadenkreuz(b: Vector2) -> void:
	var bg: Node = spielerin.bogen
	var m := (b * 0.5).round()
	var k: float = bg.spann
	var f := Color(1, 1, 1, 0.85)
	if bg.x_pfeil == "eis":
		f = Color(0.62, 0.90, 1.0, 0.95)
	elif bg.x_pfeil == "feuer":
		f = Color(1.0, 0.58, 0.25, 0.95)
	var r := lerpf(15.0, 6.0, k) * (0.8 if bg.zielt else 1.0)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		flaeche.draw_line(m + d * r, m + d * (r + 7.0), Color(0, 0, 0, 0.45), 3.5)
		flaeche.draw_line(m + d * r, m + d * (r + 7.0), f, 1.6)
	flaeche.draw_circle(m, 2.2, Color(0, 0, 0, 0.45))
	flaeche.draw_circle(m, 1.4, f)
	if k > 0.0:
		flaeche.draw_arc(m, r + 11.0, -PI * 0.5, -PI * 0.5 + TAU * k, 40, Color(f, 0.30 + 0.55 * k), 2.0 if k < 1.0 else 2.8, true)
	var seit: float = Time.get_ticks_msec() * 0.001 - bg.treffer_zeit
	if seit < 0.35:
		var a := 1.0 - seit / 0.35
		var tf := Color(1.0, 0.80, 0.28, a) if bg.treffer_kopf else Color(1, 1, 1, a)
		var g := 8.0 + 6.0 * (1.0 - a)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			flaeche.draw_line(m + d * g, m + d * (g + 9.0), Color(0, 0, 0, a * 0.5), 4.5)
			flaeche.draw_line(m + d * g, m + d * (g + 9.0), tf, 2.6 if bg.treffer_kopf else 1.8)

## Goldpfeil (Q der Bogenschuetzinnen, bogen_ult.gd): erst fuellt sich ein goldener Kreis, solange der Staub in den
## Pfeil stroemt. Beim Zielen: vier Ringstuecke drehen sich, bis sie auf die Gegnerin einrasten (dann folgen sie ihr).
## Aussen ein duenner Bogen: so lange, bis der Pfeil von selbst losgeht.
func _goldring(b: Vector2, u: Node) -> void:
	var t: float = spielerin.ult_zeit
	var m := (b * 0.5).round()
	var gold := Color(1.0, 0.80, 0.32)
	var schatten := Color(0, 0, 0, 0.45)
	if t < u.STAUB:
		flaeche.draw_circle(m, 2.2, schatten)
		flaeche.draw_circle(m, 1.4, gold)
		return
	if t < u.ZIELEN:
		if spielerin.ult_seite > 0.3:
			return # Kamera seitlich beim Aufladen: der Ring laege mitten auf ihr
		var k := clampf((t - u.STAUB) / (u.STAUB_ENDE - u.STAUB), 0.0, 1.0)
		flaeche.draw_arc(m, 34.0, 0.0, TAU, 56, Color(gold, 0.18), 2.5, true)
		flaeche.draw_arc(m, 34.0, -PI * 0.5, -PI * 0.5 + TAU * k, 56, schatten, 6.0, true)
		flaeche.draw_arc(m, 34.0, -PI * 0.5, -PI * 0.5 + TAU * k, 56, gold, 3.2, true)
		flaeche.draw_circle(m, 2.2, schatten)
		flaeche.draw_circle(m, 1.6, gold)
		return
	var e: float = u.einrasten
	var p := m
	var z: Node3D = u.ziel
	if is_instance_valid(z) and spielerin.kamera:
		var w: Vector3 = z.global_position + Vector3.UP * 1.15
		if not spielerin.kamera.is_position_behind(w):
			p = m.lerp(spielerin.kamera.unproject_position(w), e)
	var r := lerpf(38.0, 25.0, e)
	var dreh := Time.get_ticks_msec() * 0.001 * 2.2 * (1.0 - e)
	for i in 4:
		var a0 := dreh + i * PI * 0.5 + 0.22
		flaeche.draw_arc(p, r, a0, a0 + PI * 0.5 - 0.44, 14, schatten, 6.5, true)
		flaeche.draw_arc(p, r, a0, a0 + PI * 0.5 - 0.44, 14, gold, 3.4, true)
	if e > 0.05:
		# eingerastet: Leuchten und vier Spitzen nach innen
		flaeche.draw_arc(p, r + 6.0, 0.0, TAU, 56, Color(gold, 0.25 * e), 8.0, true)
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			flaeche.draw_line(p + d * (r + 3.0), p + d * (r - 10.0 * e), schatten, 5.0)
			flaeche.draw_line(p + d * (r + 3.0), p + d * (r - 10.0 * e), Color(gold, e), 2.8)
	flaeche.draw_circle(m, 2.2, schatten)
	flaeche.draw_circle(m, 1.5, gold)
	var rest := clampf((u.AUTO - t) / (u.AUTO - u.ZIELEN), 0.0, 1.0)
	flaeche.draw_arc(m, 50.0, -PI * 0.5, -PI * 0.5 + TAU * rest, 56, schatten, 4.0, true)
	flaeche.draw_arc(m, 50.0, -PI * 0.5, -PI * 0.5 + TAU * rest, 56, Color(gold, 0.6), 2.0, true)
	if t < u.ZIELEN + 1.2:
		var a := 1.0 - clampf((t - u.ZIELEN - 0.8) / 0.4, 0.0, 1.0)
		_schreib(m + Vector2(-90, 62), "Linksklick: Schuss", 17, Color(1.0, 0.88, 0.55, a), 180, HORIZONTAL_ALIGNMENT_CENTER)

## Bogenschuetzinnen: Rechtsklick = zielen (Zielfernrohr-Symbol, hell solange sie zielt)
func _ziel_feld(p: Vector2) -> void:
	var r := Rect2(p, Vector2(68, 60))
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	if spielerin.bogen.zielt:
		flaeche.draw_rect(r, Color(0.95, 0.78, 0.35, 0.35))
	var m := p + Vector2(34, 29)
	var f := Color(0.93, 0.90, 0.82)
	flaeche.draw_arc(m, 15.0, 0.0, TAU, 32, f, 2.5, true)
	flaeche.draw_arc(m, 5.0, 0.0, TAU, 16, f, 2.0, true)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		flaeche.draw_line(m + d * 8.0, m + d * 21.0, f, 2.0)
	flaeche.draw_rect(r, Color(0.85, 0.70, 0.35, 0.9), false, 2.0)
	_schreib(p + Vector2(-10, 78), "Rechtsklick", 13, Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)

## Online-Duell: Rundenstand oben in der Mitte (eigene Punkte links), darunter Siegpunkte (Best of 5), Ping oben rechts
func _runden(b: Vector2) -> void:
	var p: Array = sync.meine_punkte()
	var m := Vector2(b.x * 0.5, 0)
	flaeche.draw_rect(Rect2(m + Vector2(-92, 50), Vector2(184, 62)), Color(0.03, 0.03, 0.05, 0.6))
	flaeche.draw_rect(Rect2(m + Vector2(-92, 50), Vector2(184, 62)), Color(0.85, 0.70, 0.35, 0.8), false, 2.0)
	_schreib(m + Vector2(-92, 96), "%d : %d" % [p[0], p[1]], 40, Color(1.0, 0.92, 0.72), 184, HORIZONTAL_ALIGNMENT_CENTER)
	_schreib(m + Vector2(-92, 44), "Runde %d" % maxi(1, sync.runde), 16, Color(0.9, 0.88, 0.82), 184, HORIZONTAL_ALIGNMENT_CENTER)
	for s in 2:
		for i in sync.SIEGE:
			var q := m + Vector2((-70.0 + i * 14.0) if s == 0 else (42.0 + i * 14.0), 124)
			if i < p[s]:
				flaeche.draw_circle(q, 5.0, Color(1.0, 0.78, 0.32))
			else:
				flaeche.draw_arc(q, 4.5, 0.0, TAU, 14, Color(0.8, 0.78, 0.72, 0.8), 1.5, true)
	if ping >= 0:
		_schreib(Vector2(b.x - 160, 30), "Ping %d ms" % ping, 15, Color(0.75, 1.0, 0.75) if ping < 80 else (Color(1.0, 0.9, 0.5) if ping < 160 else Color(1.0, 0.55, 0.5)), 140, HORIZONTAL_ALIGNMENT_RIGHT)

## Online mit mehr als zwei: kleine Leisten der anderen rechts oben untereinander (Name, Figur, Kills)
func _leisten_klein(b: Vector2) -> void:
	var y := 64.0
	for g in gegnerinnen:
		if not is_instance_valid(g):
			continue
		var p: int = sync.peer_von(g)
		var k: float = float(g.leben) / g.MAX_LEBEN
		var x := b.x - 360.0
		var kz := int(sync.kills.get(p, 0))
		var t := "%s (%s)  –  %d %s" % [sync.name_von(p), g.FIGUREN[g.art].name, kz, "Kill" if kz == 1 else "Kills"]
		_schreib(Vector2(x, y + 2), t, 16, Color(0.95, 0.93, 0.88) if g.lebt() else Color(0.6, 0.6, 0.6), 320, HORIZONTAL_ALIGNMENT_RIGHT)
		var r := Rect2(Vector2(x, y + 8), Vector2(320, 14))
		flaeche.draw_rect(r.grow(2.0), Color(0.03, 0.03, 0.05, 0.75))
		if k > 0.0:
			flaeche.draw_rect(Rect2(r.position + Vector2(320 * (1.0 - k), 0), Vector2(320 * k, 14)), Color(0.80, 0.07, 0.10))
		flaeche.draw_rect(r.grow(2.0), Color(0.85, 0.70, 0.35, 0.9), false, 1.5)
		y += 46.0

## Online mit mehr als zwei: Runde, eigene Rundensiege und Kills oben in der Mitte
func _runden_viele(b: Vector2) -> void:
	var m := Vector2(b.x * 0.5, 0)
	flaeche.draw_rect(Rect2(m + Vector2(-110, 50), Vector2(220, 66)), Color(0.03, 0.03, 0.05, 0.6))
	flaeche.draw_rect(Rect2(m + Vector2(-110, 50), Vector2(220, 66)), Color(0.85, 0.70, 0.35, 0.8), false, 2.0)
	_schreib(m + Vector2(-110, 44), "Runde %d  –  Jede gegen jede" % maxi(1, sync.runde), 16, Color(0.9, 0.88, 0.82), 220, HORIZONTAL_ALIGNMENT_CENTER)
	var ik := int(sync.kills.get(sync.ich, 0))
	_schreib(m + Vector2(-110, 92), "%d %s" % [ik, "Kill" if ik == 1 else "Kills"], 34, Color(1.0, 0.92, 0.72), 220, HORIZONTAL_ALIGNMENT_CENTER)
	var w: int = int(sync.siege.get(sync.ich, 0))
	for i in sync.SIEGE:
		var q := m + Vector2(-14.0 * (sync.SIEGE - 1) * 0.5 + i * 14.0, 128)
		if i < w:
			flaeche.draw_circle(q, 5.0, Color(1.0, 0.78, 0.32))
		else:
			flaeche.draw_arc(q, 4.5, 0.0, TAU, 14, Color(0.8, 0.78, 0.72, 0.8), 1.5, true)
	if ping >= 0:
		_schreib(Vector2(b.x - 160, 30), "Ping %d ms" % ping, 15, Color(0.75, 1.0, 0.75) if ping < 80 else (Color(1.0, 0.9, 0.5) if ping < 160 else Color(1.0, 0.55, 0.5)), 140, HORIZONTAL_ALIGNMENT_RIGHT)

## Wer wen besiegt hat: unter der Rundenanzeige, verblasst nach 5 s
func _kills_malen(b: Vector2) -> void:
	var y := 160.0
	for k in _kills:
		var a := clampf(k[1], 0.0, 1.0)
		_schreib(Vector2(0, y), k[0], 20, Color(1.0, 0.85, 0.45, a) if k[2] else Color(0.95, 0.93, 0.88, a), b.x, HORIZONTAL_ALIGNMENT_CENTER)
		y += 26.0

## Lebensleiste: rot gefuellt, der gerade verlorene Teil leuchtet kurz hell nach
var nachlauf := {}
func _leiste(p: Vector2, name_: String, k: float, rechts: bool) -> void:
	var breite := 520.0
	var alt: float = nachlauf.get(name_, k)
	alt = k if k > alt else move_toward(alt, k, get_process_delta_time() * 0.45)
	nachlauf[name_] = alt
	var r := Rect2(p, Vector2(breite, 26))
	flaeche.draw_rect(r.grow(3.0), Color(0.03, 0.03, 0.05, 0.75))
	var voll := func(w: float) -> Rect2: return Rect2(p + Vector2(breite * (1.0 - w) if rechts else 0.0, 0), Vector2(breite * w, 26))
	flaeche.draw_rect(voll.call(alt), Color(1.0, 0.85, 0.6, 0.85))
	flaeche.draw_rect(voll.call(k), Color(0.80, 0.07, 0.10).lerp(Color(0.95, 0.25, 0.12), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)) if k <= 0.2 else Color(0.80, 0.07, 0.10))
	flaeche.draw_rect(voll.call(k * 0.999).grow_side(SIDE_BOTTOM, -17), Color(1, 1, 1, 0.16))
	flaeche.draw_rect(r.grow(3.0), Color(0.85, 0.70, 0.35, 0.95), false, 2.0)
	_schreib(p + Vector2(0, -8), name_, 20, Color(0.95, 0.88, 0.7), breite, HORIZONTAL_ALIGNMENT_RIGHT if rechts else HORIZONTAL_ALIGNMENT_LEFT)
	_schreib(p + Vector2(0, 20), "%d" % roundi(k * spielerin.MAX_LEBEN), 18, Color.WHITE, breite - 8, HORIZONTAL_ALIGNMENT_LEFT if rechts else HORIZONTAL_ALIGNMENT_RIGHT)

## Fluegel: gruen-goldener Fuellstand = Flugzeit, rot mit Zahl = Ruhezeit
func _fluegel_feld(p: Vector2) -> void:
	var r := Rect2(p, Vector2(68, 60))
	var ruhe: float = spielerin.flug_ruhe
	var voll: float = spielerin.flug_rest / spielerin.FLUGZEIT
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	var f := Color(0.95, 0.95, 1.0)
	if ruhe > 0.0:
		var k: float = 1.0 - ruhe / spielerin.FLUG_RUHE
		flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 * (1.0 - k)), Vector2(68, 60.0 * k)), Color(0.6, 0.1, 0.1, 0.45))
		f = Color(0.45, 0.45, 0.5)
	else:
		var warn: bool = spielerin.flug_rest < 3.0 and spielerin.fliegt and fmod(Time.get_ticks_msec() * 0.001, 0.4) < 0.2
		flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 * (1.0 - voll)), Vector2(68, 60.0 * voll)), Color(1.0, 0.3, 0.15, 0.7) if warn else Color(0.35, 0.62, 0.95, 0.45))
	# Eis- oder Feuerpfeil: Fluegel bzw. Umhang fehlen, bis die Kleidung nachgewachsen ist
	var gesperrt: bool = spielerin.flug_gesperrt()
	if gesperrt:
		var feuer: bool = spielerin.zustand_fx.brennt()
		flaeche.draw_rect(r, Color(1.0, 0.35, 0.08, 0.40) if feuer else Color(0.45, 0.78, 1.0, 0.40))
		f = Color(0.45, 0.45, 0.5)
	if spielerin.bogen:
		# Bogenschuetzinnen fliegen mit Gewand und Baendern: ein wehendes Band
		var t := Time.get_ticks_msec() * 0.001 * (3.0 if spielerin.fliegt else 0.8)
		var oben := PackedVector2Array()
		var unten := PackedVector2Array()
		for i in 13:
			var u := i / 12.0
			var q := p + Vector2(8.0 + u * 52.0, 30.0 + sin(u * 5.5 + t) * 7.0 * u)
			oben.append(q + Vector2(0, -4.5 + 1.5 * u))
			unten.append(q + Vector2(0, 4.5 - 1.5 * u))
		unten.reverse()
		flaeche.draw_colored_polygon(oben + unten, f)
	else:
		for s in [-1.0, 1.0]:
			var m := p + Vector2(34, 36)
			flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(3 * s, 4), m + Vector2(8 * s, -10), m + Vector2(20 * s, -19), m + Vector2(29 * s, -17),
				m + Vector2(25 * s, -6), m + Vector2(20 * s, 3), m + Vector2(13 * s, 10)]), f)
	if gesperrt:
		flaeche.draw_line(p + Vector2(12, 50), p + Vector2(56, 10), Color(1.0, 0.92, 0.88, 0.95), 3.0, true)
	if ruhe > 0.0:
		_schreib(p + Vector2(0, 41), "%d" % ceili(ruhe), 28, Color(1.0, 0.75, 0.7), 68, HORIZONTAL_ALIGNMENT_CENTER)
	elif spielerin.fliegt:
		_schreib(p + Vector2(0, -8), "%.1f" % spielerin.flug_rest, 20, Color(1.0, 0.4, 0.3) if spielerin.flug_rest < 3.0 else Color.WHITE, 68, HORIZONTAL_ALIGNMENT_CENTER)
	flaeche.draw_rect(r, Color(0.85, 0.70, 0.35, 0.9), false, 2.0)
	_schreib(p + Vector2(-10, 78), "Leertaste", 13, Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)

## Ult: fuellt sich mit jedem Orb der eigenen Farbe, strahlt wenn sie bereit ist
func _ult_feld(p: Vector2) -> void:
	var r := Rect2(p, Vector2(68, 60))
	var k: float = float(spielerin.ult_ladung) / spielerin.ULT_ORBS
	var an: bool = spielerin.ult_zeit > 0.0
	var bereit := k >= 1.0
	var t := Time.get_ticks_msec() * 0.001
	var m := p + Vector2(34, 30)
	if bereit:
		for i in 4:
			flaeche.draw_rect(r.grow(3.0 + i * 3.0 + 2.0 * sin(t * 5.0)), Color(1.0, 0.72, 0.25, 0.16 - i * 0.035))
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 * (1.0 - k)), Vector2(68, 60.0 * k)), Color(1.0, 0.66, 0.18, 0.42 + (0.18 * sin(t * 5.0) if bereit else 0.0)))
	if an:
		flaeche.draw_rect(r, Color(1.0, 0.85, 0.5, 0.5))
	var f := Color(1.0, 0.95, 0.80) if bereit or an else Color(0.50, 0.50, 0.55)
	if spielerin.bogen:
		# Bogenschuetzinnen: ein grosser goldener Pfeil (Goldpfeil)
		var o := m + Vector2(0, 2.0 + (2.5 * sin(t * 6.0) if bereit else 0.0))
		if bereit or an:
			flaeche.draw_circle(o + Vector2(0, -16), 9.0, Color(1.0, 0.78, 0.30, 0.25))
		flaeche.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -26), o + Vector2(-7, -12), o + Vector2(-2, -13), o + Vector2(-2, 14), o + Vector2(2, 14), o + Vector2(2, -13), o + Vector2(7, -12)]), f)
		for sx: float in [-1.0, 1.0]:
			flaeche.draw_colored_polygon(PackedVector2Array([o + Vector2(0, 8), o + Vector2(7.0 * sx, 17), o + Vector2(7.0 * sx, 21), o + Vector2(0, 14)]), f)
	# Drei Lichtpfeile ueber einem Kreis
	for s in ([] if spielerin.bogen else [-1.0, 0.0, 1.0]):
		var o := m + Vector2(17.0 * s, -4.0 + 5.0 * absf(s) + (3.0 * sin(t * 6.0 + s) if bereit else 0.0))
		flaeche.draw_colored_polygon(PackedVector2Array([o + Vector2(0, 16), o + Vector2(-5, 5), o + Vector2(-1.5, 6), o + Vector2(0, -20), o + Vector2(1.5, 6), o + Vector2(5, 5)]), f)
	flaeche.draw_set_transform(m + Vector2(0, 20), 0.0, Vector2(1.0, 0.28))
	flaeche.draw_arc(Vector2.ZERO, 27.0, 0.0, TAU, 40, f, 2.5, true)
	flaeche.draw_set_transform(Vector2.ZERO)
	if not bereit and not an:
		# ein Punkt je Orb, gefuellt in der eigenen Farbe
		var oc: Color = ORBS.FARBEN[spielerin.orb_farbe()]
		for i in spielerin.ULT_ORBS:
			var q := p + Vector2(10 + i * 12, 52)
			if i < spielerin.ult_ladung:
				flaeche.draw_circle(q, 6.0, Color(oc, 0.35))
				flaeche.draw_circle(q, 4.0, oc.lightened(0.3))
			else:
				flaeche.draw_arc(q, 4.0, 0.0, TAU, 16, Color(0.7, 0.7, 0.75, 0.8), 1.5, true)
	flaeche.draw_rect(r, Color(1.0, 0.80, 0.38, 1.0), false, 3.0 if bereit else 2.0)
	_schreib(p + Vector2(-10, 78), "Q", 13, Color(1.0, 0.85, 0.5) if bereit else Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)

## Besondere Attacke: Schwert mit Spirale, leuchtet wenn bereit
func _spezial_feld(p: Vector2) -> void:
	var r := Rect2(p, Vector2(68, 60))
	var s: float = spielerin.spezial_pause / spielerin.SPEZIAL_ABKLINGZEIT
	var bereit := s <= 0.0
	var t := Time.get_ticks_msec() * 0.001
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	if bereit:
		flaeche.draw_rect(r, Color(1.0, 0.7, 0.25, 0.16 + 0.10 * sin(t * 4.0)))
	var f := Color(0.96, 0.94, 0.88) if bereit else Color(0.45, 0.45, 0.48)
	var g := Color(1.0, 0.76, 0.32) if bereit else Color(0.4, 0.36, 0.28)
	var m := p + Vector2(34, 30)
	if spielerin.bogen:
		# Dash: Pfeil mit Tempostrichen, darunter ein Punkt je Dash, der noch geht
		var rest: int = spielerin.dash_rest()
		var df := Color(0.96, 0.94, 0.88) if rest > 0 else Color(0.45, 0.45, 0.48)
		var q := m + Vector2(6, -8)
		flaeche.draw_colored_polygon(PackedVector2Array([q + Vector2(15, 0), q + Vector2(2, -11), q + Vector2(2, -4), q + Vector2(-11, -4), q + Vector2(-11, 4), q + Vector2(2, 4), q + Vector2(2, 11)]), df)
		for i in 3:
			flaeche.draw_line(q + Vector2(-28, -8 + i * 8), q + Vector2(-16, -8 + i * 8), Color(df, 0.8), 2.0)
		for i in spielerin.DASH_FOLGE:
			var o := p + Vector2(22 + i * 12, 46)
			if i < rest:
				flaeche.draw_circle(o, 4.5, Color(1.0, 0.85, 0.5))
			else:
				flaeche.draw_arc(o, 4.0, 0.0, TAU, 14, Color(0.7, 0.7, 0.75, 0.8), 1.5, true)
	else:
		flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -26), m + Vector2(4, -19), m + Vector2(4, 9), m + Vector2(-4, 9), m + Vector2(-4, -19)]), f)
		flaeche.draw_line(m + Vector2(-10, 10), m + Vector2(10, 10), g, 4.0)
		flaeche.draw_line(m + Vector2(0, 10), m + Vector2(0, 23), g, 4.0)
		var l := PackedVector2Array()
		for i in 40:
			var k := i / 39.0
			l.append(m + Vector2(sin(k * 15.0 + (t * 5.0 if bereit else 0.0)) * lerpf(15.0, 6.0, k), lerpf(8.0, -26.0, k)))
		flaeche.draw_polyline(l, Color(g, 0.9), 2.0, true)
	if not bereit:
		flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 * (1.0 - s)), Vector2(68, 60.0 * s)), Color(0.6, 0.1, 0.1, 0.45))
		_schreib(p + Vector2(0, 41), "%d" % ceili(spielerin.spezial_pause), 28, Color(1.0, 0.75, 0.7), 68, HORIZONTAL_ALIGNMENT_CENTER)
	flaeche.draw_rect(r, Color(0.95, 0.76, 0.35, 1.0), false, 2.0)
	_schreib(p + Vector2(-10, 78), "E", 13, Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)

## Taste X: Daemonenkoenigin Auge (durchgestrichen, wenn unsichtbar), Ritterin goldene Stacheln (Power-up).
## Keine Abklingzeit: fuellt sich von unten in der Figurfarbe mit Hieb-Schaden am Gegner, leuchtet pulsierend wenn voll
func _x_feld(p: Vector2) -> void:
	var r := Rect2(p, Vector2(68, 60))
	var xa: String = spielerin.FIGUREN[spielerin.art].get("x", "")
	var power: bool = xa == "power"
	var pfeil_x: bool = xa == "eis" or xa == "feuer" # Bogenschuetzinnen: Eis- bzw. Feuerpfeil liegt auf
	var an: bool = spielerin.unsichtbar_zeit > 0.0 or spielerin.power_zeit > 0.0 or (pfeil_x and spielerin.bogen and spielerin.bogen.x_pfeil != "")
	var k: float = clampf(float(spielerin.x_ladung) / spielerin.X_LADUNG, 0.0, 1.0)
	var voll := k >= 1.0 and not an
	var t := Time.get_ticks_msec() * 0.001
	var m := p + Vector2(34, 26)
	var tn := Color(1.0, 0.68, 0.22) if power else Color(0.62, 0.26, 1.0)
	var rand := Color(0.95, 0.76, 0.35) if power else Color(0.75, 0.55, 0.95)
	if xa == "eis":
		tn = Color(0.42, 0.80, 1.0)
		rand = Color(0.62, 0.85, 1.0)
	elif xa == "feuer":
		tn = Color(1.0, 0.38, 0.10)
		rand = Color(1.0, 0.60, 0.32)
	if voll:
		for i in 4:
			flaeche.draw_rect(r.grow(3.0 + i * 3.0 + 2.0 * sin(t * 5.0)), Color(tn, 0.17 - i * 0.037))
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	if an:
		flaeche.draw_rect(r, Color(tn, 0.35 + 0.1 * sin(t * 6.0)))
	else:
		# Fuellung von unten, oben eine helle Kante
		var h := 60.0 * k
		flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 - h), Vector2(68, h)), Color(tn, 0.40 + (0.18 * sin(t * 5.0) if voll else 0.0)))
		if k > 0.0 and k < 1.0:
			flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 - h), Vector2(68, 2)), Color(tn.lightened(0.5), 0.9))
	var hell := voll or an
	if xa == "eis":
		# Schneeflocke
		var g := Color(0.88, 0.97, 1.0) if hell else Color(0.62, 0.70, 0.78)
		for i in 6:
			var w := TAU * i / 6.0 + (t * 0.8 if an else 0.0)
			var rr := Vector2(cos(w), sin(w))
			flaeche.draw_line(m, m + rr * 19.0, g, 2.4)
			for s_ in [-1.0, 1.0]:
				flaeche.draw_line(m + rr * 11.0, m + rr * 11.0 + rr.rotated(0.8 * s_) * 6.0, g, 1.8)
	elif xa == "feuer":
		# Flamme
		var g := Color(1.0, 0.86, 0.55) if hell else Color(0.72, 0.58, 0.48)
		var z := sin(t * 9.0) * 2.0 if hell else 0.0
		flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(0, 16), m + Vector2(-12, 6), m + Vector2(-10, -6), m + Vector2(-4, 0), m + Vector2(-3, -12),
			m + Vector2(2 + z, -22), m + Vector2(5, -8), m + Vector2(9, -12), m + Vector2(12, 4)]), g)
		flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(0, 14), m + Vector2(-5, 7), m + Vector2(-2, -2), m + Vector2(1, 4), m + Vector2(4, -4), m + Vector2(6, 8)]), Color(tn, 0.9))
	elif power:
		# goldene Stacheln strahlenfoermig
		var g := Color(1.0, 0.86, 0.48) if hell else Color(1.0, 0.82, 0.4).lerp(Color(0.45, 0.45, 0.48), 0.55)
		for i in 8:
			var w := TAU * i / 8.0 + (t * 1.5 if an else (t * 0.6 if voll else 0.0))
			var rr := Vector2(cos(w), sin(w))
			var lg := 20.0 + (2.0 * sin(t * 6.0 + i) if voll else 0.0)
			flaeche.draw_colored_polygon(PackedVector2Array([m + rr * 7.0 + rr.orthogonal() * 3.0, m + rr * lg, m + rr * 7.0 - rr.orthogonal() * 3.0]), g)
		flaeche.draw_circle(m, 6.0, g)
	else:
		var f := Color(0.94, 0.86, 1.0) if hell else Color(0.62, 0.55, 0.70)
		var auge := PackedVector2Array()
		for i in 25:
			var a := PI * i / 24.0
			auge.append(m + Vector2(-cos(a) * 20.0, -sin(a) * 10.0))
		for i in 25:
			var a := PI * i / 24.0
			auge.append(m + Vector2(cos(a) * 20.0, sin(a) * 10.0))
		flaeche.draw_polyline(auge, f, 2.5, true)
		flaeche.draw_circle(m, 5.5, f)
		if an:
			flaeche.draw_line(m + Vector2(-18, 13), m + Vector2(18, -13), Color(1.0, 0.85, 1.0), 3.0)
	if an and pfeil_x:
		_schreib(p + Vector2(0, 56), "Pfeil", 15, Color.WHITE, 68, HORIZONTAL_ALIGNMENT_CENTER)
	elif an:
		_schreib(p + Vector2(0, 56), "%.1f" % (spielerin.power_zeit if power else spielerin.unsichtbar_zeit), 16, Color.WHITE, 68, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_schreib(p + Vector2(0, 56), "%d/%d" % [spielerin.x_ladung, spielerin.X_LADUNG], 14, Color(1.0, 0.95, 0.8) if voll else Color(0.9, 0.9, 0.92), 68, HORIZONTAL_ALIGNMENT_CENTER)
	flaeche.draw_rect(r, rand if not voll else rand.lightened(0.3), false, 3.0 if voll else 2.0)
	_schreib(p + Vector2(-10, 78), "X", 13, rand.lightened(0.3) if voll else Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)
func _feld(p: Vector2, taste: String, name_: String, sperre: float, an: bool, leer := false) -> void:
	var r := Rect2(p, Vector2(68, 60))
	flaeche.draw_rect(r, Color(0.05, 0.06, 0.08, 0.62))
	if an:
		flaeche.draw_rect(r, Color(0.95, 0.78, 0.35, 0.35))
	if not leer:
		# kleines Schild als Symbol
		var m := p + Vector2(34, 27)
		var f := Color(0.93, 0.90, 0.82) if sperre <= 0.0 else Color(0.45, 0.45, 0.48)
		flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(-15, -16), m + Vector2(0, -20), m + Vector2(15, -16), m + Vector2(14, 4), m + Vector2(0, 20), m + Vector2(-14, 4)]), f)
		flaeche.draw_line(m + Vector2(0, -15), m + Vector2(0, 13), Color(0.75, 0.58, 0.2), 3.0)
		flaeche.draw_line(m + Vector2(-10, -4), m + Vector2(10, -4), Color(0.75, 0.58, 0.2), 3.0)
		if sperre > 0.0:
			flaeche.draw_rect(Rect2(p + Vector2(0, 60.0 * (1.0 - sperre)), Vector2(68, 60.0 * sperre)), Color(0.6, 0.1, 0.1, 0.45))
	else:
		_schreib(p + Vector2(0, 40), taste, 28, Color(0.7, 0.7, 0.74), 68, HORIZONTAL_ALIGNMENT_CENTER)
	flaeche.draw_rect(r, Color(0.85, 0.70, 0.35, 0.9 if not leer else 0.35), false, 2.0)
	_schreib(p + Vector2(-10, 78), name_ if leer else taste, 13, Color(0.85, 0.85, 0.85), 88, HORIZONTAL_ALIGNMENT_CENTER)
