extends RefCounted
## Effektfarben je Kaempferin. Bei der Daemonenkoenigin wird aus Gold Violett und aus Blau Blauviolett.
## Wird beim Aufbau der Figur gesetzt (spielerin.gd), danach entstehen E, Ult und Treffer-Effekte damit.

static var violett := false
const ZU_GOLD := 0.785 # Farbton fuer alles Gelbe/Orange (Violett)
const ZU_BLAU := 0.715 # Farbton fuer alles Blaue (Blauviolett)
static var _muster: RegEx

## Eine Farbe umfaerben (Helligkeit bleibt etwa gleich)
static func c(f: Color) -> Color:
	if not violett or f.s < 0.08:
		return f
	var h := f.h
	var ziel := h
	if h < 0.20 or h > 0.95:
		ziel = ZU_GOLD
	elif h > 0.45 and h < 0.75:
		ziel = ZU_BLAU
	var n := Color.from_hsv(ziel, minf(f.s * 1.05, 1.0), f.v, f.a)
	# Violett wirkt bei gleicher Staerke dunkler als Gold: etwas aufhellen
	var l0 := 0.2126 * f.r + 0.7152 * f.g + 0.0722 * f.b
	var l1 := 0.2126 * n.r + 0.7152 * n.g + 0.0722 * n.b
	var k := clampf(l0 / maxf(l1, 0.0001), 1.0, 1.25)
	return Color(n.r * k, n.g * k, n.b * k, f.a)

## Alle Farbzahlen vec3(r, g, b) in einem Shader umfaerben (Rechenzeilen mit fract/dot bleiben)
static func code(s: String) -> String:
	if not violett:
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