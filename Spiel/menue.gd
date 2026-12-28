extends CanvasLayer
## Startmenue, Pause und Ende. Laeuft auch weiter, wenn das Spiel pausiert ist.

signal spielen      # neues Spiel
signal hauptmenue

enum {START, SPIEL, PAUSE, ENDE}
const TON := preload("res://ton.gd")
const GRAFIK := preload("res://grafik.gd")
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
	hilfe.text = "W A S D\tLaufen\nShift\tSchneller\nLeertaste\tSpringen, halten zum Fliegen\nLinksklick\tAngreifen, in der Luft: Sturzhieb\nE\tBesondere Attacke\nQ\tUlt\nRechtsklick halten\tMit dem Schild blocken\nMausrad\tZoom\nEsc\tPause\nF11\tVollbild\n\nDeine Flügel tragen dich 10 Sekunden lang.\nDann brauchen sie 10 Sekunden Ruhe.\nWer in den Abgrund stürzt, verliert die Runde."
	hilfe.tab_stops = PackedFloat32Array([220.0])
	_regler_bauen()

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
	q.text = "Musik: \"Tempting Secrets\", \"Clash Defiant\", \"Five Armies\" von Kevin MacLeod (incompetech.com),\nLizenz: Creative Commons BY 4.0. Geräusche: CC0, siehe ton/QUELLEN.txt\nRitterin: \"Angel Paladin\" von Sara Yilmaz (sketchfab.com/sarayilmaz65), CC BY 4.0, verändert"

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

func _knopf(text: String, tun: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(340, 58)
	b.add_theme_font_override("font", schrift)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_stylebox_override("normal", _kasten(Color(0.05, 0.06, 0.09, 0.8), Color(GOLD, 0.45)))
	b.add_theme_stylebox_override("hover", _kasten(Color(0.24, 0.18, 0.08, 0.92), GOLD))
	b.add_theme_stylebox_override("pressed", _kasten(Color(0.36, 0.27, 0.10, 0.95), GOLD))
	b.add_theme_stylebox_override("focus", _kasten(Color(1, 1, 1, 0.04), Color(GOLD, 0.9)))
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.7))
	b.mouse_entered.connect(TON.klick)
	b.pressed.connect(TON.klick.bind("wahl"))
	b.pressed.connect(tun)
	knoepfe.add_child(b)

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
	spalte.reset_size()
	var b := get_viewport().get_visible_rect().size
	spalte.position = Vector2(b.x * 0.07 if zustand == START else (b.x - spalte.size.x) * 0.5, (b.y - spalte.size.y) * 0.5)

func start_zeigen() -> void:
	zustand = START
	get_tree().paused = false
	_zeigen("Lost Knight", 110, "Duell – zwei Kämpfer, fünf Runden", [
		["Training", _los], ["Steuerung", _hilfe_zeigen], ["Einstellungen", _einstellungen_zeigen], ["Beenden", _beenden]])

func pause_zeigen() -> void:
	zustand = PAUSE
	get_tree().paused = true
	TON.dimmen(true)
	_zeigen("Pause", 72, "", [["Weiter", weiter], ["Neu starten", _los], ["Steuerung", _hilfe_zeigen], ["Einstellungen", _einstellungen_zeigen], ["Hauptmenü", _zum_start], ["Beenden", _beenden]])

func ende_zeigen(t: String, grund: String) -> void:
	zustand = ENDE
	_zeigen(t, 72, grund, [
		["Nochmal", _los], ["Hauptmenü", _zum_start], ["Beenden", _beenden]])

func _hilfe_zeigen() -> void:
	var vorher := zustand
	_zeigen("Steuerung", 64, "", [["Zurück", start_zeigen if vorher == START else pause_zeigen]])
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
			elif zustand == PAUSE:
				weiter()

func _notification(was: int) -> void:
	# Wer das Fenster wechselt, soll nicht nebenbei sterben
	if was == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == SPIEL and is_inside_tree():
		pause_zeigen()
