extends RefCounted
## Effektfarben je Kaempferin. Bei der Daemonenkoenigin wird aus Gold Violett und aus Blau Blauviolett,
## bei den Bogenschuetzinnen Eisblau (Frostschuetzin) bzw. Feuerrot (Flammenschuetzin).
## Wird beim Aufbau der Figur gesetzt (spielerin.gd), danach entstehen E, Ult und Treffer-Effekte damit.

## Wer violett setzt (alle Schwert-Figuren), loescht damit auch den Farbton der Bogenschuetzinnen:
## danach FARBE.ton setzen, am einfachsten mit FARBE.fuer(figur).
static var violett := false:
	set(w):
		violett = w
		ton = ""
static var ton := "" # "", "eis" oder "feuer"
const ZU_GOLD := 0.785 # Farbton fuer alles Gelbe/Orange (Violett)
const ZU_BLAU := 0.715 # Farbton fuer alles Blaue (Blauviolett)
const TOENE := {"eis": [0.545, 0.585], "feuer": [0.012, 0.045]} # [aus Gold, aus Blau]
static var _muster: RegEx

static func an() -> bool:
	return violett or ton != ""

## Farbe einer Figur einstellen (spielerin.gd: violett und farb_ton)
static func fuer(k: Object) -> void:
	if k == null:
		return
	violett = bool(k.get("violett"))
	var t = k.get("farb_ton")
	ton = String(t) if t != null else ""

## Kurzname fuer Zwischenspeicher (Shader je Farbe): "", "_violett", "_eis", "_feuer"
static func schluessel() -> String:
	if ton != "":
		return "_" + ton
	return "_violett" if violett else ""

## Eine Farbe umfaerben (Helligkeit bleibt etwa gleich)
static func c(f: Color) -> Color:
	if not an() or f.s < 0.08:
		return f
	var h := f.h
	var ziel := h
	var zg := ZU_GOLD
	var zb := ZU_BLAU
	if ton != "":
		zg = TOENE[ton][0]
		zb = TOENE[ton][1]
	if h < 0.20 or h > 0.95:
		ziel = zg
	elif h > 0.45 and h < 0.75:
		ziel = zb
	var n := Color.from_hsv(ziel, minf(f.s * 1.05, 1.0), f.v, f.a)
	# Violett wirkt bei gleicher Staerke dunkler als Gold: etwas aufhellen
	var l0 := 0.2126 * f.r + 0.7152 * f.g + 0.0722 * f.b
	var l1 := 0.2126 * n.r + 0.7152 * n.g + 0.0722 * n.b
	var k := clampf(l0 / maxf(l1, 0.0001), 1.0, 1.25)
	return Color(n.r * k, n.g * k, n.b * k, f.a)

## Alle Farbzahlen vec3(r, g, b) in einem Shader umfaerben (Rechenzeilen mit fract/dot bleiben)
static func code(s: String) -> String:
	if not an():
		return s
	if _muster == null:
		_muster = RegEx.create_from_string("vec3\\(\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*,\\s*([0-9.]+)\\s*\\)")
	var zeilen := s.split("\n")
	for i in zeilen.size():
		var z: String = zeilen[i]
		if "fract" in z or "dot(" in z or not "vec3(" in z:
			continue
		var treffer := _muster.search_all(z)
		for j in range(treffer.size() - 1, -1, -1):
			var t: RegExMatch = treffer[j]
			var f := c(Color(float(t.get_string(1)), float(t.get_string(2)), float(t.get_string(3))))
			z = z.substr(0, t.get_start()) + "vec3(%.3f, %.3f, %.3f)" % [f.r, f.g, f.b] + z.substr(t.get_end())
		zeilen[i] = z
	return "\n".join(zeilen)