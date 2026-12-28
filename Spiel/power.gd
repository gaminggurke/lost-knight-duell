extends Node3D
## Power-up der Ritterin (Taste X): Die Ruestung der oberen Haelfte reisst entlang einer goldenen Naht
## in der Koerpermitte auf und klappt zu beiden Seiten weg, darunter kommt die Haut zum Vorschein.
## Rock, Beine und Stiefel bleiben gepanzert. Am Ende laufen die Kanten wieder zur Mitte und schliessen sich.
## Gesteuert von spielerin.gd: an() beim Start, aus() am Ende (mit Schliess-Animation),
## sofort_aus() ohne Animation (z. B. wenn die Ult startet).
## Die Materialien der Ult (ult.gd) werden nie veraendert: das Power-up legt eigene Kopien darueber
## und stellt am Ende die vorherigen Override-Materialien exakt wieder her.

const EFFEKTE := preload("res://effekte.gd")
const TON := preload("res://ton.gd")
const FARBE := preload("res://farbe.gd")
const ULT := preload("res://ult.gd")

const NAHT := 0.24 # so lange leuchtet die Naht, bevor sie aufreisst
const AUF := 0.55 # Dauer des Aufreissens
const RUMPF := 0.26 # bis zu dieser seitlichen Weite ist der Rumpf offen, danach folgen die Arme
const RUMPF_ANTEIL := 0.72 # so viel der Zeit braucht der Rumpf, der Rest geht schnell ueber die Arme
const ZU := 0.42 # Dauer des Schliessens
const NACHGLUEHEN := 0.38 # Naht leuchtet nach dem Schliessen noch kurz nach
const WEIT := 1.35 # seitliche Weite, bei der alles bis ueber die Arme offen ist
const TAILLE := 0.06 # Taillennaht so weit ueber dem Hueftknochen

## Zusatz fuer den Ruestungs-Shader der Ult: oeffnet die obere Haelfte von der Mittelebene nach aussen
const ZUSATZ := """uniform vec3 p_mitte = vec3(0.0); uniform vec3 p_rechts = vec3(1.0, 0.0, 0.0); uniform vec3 p_oben = vec3(0.0, 1.0, 0.0);
uniform float p_huefte = -0.3; uniform float p_hals = 0.3; uniform float p_auf = -1.0; uniform float p_teil = 1.0;
uniform float p_naht = 0.0; uniform float p_naht_lang = 0.0; uniform float p_rand = 0.0; uniform float p_taille = 0.0; uniform float p_biegen = 0.0;
float p_rau(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i).x, h3(i + vec3(1.0, 0.0, 0.0)).x, f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)).x, h3(i + vec3(1.0, 1.0, 0.0)).x, f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)).x, h3(i + vec3(1.0, 0.0, 1.0)).x, f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)).x, h3(i + vec3(1.0, 1.0, 1.0)).x, f.x), f.y), f.z);
}
// x: seitlicher Abstand zur Kante (> 0 = offen), y: Abstand zur Taillennaht (> 0 = obere Haelfte), z: Hoehe, w: seitlicher Abstand zur Mitte
vec4 p_lage(vec3 w) {
	vec3 q = w - p_mitte; float hq = q.y * p_oben.y + q.x * p_oben.x + q.z * p_oben.z;
	float sx = abs(q.x * p_rechts.x + q.y * p_rechts.y + q.z * p_rechts.z);
	float fr = (p_rau(w * 13.0) - 0.5) * 0.075 + (p_rau(w * 37.0) - 0.5) * 0.030; // ausgefranste Risskante
	float ds = p_auf - sx + fr * smoothstep(0.0, 0.05, p_auf);
	float ob = hq - p_huefte + (p_rau(w * 9.0 + 4.0) - 0.5) * 0.035 + 0.006 * sin(sx * 60.0);
	return vec4(ds, ob, hq, sx);
}
// offen = obere Haelfte und innerhalb der Oeffnung; der Kopf wechselt auf einmal, ohne Kante
float p_offen(vec4 l) {
	if (l.z > p_hals) return p_auf > 0.0 ? 1.0 : -1.0;
	return min(l.x, l.y);
}
void vertex() {
	lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Die Ruestung biegt sich an der Risskante leicht nach aussen auf
	if (p_teil > 0.0 && p_biegen > 0.0) {
		float d = p_offen(p_lage(ort));
		VERTEX += NORMAL * smoothstep(-0.09, 0.0, d) * step(d, 0.0) * 0.022 * p_biegen;
	}
}
"""

const ZUSATZ_FARBE := """	vec4 pl = p_lage(ort); float pd = p_offen(pl); vec3 p_licht = vec3(0.0);
	{
		float flack = 0.75 + 0.5 * p_rau(ort * 31.0 + vec3(0.0, TIME * 9.0, 0.0));
		float kopf = smoothstep(p_hals, p_hals - 0.06, pl.z); // keine Glut im Gesicht
		float rumpf = smoothstep(0.30, 0.17, pl.w); // Taillennaht nur am Rumpf, nicht an Armen und Schwert
		float rs = exp(-abs(pl.x) * 46.0) * step(0.0, pl.y) * kopf * p_rand;
		float rt = exp(-abs(pl.y) * 52.0) * step(0.0, pl.x) * rumpf * p_taille;
		if (p_teil > 0.0) {
			if (pd > 0.0) discard;
			p_licht = vec3(1.0, 0.86, 0.55) * (rs * 3.2 + rt * 2.4) * flack + vec3(1.0, 0.45, 0.08) * exp(pd * 14.0) * (p_rand + p_taille * rumpf * 0.5) * 0.9 * kopf;
			// senkrechte Naht vor dem Aufreissen: waechst vom Brustbein nach oben und unten
			float mitte_h = (p_huefte + p_hals) * 0.5; float halb = (p_hals - p_huefte) * 0.5 * p_naht_lang + 0.02;
			float lang = smoothstep(halb, halb - 0.05, abs(pl.z - mitte_h));
			p_licht += (vec3(1.0, 0.90, 0.65) * exp(-pl.w * 160.0) * 4.0 + vec3(1.0, 0.55, 0.12) * exp(-pl.w * 30.0) * 1.1) * lang * p_naht * flack;
		} else {
			if (pd <= 0.0) discard;
			p_licht = vec3(1.0, 0.62, 0.20) * (rs * 1.4 + rt * 1.0) * flack;
		}
	}
"""

var spielerin: Node3D
var ult: Node3D
var skelett: Skeleton3D
var geht := false
var netze: Array = [] # [MeshInstance3D, eigene Materialien, gehoert zur Ruestung]
var vorher: Array = [] # [MeshInstance3D, Override-Materialien vor dem Power-up]
var mats: Array = [] # alle eigenen ShaderMaterialien
var haut_mats: Array = []
var k_hips := -1
var k_neck := -1
var k_arm_l := -1
var k_arm_r := -1
var k_chest := -1
var zustand := "" # "auf", "offen", "zu", "nach"
var zeit := 0.0
var auf := -0.2
var auf_start := 0.0 # Oeffnung beim Beginn des Schliessens
var schild_weg := false
var licht: OmniLight3D
var blitz := 0.0
var funken_takt := 0.0
var spur_l: CPUParticles3D
var spur_r: CPUParticles3D
var GOLD := Color(1.0, 0.70, 0.26)
var WEISS := Color(1.0, 0.90, 0.66)

func einrichten(s: Node3D) -> void:
	spielerin = s
	ult = s.ult_effekt
	skelett = s.skelett
	GOLD = FARBE.c(GOLD)
	WEISS = FARBE.c(WEISS)
	geht = ult != null and ult.verwandlung
	if not geht:
		return
	k_hips = skelett.find_bone("hips")
	k_neck = skelett.find_bone("neck")
	k_chest = skelett.find_bone("chest")
	k_arm_l = skelett.find_bone("upperarmL")
	k_arm_r = skelett.find_bone("upperarmR")
	var sh := Shader.new()
	sh.code = FARBE.code(_shader_code())
	# Ruestung: Kopien der Ult-Materialien (gleiche Texturen, gleicher Glanz)
	for x in ult.huelle:
		netze.append([x, _kopien(x.get_meta("ult"), sh, 1.0), true])
	# Haut und Rest: Kopien der dauerhaften Override-Materialien (unsichtbare Flaechen bleiben unsichtbar)
	for x in [ult.koerper, ult.rest]:
		var l := []
		for i in x.mesh.get_surface_count():
			l.append(x.get_surface_override_material(i))
		netze.append([x, _kopien(l, sh, -1.0), false])
	licht = OmniLight3D.new()
	licht.top_level = true
	licht.light_color = FARBE.c(Color(1.0, 0.74, 0.38))
	licht.omni_range = 4.5
	licht.light_energy = 0.0
	licht.visible = false
	licht.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(licht)
	spur_l = _spur()
	spur_r = _spur()

## Shader-Code: Ruestungs-Shader der Ult plus Aufreiss-Teil
func _shader_code() -> String:
	var c: String = ULT.RUESTUNG
	var alt_vertex := "void vertex() { lokal = VERTEX; ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }"
	var alt_frag := "void fragment() {\n"
	if not alt_vertex in c or not alt_frag in c or not "EMISSION = licht;" in c:
		push_error("power.gd: Ruestungs-Shader der Ult hat sich geaendert")
	c = c.replace(alt_vertex, "")
	c = c.replace(alt_frag, ZUSATZ + alt_frag + ZUSATZ_FARBE)
	c = c.replace("EMISSION = licht;", "EMISSION = licht + p_licht;")
	return c

func _kopien(l: Array, sh: Shader, teil: float) -> Array:
	var neu := []
	for a in l:
		if a is ShaderMaterial:
			var m := ShaderMaterial.new()
			m.shader = sh
			for u in a.shader.get_shader_uniform_list():
				var v = a.get_shader_parameter(u.name)
				if v != null:
					m.set_shader_parameter(u.name, v)
			m.set_shader_parameter("kante", 0.0)
			m.set_shader_parameter("risse", 0.0)
			m.set_shader_parameter("glanz", 0.0)
			m.set_shader_parameter("p_teil", teil)
			mats.append(m)
			if teil < 0.0 and a.get_shader_parameter("haut") != null and float(a.get_shader_parameter("haut")) > 0.5:
				haut_mats.append(m)
			neu.append(m)
		else:
			neu.append(a) # z. B. das unsichtbare Material fuer Top und Hose
	return neu

## Funkenspur, die an der wandernden Kante mitlaeuft (Teilchen bleiben in der Welt zurueck)
func _spur() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.amount = 90
	c.lifetime = 0.55
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.02, 0.24, 0.13)
	c.spread = 30.0
	c.initial_velocity_min = 1.5
	c.initial_velocity_max = 4.5
	c.gravity = Vector3(0, -6.0, 0)
	c.damping_min = 1.0
	c.damping_max = 3.0
	c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = FARBE.c(Color(2.4, 1.5, 0.55))
	var b := BoxMesh.new()
	b.size = Vector3(0.010, 0.07, 0.010)
	b.material = m
	c.mesh = b
	c.top_level = true
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(c)
	return c

# ---------------------------------------------------------------- Steuerung
func an() -> void:
	if not geht or ult.laeuft:
		return
	if zustand == "":
		_anziehen()
	zustand = "auf"
	zeit = 0.0
	auf = -0.2
	blitz = 0.5
	schild_weg = false
	_setz("p_naht", 0.0)
	_setz("p_rand", 0.0)
	_setz("p_taille", 0.0)
	_setz("p_biegen", 0.0)
	_lage()
	TON.spiel("block", -9.0, 1.65, 0.03)
	TON.spiel("q_laden", -12.0, 1.7, 0.0)

func aus() -> void:
	if not geht or zustand == "" or zustand == "zu" or zustand == "nach":
		return
	zustand = "zu"
	zeit = 0.0
	auf_start = maxf(auf, 0.0)
	TON.spiel("q_ruestung", -6.0, 1.35, 0.0)

func sofort_aus() -> void:
	if not geht or zustand == "":
		return
	_ausziehen()

## Eigene Materialien anlegen, vorherige merken, Haut und Rest einblenden
func _anziehen() -> void:
	vorher.clear()
	for n in netze:
		var x: MeshInstance3D = n[0]
		var alt := []
		for i in x.mesh.get_surface_count():
			alt.append(x.get_surface_override_material(i))
			x.set_surface_override_material(i, n[1][i])
		vorher.append([x, alt])
		x.visible = true

## Alles exakt wie vorher: Materialien, Sichtbarkeit, Schild
func _ausziehen() -> void:
	for v in vorher:
		var x: MeshInstance3D = v[0]
		for i in v[1].size():
			x.set_surface_override_material(i, v[1][i])
	vorher.clear()
	for x in ult.huelle:
		x.visible = true
	ult.koerper.visible = false
	ult.rest.visible = false
	if ult.schild:
		ult.schild.visible = true
	zustand = ""
	licht.visible = false
	spur_l.emitting = false
	spur_r.emitting = false

func _setz(n: String, w) -> void:
	for m in mats:
		m.set_shader_parameter(n, w)

func _knochen(k: int) -> Vector3:
	return skelett.global_transform * skelett.get_bone_global_pose(k).origin

# ---------------------------------------------------------------- Lage des Koerpers (jedes Bild)
var mitte := Vector3.ZERO
var rechts := Vector3.RIGHT
var oben := Vector3.UP
var vorn := Vector3.BACK
var huefte_h := -0.3
var hals_h := 0.3

func _lage() -> void:
	var h := _knochen(k_hips)
	var sl := _knochen(k_arm_l)
	var sr := _knochen(k_arm_r)
	var schulter := (sl + sr) * 0.5
	oben = (schulter - h).normalized()
	rechts = sl - sr
	rechts = (rechts - oben * rechts.dot(oben)).normalized()
	vorn = rechts.cross(oben).normalized()
	if vorn.dot(spielerin.modell.global_basis.z) < 0.0:
		vorn = -vorn
	mitte = (h + schulter) * 0.5
	huefte_h = (h - mitte).dot(oben) + TAILLE
	hals_h = (_knochen(k_neck) - mitte).dot(oben) + 0.02
	_setz("p_mitte", mitte)
	_setz("p_rechts", rechts)
	_setz("p_oben", oben)
	_setz("p_huefte", huefte_h)
	_setz("p_hals", hals_h)

## Punkt auf der Koerperoberflaeche (ungefaehr): seitlich s, Hoehe h, vorn/hinten v
func _punkt(s: float, h: float, v: float) -> Vector3:
	return mitte + rechts * s + oben * h + vorn * v

# ---------------------------------------------------------------- Ablauf
func _process(delta: float) -> void:
	if zustand == "":
		return
	FARBE.violett = spielerin.violett
	if ult.laeuft:
		_ausziehen()
		return
	zeit += delta
	_lage()
	blitz = maxf(0.0, blitz - delta * 5.0)
	match zustand:
		"auf":
			_aufreissen(delta)
		"offen":
			_offen(delta)
		"zu":
			_schliessen(delta)
		"nach":
			_nachgluehen()
	_licht()

func _aufreissen(delta: float) -> void:
	if zeit < NAHT:
		# Naht leuchtet auf und waechst vom Brustbein aus
		var u := zeit / NAHT
		_setz("p_naht", 0.4 + 1.2 * u)
		_setz("p_naht_lang", 1.0 - pow(1.0 - minf(u * 1.4, 1.0), 2.0))
		funken_takt -= delta
		if funken_takt <= 0.0:
			funken_takt = 0.035
			var hh := lerpf(huefte_h + 0.05, hals_h - 0.05, randf())
			var v := 0.13 if randf() < 0.6 else -0.12
			EFFEKTE.funken(spielerin.get_parent(), _punkt(0.0, hh, v), (vorn * signf(v) + rechts * randf_range(-1.0, 1.0)).normalized(), GOLD, 3, 3.5, 40.0)
		return
	var u := clampf((zeit - NAHT) / AUF, 0.0, 1.0)
	if auf <= 0.0:
		_aufplatzen()
	# erst reisst der Rumpf sichtbar von der Mitte zur Seite auf, dann geht es schnell ueber die Arme
	auf = _weite(u)
	_setz("p_auf", auf)
	_setz("p_naht", maxf(0.0, 1.6 - u * 6.0))
	_setz("p_rand", 1.0 - 0.55 * smoothstep(0.55, 1.0, u))
	_setz("p_taille", 0.55 * smoothstep(0.2, 0.8, u))
	_setz("p_biegen", 1.0)
	for m in haut_mats:
		m.set_shader_parameter("glanz", 0.8 * (1.0 - u) + 0.19 * u)
	_kantenfunken(delta, 1.0 - u * 0.6)
	if not schild_weg and u > 0.30:
		_schild_aus()
	if u >= 1.0:
		zustand = "offen"
		spur_l.emitting = false
		spur_r.emitting = false

func _offen(_delta: float) -> void:
	# fein glimmende Naht an der Taille, sanfter goldener Randglanz auf der Haut
	var p := 0.5 + 0.5 * sin(zeit * 5.5)
	_setz("p_rand", 0.0)
	_setz("p_taille", 0.55 + 0.3 * p)
	_setz("p_biegen", 0.55)
	for m in haut_mats:
		m.set_shader_parameter("glanz", 0.16 + 0.06 * p)

func _schliessen(delta: float) -> void:
	var u := clampf(zeit / ZU, 0.0, 1.0)
	# erst kommen die Arme zurueck, dann laufen die Kanten am Rumpf zur Mitte und schnappen zu
	auf = minf(auf_start, _weite(1.0 - u)) if u < 1.0 else -0.02
	_setz("p_auf", auf)
	_setz("p_rand", 0.9)
	_setz("p_taille", 0.6 * (1.0 - u))
	_setz("p_biegen", 0.8 * (1.0 - u))
	for m in haut_mats:
		m.set_shader_parameter("glanz", 0.19 + 0.5 * u)
	_kantenfunken(delta, 0.6 + 0.4 * u)
	if schild_weg and u > 0.55:
		_schild_an()
	if u >= 1.0:
		_zugeschnappt()

## Seitliche Weite der Oeffnung fuer Fortschritt u (0 = zu, 1 = ganz offen)
func _weite(u: float) -> float:
	if u < RUMPF_ANTEIL:
		var a := u / RUMPF_ANTEIL
		return RUMPF * (1.0 - pow(1.0 - a, 1.7))
	return RUMPF + (WEIT - RUMPF) * pow((u - RUMPF_ANTEIL) / (1.0 - RUMPF_ANTEIL), 1.6)

func _nachgluehen() -> void:
	var u := clampf(zeit / NACHGLUEHEN, 0.0, 1.0)
	_setz("p_naht", 2.0 * pow(1.0 - u, 1.6))
	if u >= 1.0:
		_ausziehen()

## Das Licht folgt ihr: kurzer Blitz beim Aufreissen, dann leises goldenes Glimmen
func _licht() -> void:
	var ka := get_viewport().get_camera_3d()
	var brust := _punkt(0.0, (huefte_h + hals_h) * 0.5, 0.0)
	var zu_k := vorn
	if ka:
		zu_k = (ka.global_position - brust).normalized()
	licht.global_position = brust + zu_k * 0.55 + Vector3.UP * 0.15
	var grund := 0.0
	match zustand:
		"auf":
			grund = 0.6 if zeit < NAHT else 0.4
		"offen":
			grund = 0.16 + 0.05 * sin(zeit * 5.5)
		"zu":
			grund = 0.35
		"nach":
			grund = 0.5 * (1.0 - clampf(zeit / NACHGLUEHEN, 0.0, 1.0))
	licht.light_energy = (grund + blitz * 2.4) * randf_range(0.94, 1.06)
	licht.visible = licht.light_energy > 0.01

# ---------------------------------------------------------------- Einzelne Effekte
## Der Moment, in dem die Naht aufplatzt: Splitter fliegen nach links und rechts, Lichtspalt, Wucht
func _aufplatzen() -> void:
	var w := spielerin.get_parent()
	var brust := _punkt(0.0, (huefte_h + hals_h) * 0.5 + 0.04, 0.0)
	TON.spiel("q_bersten", -4.0, 1.38, 0.0)
	TON.spiel("krach", -11.0, 1.55, 0.05)
	TON.spiel("schwung_schwer", -5.0, 0.78, 0.04)
	blitz = 1.0
	spielerin.wucht = maxf(spielerin.wucht, 2.6)
	for s in [-1.0, 1.0]:
		# Ruestungsteile: silbrig, mit etwas Glut, fliegen zur Seite und leicht nach vorn/hinten
		_splitter(brust + rechts * s * 0.08, rechts * s, Color(0.92, 0.90, 0.96), 0.35, 34, 8.5, Vector3(0.10, 0.16, 0.012), 28.0)
		_splitter(brust + rechts * s * 0.06, (rechts * s + oben * 0.25).normalized(), FARBE.c(Color(1.0, 0.72, 0.25)), 1.3, 26, 11.0, Vector3(0.04, 0.09, 0.010), 22.0)
		EFFEKTE.funken(w, brust + rechts * s * 0.05 + vorn * 0.1, (rechts * s + vorn * 0.35).normalized(), WEISS, 16, 12.0, 26.0)
		EFFEKTE.funken(w, brust + rechts * s * 0.05 - vorn * 0.1, (rechts * s - vorn * 0.35).normalized(), GOLD, 18, 10.0, 30.0)
	EFFEKTE.stoss(w, brust, GOLD, 14, 3.0, 0.035)
	EFFEKTE.ring(w, spielerin.modell.global_position + Vector3.UP * 0.06, 2.4, GOLD, 0.45)
	_lichtspalt(brust, 2.4, 0.34, true) # hinter ihr: Gegenlicht, die Brust bleibt sichtbar

## Funken entlang der wandernden Risskanten
func _kantenfunken(delta: float, staerke: float) -> void:
	var sx := clampf(auf, 0.02, 0.21) # an der Brust sieht man die Kante, weiter aussen nur noch an den Armen
	var hh := (huefte_h + hals_h) * 0.5
	spur_l.global_position = _punkt(sx, hh, 0.0)
	spur_r.global_position = _punkt(-sx, hh, 0.0)
	for z in [[spur_l, 1.0], [spur_r, -1.0]]:
		var c: CPUParticles3D = z[0]
		c.global_basis = Basis(rechts * z[1], oben, rechts.cross(oben) * z[1]).orthonormalized()
		c.direction = Vector3(1.0, 0.35, 0.0)
		c.emitting = auf > 0.0 and auf < 0.45 and staerke > 0.0
	funken_takt -= delta
	if funken_takt <= 0.0 and auf > 0.0 and auf < 0.6:
		funken_takt = 0.03
		var s := 1.0 if randf() < 0.5 else -1.0
		var v := 0.12 if randf() < 0.6 else -0.11
		EFFEKTE.funken(spielerin.get_parent(), _punkt(sx * s, lerpf(huefte_h, hals_h, randf()), v), (rechts * s + vorn * signf(v) * 0.4).normalized(), GOLD, int(4 * staerke) + 1, 5.0, 35.0)

func _schild_aus() -> void:
	schild_weg = true
	var sch = ult.schild
	if sch == null or not sch.visible:
		return
	var p: Vector3 = sch.global_transform * sch.get_aabb().get_center() if sch is VisualInstance3D else sch.global_position
	sch.visible = false
	TON.spiel("block", -10.0, 0.85, 0.05)
	var weg := (p - mitte)
	weg = (weg - oben * weg.dot(oben)).normalized()
	_splitter(p, weg, Color(0.80, 0.70, 0.50), 0.6, 18, 5.0, Vector3(0.06, 0.08, 0.012), 50.0)
	EFFEKTE.stoss(spielerin.get_parent(), p, GOLD, 18, 2.2, 0.04)
	_lichtspalt(p, 1.0, 0.25)

func _schild_an() -> void:
	schild_weg = false
	var sch = ult.schild
	if sch == null:
		return
	sch.visible = true
	var p: Vector3 = sch.global_transform * sch.get_aabb().get_center() if sch is VisualInstance3D else sch.global_position
	TON.spiel("block", -11.0, 1.25, 0.05)
	EFFEKTE.stoss(spielerin.get_parent(), p, GOLD, 16, 1.8, 0.04)
	_lichtspalt(p, 1.0, 0.22)

## Die Kanten treffen sich in der Mitte: Naht leuchtet hell auf, Funken spritzen nach vorn und hinten
func _zugeschnappt() -> void:
	zustand = "nach"
	zeit = 0.0
	auf = -0.2
	_setz("p_auf", auf)
	_setz("p_rand", 0.0)
	_setz("p_taille", 0.0)
	_setz("p_biegen", 0.0)
	_setz("p_naht", 2.0)
	_setz("p_naht_lang", 1.0)
	for m in haut_mats:
		m.set_shader_parameter("glanz", 0.0)
	spur_l.emitting = false
	spur_r.emitting = false
	if schild_weg:
		_schild_an()
	blitz = 0.4
	var w := spielerin.get_parent()
	TON.spiel("block", -6.0, 1.2, 0.03)
	TON.spiel("e_aufprall", -12.0, 1.6, 0.05)
	for v in [0.13, -0.12]:
		EFFEKTE.funken(w, _punkt(0.0, (huefte_h + hals_h) * 0.5, v), vorn * signf(v), WEISS, 14, 6.0, 55.0)
	_lichtspalt(_punkt(0.0, (huefte_h + hals_h) * 0.5 + 0.04, 0.0), 1.1, 0.24)
	spielerin.wucht = maxf(spielerin.wucht, 1.0)

## Ruestungssplitter, die in eine Richtung wegfliegen
func _splitter(p: Vector3, r: Vector3, f: Color, glut: float, menge: int, tempo: float, g: Vector3, streu: float) -> void:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 0.92
	c.amount = menge
	c.lifetime = 1.3
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.05, 0.22, 0.12)
	c.direction = Vector3(1, 0, 0)
	c.spread = streu
	c.initial_velocity_min = tempo * 0.35
	c.initial_velocity_max = tempo
	c.gravity = Vector3(0, -8.0, 0)
	c.damping_min = 2.0
	c.damping_max = 5.0
	c.set_particle_flag(CPUParticles3D.PARTICLE_FLAG_ALIGN_Y_TO_VELOCITY, true)
	c.angular_velocity_min = -720.0
	c.angular_velocity_max = 720.0
	var ku := Curve.new()
	ku.add_point(Vector2(0, 1)); ku.add_point(Vector2(0.6, 0.85)); ku.add_point(Vector2(1, 0))
	c.scale_amount_curve = ku
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.2
	var m := StandardMaterial3D.new()
	m.albedo_color = f
	m.metallic = 0.8
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = FARBE.c(Color(1.0, 0.66, 0.25))
	m.emission_energy_multiplier = glut * 2.5
	var b := PrismMesh.new()
	b.size = g
	b.material = m
	c.mesh = b
	spielerin.get_parent().add_child(c)
	# lokale x-Achse = Flugrichtung
	var y := oben if absf(r.dot(oben)) < 0.95 else vorn
	var z := r.cross(y).normalized()
	c.global_transform = Transform3D(Basis(r.normalized(), z.cross(r).normalized(), z), p)
	c.emitting = true
	c.finished.connect(c.queue_free)

## Lichtspalt: ein senkrechter heller Strich, der sich zur Seite hin aufzieht und verglimmt (schaut zur Kamera)
func _lichtspalt(p: Vector3, g: float, dauer: float, hinter := false) -> void:
	var k := get_viewport().get_camera_3d()
	if k == null:
		return
	var m := EFFEKTE._shader("power_spalt", """uniform float t = 0.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; float s = 1.0 - pow(1.0 - t, 3.0);
	float breit = 0.015 + 0.55 * s; float hoch = 0.25 + 0.75 * sqrt(t);
	float senk = exp(-abs(q.x) / (0.010 + 0.03 * s)) * smoothstep(hoch, hoch * 0.3, abs(q.y)) * (1.0 - s * 0.7);
	float fluegel = exp(-abs(q.y) * (14.0 - 8.0 * s)) * smoothstep(breit, breit * 0.2, abs(q.x)) * 0.8;
	float kern = exp(-dot(q, q) * mix(70.0, 14.0, s)) * 1.4;
	float f = senk * 1.6 + fluegel + kern;
	ALBEDO = mix(vec3(1.0, 0.50, 0.10) * 1.3, vec3(1.0, 0.92, 0.78) * 1.9, clamp(f - 0.35, 0.0, 1.0));
	ALPHA = clamp(f * 0.8 * pow(clamp(1.0 - t, 0.0, 1.0), 1.8), 0.0, 1.0) * smoothstep(1.0, 0.8, max(abs(q.x), abs(q.y)));
}""")
	var i := EFFEKTE._platte(spielerin.get_parent(), Vector2(g, g), m, false)
	# ein Stueck vor ihr, damit der Spalt nicht im Koerper verschwindet
	var b := k.global_basis.orthonormalized()
	i.global_transform = Transform3D(b, p + (k.global_position - p).normalized() * (-0.45 if hinter else 0.35))
	EFFEKTE._ablauf(i, m, dauer)