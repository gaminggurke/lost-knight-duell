extends CanvasLayer
## Startmenue, Pause und Ende. Laeuft auch weiter, wenn das Spiel pausiert ist.

signal spielen      # neues Spiel
signal hauptmenue
signal figur_wechseln(ziel: String) # "" = naechste Figur
signal gegner_wechseln(ziel: String)
signal karte_wechseln(name: String)

enum {START, SPIEL, PAUSE, ENDE}
const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
const SPIELERIN := preload("res://spielerin.gd")
const KARTEN := preload("res://karten.gd")
const GOLD := Color(0.93, 0.77, 0.42)

var zustand := START
var hud: CanvasLayer
var schrift: FontVariation
var dunkel: ColorRect
var dunkel_mat: ShaderMaterial
var spalte: VBoxContainer
var titel: Label
var zusatz: Label
var knoepfe: VBoxContainer
var hilfe: Label
var regler: VBoxContainer
var tw: Tween
# Online-Duell (netz.gd)
var netz: Node                # Autoload "Netz", null falls nicht vorhanden
var online: VBoxContainer     # Zusatzinhalt der Online-Seiten: Eingabefelder, Code, Status, Figurwahl
var seite := ""               # "online", "direkt", "lobby" oder "" (andere Seite)
var _code_feld: LineEdit
var _ip_feld: LineEdit
var _meldung: Label
var _l_code: Label
var _l_status: Label
var _l_ich: Label
var _l_gegner: Label
var _start_knopf: Button
var _kopier_knopf: Button
var _figur_knoepfe := {}
var _karten_knoepfe := {}
var _l_karte: Label
var _startseite := false
var _auffrischen_ab := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	schrift = FontVariation.new()
	schrift.base_font = load("res://schrift/Cinzel.ttf")
	schrift.variation_opentype = {"wght": 700}
	dunkel = ColorRect.new()
	dunkel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float links = 1.0; // 1 = nur links dunkel (Startmenue), 0 = alles
void fragment() {
	float a = mix(0.62, 0.86 * (1.0 - smoothstep(0.12, 0.62, UV.x)), links);
	COLOR = vec4(0.02, 0.022, 0.035, a);
}"""
	dunkel_mat = ShaderMaterial.new()
	dunkel_mat.shader = sh
	dunkel.material = dunkel_mat
	add_child(dunkel)
	spalte = VBoxContainer.new()
	spalte.add_theme_constant_override("separation", 14)
	add_child(spalte)
	titel = _label(110, GOLD)
	zusatz = _label(24, Color(0.86, 0.86, 0.9))
	knoepfe = VBoxContainer.new()
	knoepfe.add_theme_constant_override("separation", 10)
	spalte.add_child(knoepfe)
	hilfe = _label(20, Color(0.9, 0.9, 0.92))
	hilfe.add_theme_font_override("font", ThemeDB.fallback_font)
	hilfe.text = HILFE_SCHWERT
	hilfe.tab_stops = PackedFloat32Array([220.0])
	_regler_bauen()
	online = VBoxContainer.new()
	online.add_theme_constant_override("separation", 12)
	online.visible = false
	spalte.add_child(online)
	netz = get_node_or_null("/root/Netz")
	if netz:
		netz.geaendert.connect(_lobby_auffrischen)
		netz.fehler.connect(_netz_fehler)
		netz.beitritt.connect(_netz_beitritt)

## Lautstaerke fuer alles, Musik und Effekte
func _regler_bauen() -> void:
	regler = VBoxContainer.new()
	regler.add_theme_constant_override("separation", 12)
	regler.visible = false
	spalte.add_child(regler)
	for n in ["Gesamt", "Musik", "Effekte"]:
		var z := HBoxContainer.new()
		z.add_theme_constant_override("separation", 20)
		regler.add_child(z)
		var l := _label(26, Color(0.95, 0.93, 0.88))
		l.reparent(z)
		l.text = n
		l.custom_minimum_size.x = 150
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(380, 44)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.max_value = 100.0
		s.step = 1.0
		var leer := _kasten(Color(0.05, 0.06, 0.09, 0.9), Color(GOLD, 0.45))
		leer.content_margin_top = 5
		leer.content_margin_bottom = 5
		var voll := _kasten(Color(0.62, 0.46, 0.18), GOLD)
		voll.content_margin_top = 5
		voll.content_margin_bottom = 5
		s.add_theme_stylebox_override("slider", leer)
		s.add_theme_stylebox_override("grabber_area", voll)
		s.add_theme_stylebox_override("grabber_area_highlight", voll)
		z.add_child(s)
		var p := _label(24, GOLD)
		p.reparent(z)
		p.custom_minimum_size.x = 80
		s.value_changed.connect(func(w: float):
			TON.ich.stellen(n, w / 100.0)
			p.text = "%d %%" % int(w))
		s.drag_ended.connect(func(_a):
			TON.ich.sichern()
			if n != "Musik":
				TON.klick("wahl"))
		s.value = TON.ich.laut[n] * 100.0
		p.text = "%d %%" % int(s.value)
	# Grafikqualitaet: vier Knoepfe, der gewaehlte leuchtet
	var gz := HBoxContainer.new()
	gz.add_theme_constant_override("separation", 10)
	regler.add_child(gz)
	var gl := _label(26, Color(0.95, 0.93, 0.88))
	gl.reparent(gz)
	gl.text = "Grafik"
	gl.custom_minimum_size.x = 160
	var gruppe := ButtonGroup.new()
	for i in GRAFIK.NAMEN.size():
		var b := Button.new()
		b.text = GRAFIK.NAMEN[i]
		b.toggle_mode = true
		b.button_group = gruppe
		b.button_pressed = i == GRAFIK.stufe
		b.add_theme_font_override("font", schrift)
		b.add_theme_font_size_override("font_size", 20)
		for art in [["normal", Color(0.05, 0.06, 0.09, 0.8), Color(GOLD, 0.45)], ["hover", Color(0.24, 0.18, 0.08, 0.92), GOLD], ["pressed", Color(0.62, 0.46, 0.18), GOLD], ["hover_pressed", Color(0.62, 0.46, 0.18), GOLD], ["focus", Color(1, 1, 1, 0.04), Color(GOLD, 0.9)]]:
			var k := _kasten(art[1], art[2])
			k.content_margin_left = 14
			k.content_margin_right = 14
			b.add_theme_stylebox_override(art[0], k)
		b.pressed.connect(func():
			TON.klick("wahl")
			GRAFIK.setzen(i))
		gz.add_child(b)
	var q := _label(15, Color(0.70, 0.70, 0.74))
	q.reparent(regler)
	q.add_theme_font_override("font", ThemeDB.fallback_font)
	q.text = "Musik: \"Tempting Secrets\", \"Clash Defiant\", \"Five Armies\" von Kevin MacLeod (incompetech.com),\nLizenz: Creative Commons BY 4.0. Geräusche: CC0, siehe ton/QUELLEN.txt\n3D-Modelle von sketchfab.com (Profil in Klammern), Lizenz CC BY 4.0, für das Spiel verändert:\nRitterin: \"Angel Paladin\" von Sara Yilmaz (sarayilmaz65)\nDämonin: \"Demon Lord Queen - Image to STL - Snapshapy\" von Ines Hart (ineshart)\nFrostschützin: \"Blue-Haired Qilin Archer - Image to 3D\" von Jara Ahmed (jaraahmed), stark verändert\nFlammenschützin: \"Shrine Maiden Archer - Image to 3D - Snapshapy\" von Yara Visser (yaravisser)\nAdler: \"Golden_eagle_rigged_flying\" von iRahulRajput (rt699448).  Schild: \"Schild\" von eucocker (eucocker)\nKarte Whitechapel: \"Whitechapel city\" von munwar3d (munwar3d)"

func _einstellungen_zeigen() -> void:
	var vorher := zustand
	_zeigen("Einstellungen", 64, "", [["Zurück", func():
		TON.ich.sichern()
		if vorher == START: start_zeigen()
		else: pause_zeigen()]])
	regler.visible = true
	spalte.move_child(regler, knoepfe.get_index())
func _label(g: int, f: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", schrift)
	l.add_theme_font_size_override("font_size", g)
	l.add_theme_color_override("font_color", f)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	spalte.add_child(l)
	return l

func _kasten(f: Color, rand: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = f
	s.border_color = rand
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 9
	s.content_margin_bottom = 9
	return s

func _knopf(text: String, tun: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 58)
	b.add_theme_font_override("font", schrift)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_stylebox_override("normal", _kasten(Color(0.05, 0.06, 0.09, 0.8), Color(GOLD, 0.45)))
	b.add_theme_stylebox_override("hover", _kasten(Color(0.24, 0.18, 0.08, 0.92), GOLD))
	b.add_theme_stylebox_override("pressed", _kasten(Color(0.36, 0.27, 0.10, 0.95), GOLD))
	b.add_theme_stylebox_override("focus", _kasten(Color(1, 1, 1, 0.04), Color(GOLD, 0.9)))
	b.add_theme_stylebox_override("disabled", _kasten(Color(0.05, 0.06, 0.09, 0.45), Color(GOLD, 0.15)))
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.7))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.58))
	b.mouse_entered.connect(TON.klick)
	b.pressed.connect(TON.klick.bind("wahl"))
	b.pressed.connect(tun)
	knoepfe.add_child(b)
	return b

func _zeigen(t: String, groesse: int, z: String, liste: Array) -> void:
	Engine.time_scale = 1.0
	for k in knoepfe.get_children():
		knoepfe.remove_child(k)
		k.queue_free()
	titel.text = t
	titel.add_theme_font_size_override("font_size", groesse)
	zusatz.text = z
	zusatz.visible = z != ""
	hilfe.visible = false
	regler.visible = false
	online.visible = false
	seite = ""
	_startseite = false
	knoepfe.visible = true
	for e in liste:
		_knopf(e[0], e[1])
	var links := zustand == START
	dunkel_mat.set_shader_parameter("links", 1.0 if links else 0.0)
	var aus := HORIZONTAL_ALIGNMENT_LEFT if links else HORIZONTAL_ALIGNMENT_CENTER
	titel.horizontal_alignment = aus
	zusatz.horizontal_alignment = aus
	knoepfe.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if links else Control.SIZE_SHRINK_CENTER
	hilfe.size_flags_horizontal = knoepfe.size_flags_horizontal
	visible = true
	hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	knoepfe.get_child(0).grab_focus()
	spalte.modulate.a = 0.0
	if tw:
		tw.kill()
	tw = create_tween()
	tw.tween_property(spalte, "modulate:a", 1.0, 0.25)

func _process(_d: float) -> void:
	if not visible:
		return
	if seite in ["lobby", "ende"] and Time.get_ticks_msec() * 0.001 > _auffrischen_ab:
		_auffrischen_ab = Time.get_ticks_msec() * 0.001 + 0.25
		_lobby_auffrischen()
		_ende_auffrischen()
	spalte.reset_size()
	var b := get_viewport().get_visible_rect().size
	spalte.position = Vector2(b.x * 0.07 if zustand == START else (b.x - spalte.size.x) * 0.5, (b.y - spalte.size.y) * 0.5)

func _bildreihe(index: int, beschriftung: String, ids: Array, aktiv: String, auswahl: Signal) -> Button:
	var reihe := HBoxContainer.new()
	knoepfe.add_child(reihe)
	knoepfe.move_child(reihe, index)
	var label := _label(20, GOLD)
	label.reparent(reihe)
	label.custom_minimum_size.x = 265
	label.text = beschriftung
	var gewaehlt: Button
	for id: String in ids:
		var b := Button.new()
		b.icon = load("res://vorschau/%s.png" % id)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(62, 62)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = KARTEN.name_von(id) if index == 3 else str(SPIELERIN.FIGUREN[id].name)
		var stil := _kasten(Color(0.06, 0.06, 0.09), GOLD if id == aktiv else Color(GOLD, 0.4))
		stil.set_border_width_all(4 if id == aktiv else 1)
		for rand in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			stil.set_content_margin(rand, 5)
		b.add_theme_stylebox_override("normal", stil)
		reihe.add_child(b)
		b.pressed.connect(TON.klick.bind("wahl"))
		b.pressed.connect(auswahl.emit.bind(id))
		if id == aktiv:
			gewaehlt = b
	return gewaehlt

func start_zeigen(knopf := 0) -> void:
	zustand = START
	get_tree().paused = false
	_zeigen("Lost Knight", 110, "Duell – zwei Kämpfer, fünf Runden", [
		["Training", _los], ["Online-Duell", online_zeigen], ["Steuerung", _hilfe_zeigen],
		["Einstellungen", _einstellungen_zeigen], ["Beenden", _beenden]])
	var gegner := SPIELERIN.gegner_figur if SPIELERIN.gegner_figur != "" else SPIELERIN.standard_gegner(SPIELERIN.figur)
	var bilder := [
		_bildreihe(1, "Figur: " + SPIELERIN.FIGUREN[SPIELERIN.figur].name, SPIELERIN.FIGUREN.keys(), SPIELERIN.figur, figur_wechseln),
		_bildreihe(2, "Gegner: " + SPIELERIN.FIGUREN[gegner].name, SPIELERIN.FIGUREN.keys(), gegner, gegner_wechseln),
		_bildreihe(3, _karten_text(), KARTEN.REIHE, _karte_ziel(), karte_wechseln)]
	_startseite = true
	if knopf in [1, 2, 3]:
		bilder[knopf - 1].grab_focus()
	else:
		knoepfe.get_child(knopf).grab_focus()

## Karte, die gerade gilt (oder im Hintergrund laedt)
func _karte_ziel() -> String:
	var m := get_parent()
	if m and m.has_method("karte_laedt") and m.karte_laedt() != "":
		return m.karte_laedt()
	return KARTEN.aktiv

func _karten_text() -> String:
	var m := get_parent()
	var laedt: bool = m != null and m.has_method("karte_laedt") and m.karte_laedt() != ""
	return "Karte: " + KARTEN.name_von(_karte_ziel()) + (" …" if laedt else "")

## main.gd meldet: die neue Karte ist da (oder das Laden ist fehlgeschlagen)
func karte_gewechselt() -> void:
	if _startseite and zustand == START and visible:
		start_zeigen(3)
	elif seite == "lobby":
		_lobby_auffrischen()

func pause_zeigen() -> void:
	zustand = PAUSE
	if netz and netz.im_duell:
		# Online laeuft das Duell weiter, nichts anhalten
		_zeigen("Pause", 72, "Das Online-Duell läuft weiter!", [["Weiter", weiter], ["Steuerung", _hilfe_zeigen],
			["Einstellungen", _einstellungen_zeigen], ["Duell verlassen", _duell_verlassen], ["Beenden", _beenden]])
		return
	get_tree().paused = true
	TON.dimmen(true)
	_zeigen("Pause", 72, "", [["Weiter", weiter], ["Neu starten", _los], ["Steuerung", _hilfe_zeigen], ["Einstellungen", _einstellungen_zeigen], ["Hauptmenü", _zum_start], ["Beenden", _beenden]])

func ende_zeigen(t: String, grund: String) -> void:
	if netz and netz.aktiv:
		duell_ende_zeigen(t, grund)
		return
	zustand = ENDE
	_zeigen(t, 72, grund, [
		["Nochmal", _los], ["Hauptmenü", _zum_start], ["Beenden", _beenden]])

## Ende eines Online-Duells (main.gd duell_ende / duell_abbrechen).
## Noch verbunden: zurueck in die Lobby (der Host kann neu starten). Verbindung weg: neues Online-Duell oder Hauptmenue.
func duell_ende_zeigen(t: String, grund: String) -> void:
	zustand = ENDE
	get_tree().paused = false
	if netz:
		netz.im_duell = false
	if netz:
		netz.ich_revanche = false
	if netz and netz.aktiv and netz.gegner_id != 0:
		_zeigen(t, 72, grund, [["Revanche", _revanche_druecken], ["Zur Lobby", _zur_lobby], ["Hauptmenü", _duell_verlassen], ["Beenden", _beenden]])
		seite = "ende"
		_ende_grund = grund
		_revanche_knopf = knoepfe.get_child(0)
		_ende_auffrischen()
	elif netz and netz.aktiv:
		_zeigen(t, 72, grund, [["Zur Lobby", _zur_lobby], ["Hauptmenü", _duell_verlassen], ["Beenden", _beenden]])
	else:
		_zeigen(t, 72, grund, [["Online-Duell", online_zeigen], ["Hauptmenü", _zum_start], ["Beenden", _beenden]])

var _revanche_knopf: Button = null
var _ende_grund := ""

func _revanche_druecken() -> void:
	netz.revanche()
	_ende_auffrischen()

## Ende-Seite: Revanche-Knopf und Hinweis aus dem Netz-Zustand
func _ende_auffrischen() -> void:
	if seite != "ende" or not is_instance_valid(_revanche_knopf):
		return
	var z := _ende_grund
	var st: Vector2i = netz.revanche_stand()
	var viele: bool = st.y > 2
	if netz.gegner_id == 0:
		_revanche_knopf.text = "Revanche"
		_revanche_knopf.disabled = true
		z += "\nAlle anderen haben das Spiel verlassen."
	elif netz.ich_revanche:
		_revanche_knopf.text = ("Warte auf die anderen (%d/%d)…" % [st.x, st.y]) if viele else "Warte auf %s…" % (netz.gegner_name if netz.gegner_name != "" else "Gegner")
		_revanche_knopf.disabled = true
		if netz.gegner_revanche:
			z += "\nRevanche! Gleich geht es los…"
	else:
		_revanche_knopf.text = "Revanche (%d/%d)" % [st.x, st.y] if viele and st.x > 0 else "Revanche"
		_revanche_knopf.disabled = false
		if viele and st.x > 0:
			z += "\n%d von %d wollen eine Revanche!" % [st.x, st.y]
		elif netz.gegner_revanche:
			z += "\n%s will eine Revanche!" % (netz.gegner_name if netz.gegner_name != "" else "Dein Gegner")
	zusatz.text = z
	zusatz.visible = z != ""

const HILFE_SCHWERT := "W A S D\tLaufen\nShift\tSchneller\nLeertaste\tSpringen, halten zum Fliegen\nLinksklick\tAngreifen, in der Luft: Sturzhieb\nE\tBesondere Attacke\nQ\tUlt\nRechtsklick halten\tMit dem Schild blocken\nMausrad\tZoom\nEsc\tPause\nF11\tVollbild\n\nDeine Flügel tragen dich 10 Sekunden lang.\nDann brauchen sie 10 Sekunden Ruhe.\nWer in den Abgrund stürzt, verliert die Runde."
const HILFE_BOGEN := "W A S D\tLaufen\nShift\tSchneller\nLeertaste\tSpringen, halten zum Fliegen\nLinksklick halten\tBogen spannen, loslassen: Schuss\nRechtsklick halten\tGenau zielen\nE\tDash (bis zu dreimal hintereinander)\nQ\tUlt\nX\tEis- bzw. Feuerpfeil\nMausrad\tZoom\nEsc\tPause\nF11\tVollbild\n\nDein Gewand trägt dich 10 Sekunden lang.\nDann braucht es 10 Sekunden Ruhe.\nKopftreffer zählen mehr. Orbs deiner Farbe schießt du ab.\nWer in den Abgrund stürzt, verliert die Runde."

func _hilfe_zeigen() -> void:
	var vorher := zustand
	_zeigen("Steuerung", 64, "", [["Zurück", start_zeigen if vorher == START else pause_zeigen]])
	hilfe.text = HILFE_BOGEN if SPIELERIN.FIGUREN[SPIELERIN.figur].get("waffe", "") == "bogen" else HILFE_SCHWERT
	hilfe.visible = true
	spalte.move_child(hilfe, knoepfe.get_index())

func weiter() -> void:
	zustand = SPIEL
	visible = false
	TON.dimmen(false)
	hud.visible = true
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _los() -> void:
	weiter()
	spielen.emit()

func _zum_start() -> void:
	get_tree().paused = false
	TON.dimmen(false)
	hauptmenue.emit()
	start_zeigen()

func _beenden() -> void:
	if netz:
		netz.trennen()
	get_tree().quit()

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F11:
			var voll := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if voll else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif ev.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if zustand == SPIEL:
				pause_zeigen()
			elif hilfe.visible or regler.visible:
				TON.ich.sichern()
				start_zeigen() if zustand == START else pause_zeigen()
			elif seite != "":
				_seite_zurueck()
			elif zustand == PAUSE:
				weiter()

func _notification(was: int) -> void:
	# Wer das Fenster wechselt, soll nicht nebenbei sterben
	if was == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == SPIEL and is_inside_tree():
		pause_zeigen()

# ---------------------------------------------------------------- Online-Duell
## Kleiner Text in einem Behaelter (statt direkt in der Spalte)
func _text(g: int, f: Color, eltern: Node) -> Label:
	var l := _label(g, f)
	l.reparent(eltern)
	return l

## Eingabefeld im Stil der Knoepfe
func _feld(platzhalter: String, laenge: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = platzhalter
	e.max_length = laenge
	e.custom_minimum_size = Vector2(340, 58)
	e.add_theme_font_override("font", schrift)
	e.add_theme_font_size_override("font_size", 26)
	e.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	e.add_theme_color_override("font_placeholder_color", Color(0.6, 0.58, 0.55))
	e.add_theme_color_override("caret_color", GOLD)
	e.add_theme_stylebox_override("normal", _kasten(Color(0.02, 0.025, 0.04, 0.9), Color(GOLD, 0.45)))
	e.add_theme_stylebox_override("focus", _kasten(Color(0.02, 0.025, 0.04, 0.9), Color(GOLD, 0.95)))
	e.add_theme_stylebox_override("read_only", _kasten(Color(0.05, 0.06, 0.09, 0.45), Color(GOLD, 0.15)))
	return e

## Kleiner Knopf (Kopieren, Figurwahl, Direkt per IP)
func _klein(b: Button, g := 20) -> Button:
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", g)
	for art in ["normal", "hover", "pressed", "focus", "disabled"]:
		var k: StyleBoxFlat = b.get_theme_stylebox(art).duplicate()
		k.content_margin_left = 16
		k.content_margin_right = 16
		k.content_margin_top = 5
		k.content_margin_bottom = 5
		b.add_theme_stylebox_override(art, k)
	return b

## Meldungszeile unter den Knoepfen (Fehler rot, sonst hell)
func _meldung_bauen(text: String) -> void:
	_meldung = _text(22, Color(1.0, 0.55, 0.45), online)
	_meldung.add_theme_font_override("font", ThemeDB.fallback_font)
	_meldung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meldung.custom_minimum_size.x = 620
	_meldung.text = text
	_meldung.visible = text != ""

## Online-Inhalt vor oder hinter die Knoepfe setzen
func _online_platz(davor: bool) -> void:
	spalte.remove_child(online)
	spalte.add_child(online)
	spalte.move_child(online, knoepfe.get_index() + (0 if davor else 1))

func _online_leeren() -> void:
	for k in online.get_children():
		online.remove_child(k)
		k.queue_free()
	_meldung = null
	_l_code = null
	_l_status = null
	_l_ich = null
	_l_gegner = null
	_start_knopf = null
	_kopier_knopf = null
	_figur_knoepfe = {}

## Seite "Online-Duell": Steam-Duell erstellen, mit Code beitreten, klein: direkt per IP
func online_zeigen(meldung := "") -> void:
	zustand = START
	get_tree().paused = false
	var steam: bool = netz != null and netz.steam_da()
	var z: String = "Über Steam gegen Freunde – du spielst als %s" % netz.mein_name if steam else (netz.steam_fehler if netz else "Online-Duell nicht verfügbar")
	_zeigen("Online-Duell", 72, z, [["Duell erstellen", _erstellen], ["Mit Code beitreten", _code_beitreten],
		["Direkt per IP", _direkt_zeigen], ["Zurück", start_zeigen.bind(4)]])
	seite = "online"
	_code_feld = _feld("Code eingeben", 8)
	knoepfe.add_child(_code_feld)
	knoepfe.move_child(_code_feld, 1)
	_code_feld.text_submitted.connect(func(_t): _code_beitreten())
	_code_feld.text_changed.connect(func(t: String):
		var c := t.to_upper()
		if c != t:
			var p := _code_feld.caret_column
			_code_feld.text = c
			_code_feld.caret_column = p)
	_klein(knoepfe.get_child(3))
	if not steam:
		knoepfe.get_child(0).disabled = true
		knoepfe.get_child(2).disabled = true
		_code_feld.editable = false
		knoepfe.get_child(3).grab_focus()
	_online_leeren()
	_meldung_bauen(meldung)
	online.visible = true
	_online_platz(false)

func _erstellen() -> void:
	_figur_angleichen()
	netz.lobby_erstellen()
	if netz.art == "steam":
		lobby_zeigen()

func _code_beitreten() -> void:
	if _code_feld == null:
		return
	_figur_angleichen()
	if netz.beitreten_code(_code_feld.text):
		lobby_zeigen()

## Die Figur aus dem Hauptmenue ist die Startwahl in der Lobby
func _figur_angleichen() -> void:
	if netz and not netz.aktiv:
		netz.figur_waehlen(SPIELERIN.figur)

## Seite "Direkt per IP": Notloesung ohne Steam (gleiches Netzwerk oder Portfreigabe)
func _direkt_zeigen(meldung := "") -> void:
	var ips: PackedStringArray = netz.eigene_ips() if netz else PackedStringArray()
	var z := "Für dasselbe Netzwerk oder mit Portfreigabe (Port %d).\nDeine IP: %s" % [netz.PORT if netz else 24680, ", ".join(ips) if not ips.is_empty() else "unbekannt"]
	_zeigen("Direkt per IP", 64, z, [["Duell hosten", func():
		_figur_angleichen()
		netz.direkt_hosten(netz.PORT)
		if netz.aktiv:
			lobby_zeigen()], ["Beitreten", _ip_beitreten], ["Zurück", online_zeigen]])
	zusatz.add_theme_font_size_override("font_size", 22)
	seite = "direkt"
	_ip_feld = _feld("IP-Adresse des Gastgebers", 64)
	_ip_feld.add_theme_font_override("font", ThemeDB.fallback_font)
	knoepfe.add_child(_ip_feld)
	knoepfe.move_child(_ip_feld, 1)
	_ip_feld.text_submitted.connect(func(_t): _ip_beitreten())
	_online_leeren()
	_meldung_bauen(meldung)
	online.visible = true
	_online_platz(false)

## "1.2.3.4" oder "1.2.3.4:24680"
func _ip_beitreten() -> void:
	var t := _ip_feld.text.strip_edges()
	var port: int = netz.PORT
	if t.count(":") == 1:
		port = t.get_slice(":", 1).to_int()
		t = t.get_slice(":", 0)
	_figur_angleichen()
	netz.direkt_beitreten(t, port)
	if netz.aktiv:
		lobby_zeigen()

## Lobby: Code, Einladen, Status, Figurwahl beider Seiten, Start (nur Host)
func lobby_zeigen() -> void:
	zustand = START
	get_tree().paused = false
	var liste := [["Verlassen", _verlassen]]
	if netz.ist_host:
		liste.push_front(["Spiel starten", func(): netz.starten()])
	_zeigen("Lobby (bis zu %d)" % netz.MAX_SPIELER, 64, "", liste)
	zusatz.add_theme_font_size_override("font_size", 24)
	seite = "lobby"
	_online_leeren()
	_start_knopf = knoepfe.get_child(0) if netz.ist_host else null
	var steam: bool = netz.art == "steam"
	if steam:
		var zeile := HBoxContainer.new()
		zeile.add_theme_constant_override("separation", 20)
		online.add_child(zeile)
		var l := _text(26, Color(0.86, 0.86, 0.9), zeile)
		l.text = "Code"
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_l_code = _text(64, GOLD, zeile)
		var breit := FontVariation.new()
		breit.base_font = schrift
		breit.spacing_glyph = 10
		_l_code.add_theme_font_override("font", breit)
		_l_code.custom_minimum_size.x = 330
		_kopier_knopf = _klein(_knopf("Kopieren", func():
			DisplayServer.clipboard_set(netz.code)
			_meldung_zeigen("Code kopiert – schick ihn deinem Gegner.", false)))
		_kopier_knopf.reparent(zeile)
		_kopier_knopf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if netz.ist_host:
			var e := _klein(_knopf("Freunde einladen (Steam)", func(): netz.einladen()), 22)
			e.reparent(online)
			e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		var l := _text(22, Color(0.86, 0.86, 0.9), online)
		l.add_theme_font_override("font", ThemeDB.fallback_font)
		var ips: PackedStringArray = netz.eigene_ips()
		l.text = "Direktverbindung – deine IP: %s, Port %d" % [", ".join(ips) if not ips.is_empty() else "unbekannt", netz.PORT] if netz.ist_host else "Direktverbindung"
	_l_status = _text(26, Color(0.95, 0.93, 0.88), online)
	_l_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_l_status.custom_minimum_size.x = 640
	# Figurwahl: eigene Seite waehlbar, die des Gegners nur sichtbar
	var raster := GridContainer.new()
	raster.columns = 2
	raster.add_theme_constant_override("h_separation", 20)
	raster.add_theme_constant_override("v_separation", 10)
	online.add_child(raster)
	_l_ich = _text(24, Color(0.86, 0.86, 0.9), raster)
	_l_ich.custom_minimum_size.x = 220
	var wahl := HBoxContainer.new()
	wahl.add_theme_constant_override("separation", 10)
	raster.add_child(wahl)
	var gruppe := ButtonGroup.new()
	for f in SPIELERIN.FIGUREN:
		var b := _klein(_knopf(SPIELERIN.FIGUREN[f].name, _figur_waehlen.bind(f)), 22)
		b.reparent(wahl)
		b.toggle_mode = true
		b.button_group = gruppe
		var an := _kasten(Color(0.62, 0.46, 0.18), GOLD)
		an.content_margin_left = 16
		an.content_margin_right = 16
		an.content_margin_top = 5
		an.content_margin_bottom = 5
		b.add_theme_stylebox_override("pressed", an)
		b.add_theme_stylebox_override("hover_pressed", an)
		_figur_knoepfe[f] = b
	var lg := _text(24, Color(0.86, 0.86, 0.9), raster)
	lg.text = "Mitspielerinnen"
	_l_gegner = _text(26, Color(0.95, 0.93, 0.88), raster)
	# Kartenwahl: der Host waehlt, der Gast sieht die Wahl (seine Karte laedt dann schon im Hintergrund)
	var lk := _text(24, Color(0.86, 0.86, 0.9), raster)
	lk.text = "Karte"
	_karten_knoepfe.clear()
	_l_karte = null
	if netz.ist_host:
		var kwahl := HBoxContainer.new()
		kwahl.add_theme_constant_override("separation", 10)
		raster.add_child(kwahl)
		var kg := ButtonGroup.new()
		for k in KARTEN.REIHE:
			var b := _klein(_knopf(KARTEN.name_von(k), func(): netz.karte_waehlen(k)), 22)
			b.reparent(kwahl)
			b.toggle_mode = true
			b.button_group = kg
			var an := _kasten(Color(0.62, 0.46, 0.18), GOLD)
			an.content_margin_left = 16
			an.content_margin_right = 16
			an.content_margin_top = 5
			an.content_margin_bottom = 5
			b.add_theme_stylebox_override("pressed", an)
			b.add_theme_stylebox_override("hover_pressed", an)
			_karten_knoepfe[k] = b
	else:
		_l_karte = _text(26, Color(0.95, 0.93, 0.88), raster)
	_meldung_bauen(netz.letzter_fehler if not netz.aktiv else "")
	online.visible = true
	_online_platz(true)
	knoepfe.get_child(knoepfe.get_child_count() - 1).grab_focus()
	_lobby_auffrischen()

func _figur_waehlen(f: String) -> void:
	netz.figur_waehlen(f)
	if SPIELERIN.figur != f:
		# Figur im Hintergrund mitwechseln (main.gd baut sie neu und zeigt das Startmenue), dann zurueck in die Lobby
		figur_wechseln.emit(f)
		lobby_zeigen()
	else:
		_lobby_auffrischen()

## Texte der Lobby aus dem Netz-Zustand (bei Aenderungen und mehrmals pro Sekunde fuer den Ping)
func _lobby_auffrischen() -> void:
	if seite != "lobby" or not netz or _l_status == null:
		return
	if _l_code:
		_l_code.text = netz.code if netz.code != "" else "······"
		_kopier_knopf.disabled = netz.code == ""
	var t: String = netz.status
	if netz.gegner_id != 0 and netz.gegner_name != "" and netz.gegner_version == netz.VERSION:
		var p := ("Ping %d ms" % netz.ping_ms) if netz.ping_ms > 0 else "Ping wird gemessen…"
		var n: int = netz.mitspieler.size() + 1
		if netz.ist_host:
			t = ("%s ist beigetreten – %s" % [netz.gegner_name, p]) if n == 2 else "%d von %d in der Lobby – %s" % [n, netz.MAX_SPIELER, p]
			t += "\nBis zu %d können mitspielen (jede gegen jede)." % netz.MAX_SPIELER
		else:
			var hn := String(netz.mitspieler.get(1, {}).get("name", netz.gegner_name))
			t = "Verbunden mit %s – %s, %d von %d in der Lobby\nWarte, bis %s das Spiel startet." % [hn, p, n, netz.MAX_SPIELER, hn]
	elif netz.gegner_id != 0 and netz.gegner_name == "":
		t = "Verbunden – warte auf Antwort…"
	_l_status.text = t
	_l_ich.text = "Du (%s)" % netz.mein_name
	for f in _figur_knoepfe:
		_figur_knoepfe[f].set_pressed_no_signal(f == netz.meine_figur)
	var zeilen: Array = []
	var ids: Array = netz.mitspieler.keys()
	ids.sort()
	for p in ids:
		var e: Dictionary = netz.mitspieler[p]
		var nm: String = e.name if e.name != "" else "…"
		zeilen.append("%s: %s" % [nm, SPIELERIN.FIGUREN[e.figur].name] if SPIELERIN.FIGUREN.has(e.figur) else nm)
	_l_gegner.text = "\n".join(zeilen) if not zeilen.is_empty() else "—"
	var laedt := _karte_ziel() != KARTEN.aktiv
	for k in _karten_knoepfe:
		_karten_knoepfe[k].set_pressed_no_signal(k == _karte_ziel())
		_karten_knoepfe[k].text = KARTEN.name_von(k) + (" …" if laedt and k == _karte_ziel() else "")
	if _l_karte:
		_l_karte.text = (KARTEN.name_von(netz.karte) + (" (lädt …)" if laedt else "")) if netz.karte != "" else "—"
	if _start_knopf:
		_start_knopf.disabled = not netz.kann_starten()

func _meldung_zeigen(text: String, fehler := true) -> void:
	if _meldung == null:
		return
	_meldung.text = text
	_meldung.visible = text != ""
	_meldung.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45) if fehler else Color(0.75, 0.95, 0.75))

## Fehler aus netz.gd: in der Lobby ohne Verbindung zurueck zur Online-Seite, sonst nur anzeigen
func _netz_fehler(text: String) -> void:
	if not visible or zustand != START:
		return
	if seite == "lobby" and not netz.aktiv:
		online_zeigen(text)
	elif seite in ["online", "direkt", "lobby"]:
		_meldung_zeigen(text)

## Steam-Einladung angenommen: aus dem Training ins Hauptmenue und in die Lobby
func _netz_beitritt() -> void:
	if zustand != START:
		_zum_start()
	lobby_zeigen()

func _verlassen() -> void:
	netz.trennen()
	online_zeigen()

## Online-Duell verlassen (Pause oder Ende)
func _duell_verlassen() -> void:
	var m := get_tree().root.get_node_or_null("Main")
	if zustand == PAUSE and netz.im_duell and m and m.has_method("duell_abbrechen"):
		netz.verlassen() # mitten im Duell: Main raeumt auf (duell_abbrechen) und zeigt die Meldung
	else:
		netz.trennen()
		_zum_start()

## Nach dem Duell zurueck in die Lobby, die Verbindung bleibt
func _zur_lobby() -> void:
	netz.im_duell = false
	get_tree().paused = false
	TON.dimmen(false)
	hauptmenue.emit()
	lobby_zeigen()

func _seite_zurueck() -> void:
	match seite:
		"online":
			start_zeigen(4)
		"direkt":
			online_zeigen()
		"lobby":
			_verlassen()