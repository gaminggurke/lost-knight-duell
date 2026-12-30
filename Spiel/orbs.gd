extends Node3D
## Orbs auf der Karte: goldene gehoeren zur Ritterin, violette zur Daemonenkoenigin, eisblaue zur Frostschuetzin,
## feuerrote zur Flammenschuetzin. Im Duell liegen nur die Farben der beiden Kaempferinnen (je 4, gleiche Figur: 8).
## Ein Orb der eigenen Farbe laedt die Ult (5 Stueck noetig), einer der fremden Farbe verletzt.
## Bogenschuetzinnen sammeln, indem sie einen Orb ihrer Farbe abschiessen (pfeil). Kommen sie naeher als 6 m,
## verblassen die Orbs auf ihrem Bildschirm und lassen sich nicht beruehren (also auch kein Schaden).
## Gesammelte Orbs erscheinen nach kurzer Zeit an einer neuen, zufaelligen Stelle.
## Online-Duell (sync gesetzt): Der Host setzt alle Orbs und entscheidet, wer einen bekommt. Der Gast fragt an,
## der Host bestaetigt, dann verschwindet der Orb auf beiden Seiten. Ein Orb der fremden Farbe verletzt nur
## die, die ihn einsammelt (auf ihrer eigenen Seite).

const TON := preload("res://ton.gd")
const JE_FARBE := 4 # so viele Orbs jeder Farbe liegen gleichzeitig auf der Karte
const NEU_NACH := 6.0 # Sekunden, bis ein gesammelter Orb woanders neu erscheint
const SCHADEN := 15
const HOEHE := 1.0 # schwebt so hoch ueber dem Boden
const ABSTAND := 6.0 # Mindestabstand zur Spielerin und zu anderen Orbs beim Erscheinen
const KARTEN := preload("res://karten.gd") # Spielfeld der aktiven Karte
const FARBEN := {"gold": Color(1.0, 0.70, 0.20), "violett": Color(0.66, 0.28, 1.0), "eis": Color(0.42, 0.82, 1.0), "feuer": Color(1.0, 0.30, 0.10)}
const NAMEN := {"gold": ["goldene", "Goldene"], "violett": ["violette", "Violette"], "eis": ["eisblaue", "Eisblaue"], "feuer": ["feuerrote", "Feuerrote"]}
const NAH := 6.0 # Bogenschuetzinnen: so nah verblassen die Orbs
const PFEIL_RADIUS := 0.42 # so nah muss ein Pfeil am Orb vorbei

const HUELLE := """shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform float staerke = 1.0;
void fragment() {
	float r = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = farbe.rgb * (pow(r, 2.5) * 1.2 + pow(1.0 - r, 3.0) * 0.6) * staerke;
}"""
const KERN := """shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
void fragment() {
	float r = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(farbe.rgb, vec3(1.0), 0.55 * r) * (2.2 + 1.2 * r);
}"""
const STRAHL := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	float k = smoothstep(4.0, -4.0, h) * abs(dot(NORMAL, VIEW));
	ALBEDO = farbe.rgb * k * (0.55 + 0.15 * sin(TIME * 3.0 + h));
}"""

var orbs: Array[Dictionary] = [] # {knoten, farbe, boden, phase, id}
var warten: Array = [] # [farbe, restzeit]
var _netz := {}
var sync: Node = null # Online-Duell (sync.gd), sonst null
var _naechste_id := 0

## Im Online-Duell setzt nur der Host Orbs
func _setzt_selbst() -> bool:
	return sync == null or sync.host

func _ready() -> void:
	for f in FARBEN:
		var h := ShaderMaterial.new()
		h.shader = _shader(HUELLE)
		h.set_shader_parameter("farbe", FARBEN[f])
		var k := ShaderMaterial.new()
		k.shader = _shader(KERN)
		k.set_shader_parameter("farbe", FARBEN[f])
		var s := ShaderMaterial.new()
		s.shader = _shader(STRAHL)
		s.set_shader_parameter("farbe", FARBEN[f])
		var p := StandardMaterial3D.new()
		p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		p.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		p.vertex_color_use_as_albedo = true
		var rund := GradientTexture2D.new() # weicher runder Funke statt Quadrat
		rund.fill = GradientTexture2D.FILL_RADIAL
		rund.fill_from = Vector2(0.5, 0.5)
		rund.fill_to = Vector2(1.0, 0.5)
		var rg := Gradient.new()
		rg.set_color(0, Color(1, 1, 1, 1))
		rg.set_color(1, Color(1, 1, 1, 0))
		rund.gradient = rg
		p.albedo_texture = rund
		_netz[f] = {"huelle": h, "kern": k, "strahl": s, "funke": p}
	zuruecksetzen()

var _shader_cache := {}
func _shader(code: String) -> Shader:
	if not _shader_cache.has(code):
		var s := Shader.new()
		s.code = code
		_shader_cache[code] = s
	return _shader_cache[code]

## Neue Runde: alle Orbs weg, dann erscheinen sie kurz nacheinander neu
func zuruecksetzen() -> void:
	for o in orbs:
		o.knoten.queue_free()
	orbs.clear()
	warten.clear()
	if sync and sync.host:
		sync.orbs_leeren()
	var n := 0
	for f in _farben():
		for i in JE_FARBE:
			warten.append([f, 0.3 + n * 0.25])
			n += 1

## Farben dieses Duells: je Kaempferin ihre Farbe (gleiche Figur: doppelt so viele dieser Farbe).
## Ohne Gegnerin (Hauptmenue) die eigene und eine zweite.
func _farben() -> Array:
	var l: Array = []
	var s := _spielerin()
	if s and s.has_method("orb_farbe"):
		l.append(s.orb_farbe())
	if is_inside_tree():
		for g in get_tree().get_nodes_in_group("gegner"):
			if g.has_method("orb_farbe") and g.get_parent() == get_parent():
				l.append(g.orb_farbe()) # online mit bis zu vier: jede Kaempferin bringt ihre Farbe mit
	if l.size() < 2:
		var e: String = l[0] if not l.is_empty() else "gold"
		l = [e, "violett" if e == "gold" else "gold"]
	return l

func _spielerin() -> Node:
	return get_parent().get_node_or_null("Spielerin")

func _physics_process(delta: float) -> void:
	var s := _spielerin()
	# Neue Orbs setzen
	for w in warten.duplicate():
		if not _setzt_selbst():
			break
		w[1] -= delta
		if w[1] <= 0.0:
			var p = _platz(s)
			if p == null:
				w[1] = 0.25
			else:
				warten.erase(w)
				_neu(w[0], p)
	if s == null or not s.lebt() or not s.steuerbar or s.get("bogen") != null:
		return # Bogenschuetzinnen beruehren keine Orbs (sie schiessen sie ab)
	# Einsammeln: Orb in Reichweite der Spielerin
	var fuss: Vector3 = s.global_position
	var eigen: String = s.orb_farbe()
	for o in orbs.duplicate():
		var p: Vector3 = o.knoten.global_position
		var d := Vector2(p.x - fuss.x, p.z - fuss.z).length()
		if d > 0.85 or p.y < fuss.y - 0.3 or p.y > fuss.y + 2.0:
			continue
		if not _setzt_selbst():
			# Gast: beim Host anfragen (nur wenn der Orb jetzt auch etwas bewirken wuerde)
			var geht: bool = (s.ult_zeit <= 0.0 and s.ult_ladung < s.ULT_ORBS) if o.farbe == eigen else (s.schutz <= 0.0 and s.treffer_schutz <= 0.0)
			if geht and not o.get("angefragt", false):
				o.angefragt = true
				sync.orb_anfragen(o.id)
			continue
		if o.farbe == eigen:
			if s.orb():
				_weg(o, true)
		elif s.treffer(p, SCHADEN) != "nichts":
			_weg(o, false)

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var s := _spielerin()
	var schuetzin: bool = s != null and s.get("bogen") != null
	for o in orbs:
		var n: Node3D = o.knoten
		n.position.y = o.boden + HOEHE + sin(t * 2.2 + o.phase) * 0.12
		n.get_child(0).rotation.y += delta * 1.4
		var k := 1.0
		if schuetzin:
			k = smoothstep(NAH - 0.8, NAH + 0.6, n.global_position.distance_to(s.global_position + Vector3.UP))
		_sicht(o, k)
		var l: OmniLight3D = n.get_node("Licht")
		l.light_energy = (1.4 + 0.3 * sin(t * 4.0 + o.phase)) * k

## Orb ein- bzw. ausblenden (Bogenschuetzinnen in der Naehe), k = 1 voll sichtbar
func _sicht(o: Dictionary, k: float) -> void:
	if absf(float(o.get("sicht", 1.0)) - k) < 0.005:
		return
	o.sicht = k
	for m: GeometryInstance3D in o.teile:
		m.transparency = 1.0 - k
		m.visible = k > 0.01
	o.funken.visible = k > 0.3

## Ein Pfeil fliegt von a nach b: trifft er einen Orb in der Farbe der Schuetzin, sammelt sie ihn ein (Antwort true,
## der Pfeil verpufft). Durch Orbs der fremden Farbe fliegt er hindurch. Es sammeln die eigene Spielerin und im
## Training die Uebungsgegnerin (online gibt es keine).
func pfeil(a: Vector3, b: Vector3, schuetzin: Node) -> bool:
	if schuetzin == null or not schuetzin.lebt() or not (schuetzin == _spielerin() or (sync == null and schuetzin.get("puppe"))):
		return false
	var eigen: String = schuetzin.orb_farbe()
	for o in orbs:
		if o.farbe != eigen:
			continue
		var p: Vector3 = o.knoten.global_position
		if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) > PFEIL_RADIUS:
			continue
		if schuetzin.ult_zeit > 0.0 or schuetzin.ult_ladung >= schuetzin.ULT_ORBS:
			return false # Ult schon voll: der Pfeil fliegt durch
		if not _setzt_selbst():
			# Gast: beim Host anfragen
			if not o.get("angefragt", false):
				o.angefragt = true
				sync.orb_anfragen(o.id)
			return true
		if schuetzin.orb():
			_weg(o, true)
			return true
		return false
	return false

## Naechster Orb dieser Farbe (Uebungsgegnerin), Vector3.INF wenn keiner naeher als weit
func naechster(farbe: String, von: Vector3, weit: float) -> Vector3:
	var beste := Vector3.INF
	var bd := weit
	for o in orbs:
		if o.farbe != farbe:
			continue
		var p: Vector3 = o.knoten.global_position
		var d := p.distance_to(von)
		if d < bd:
			bd = d
			beste = p
	return beste

## Zufaellige freie Stelle auf begehbarem Boden (Strahl von oben)
func _platz(s: Node):
	var raum := get_world_3d().direct_space_state
	for versuch in 10:
		var zp := KARTEN.zufall()
		if KARTEN.zum_rand(zp) < 0.8:
			continue
		var x := zp.x
		var z := zp.z
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 30.0, z), Vector3(x, -6.0, z), 1)
		if s is CollisionObject3D:
			q.exclude = [s.get_rid()]
		var h := raum.intersect_ray(q)
		if h.is_empty() or h.normal.y < 0.85 or h.position.y < -0.5 or h.position.y > float(KARTEN.k().orb_hoehe):
			continue
		var p: Vector3 = h.position
		# Platz fuer den Orb: keine Wand direkt daneben
		var frei := true
		for r in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var q2 := PhysicsRayQueryParameters3D.create(p + Vector3.UP * HOEHE, p + Vector3.UP * HOEHE + r * 0.7)
			if not raum.intersect_ray(q2).is_empty():
				frei = false
				break
		if not frei:
			continue
		if s and Vector2(p.x - s.global_position.x, p.z - s.global_position.z).length() < ABSTAND:
			continue
		var nah := false
		for o in orbs:
			if o.knoten.global_position.distance_to(p + Vector3.UP * HOEHE) < ABSTAND:
				nah = true
				break
		if not nah:
			return p
	return null

func _neu(farbe: String, p: Vector3, id := -1) -> void:
	if id < 0:
		_naechste_id += 1
		id = _naechste_id
		if sync:
			sync.orb_neu(id, farbe, p)
	var n := Node3D.new()
	add_child(n)
	n.global_position = p + Vector3.UP * HOEHE
	var c: Color = FARBEN[farbe]
	var dreh := Node3D.new()
	n.add_child(dreh)
	var kern := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.12
	km.height = 0.24
	kern.mesh = km
	kern.material_override = _netz[farbe].kern
	kern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dreh.add_child(kern)
	var huelle := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.34
	hm.height = 0.68
	huelle.mesh = hm
	huelle.material_override = _netz[farbe].huelle
	huelle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dreh.add_child(huelle)
	# Lichtsaeule, damit man die Orbs auf der grossen Karte findet
	var strahl := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.025
	sm.bottom_radius = 0.07
	sm.height = 8.0
	sm.radial_segments = 12
	strahl.mesh = sm
	strahl.position.y = 4.0 - HOEHE
	strahl.material_override = _netz[farbe].strahl
	strahl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(strahl)
	var l := OmniLight3D.new()
	l.name = "Licht"
	l.light_color = c
	l.light_energy = 1.4
	l.omni_range = 3.5
	n.add_child(l)
	var f := CPUParticles3D.new()
	f.amount = 14
	f.lifetime = 1.3
	var fm := QuadMesh.new()
	fm.size = Vector2(0.08, 0.08)
	fm.material = _netz[farbe].funke
	f.mesh = fm
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.32
	f.direction = Vector3.UP
	f.spread = 25.0
	f.initial_velocity_min = 0.2
	f.initial_velocity_max = 0.6
	f.gravity = Vector3(0, 0.4, 0)
	f.color = Color(c.r * 2.0, c.g * 2.0, c.b * 2.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	f.color_ramp = g
	n.add_child(f)
	n.scale = Vector3.ONE * 0.01
	create_tween().tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	orbs.append({"knoten": n, "farbe": farbe, "boden": p.y, "phase": randf() * TAU, "id": id, "teile": [kern, huelle, strahl], "funken": f})

## Orb verschwindet mit einem Lichtstoss und kommt spaeter woanders wieder
func _weg(o: Dictionary, eigen: bool) -> void:
	orbs.erase(o)
	if _setzt_selbst():
		warten.append([o.farbe, NEU_NACH])
		if sync:
			sync.orb_weg(o.id)
	_weg_zeigen(o, eigen)

func _weg_zeigen(o: Dictionary, eigen: bool) -> void:
	var n: Node3D = o.knoten
	var c: Color = FARBEN[o.farbe]
	var p := n.global_position
	n.queue_free()
	var b := Node3D.new()
	add_child(b)
	b.global_position = p
	var f := CPUParticles3D.new()
	f.one_shot = true
	f.explosiveness = 1.0
	f.amount = 46
	f.lifetime = 0.8
	var fm := QuadMesh.new()
	fm.size = Vector2(0.11, 0.11)
	fm.material = _netz[o.farbe].funke
	f.mesh = fm
	f.direction = Vector3.UP
	f.spread = 180.0
	f.initial_velocity_min = 2.0
	f.initial_velocity_max = 5.0
	f.damping_min = 4.0
	f.damping_max = 6.0
	f.gravity = Vector3(0, 1.0, 0)
	f.color = Color(c.r * 2.5, c.g * 2.5, c.b * 2.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	f.color_ramp = g
	b.add_child(f)
	f.emitting = true
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 6.0
	l.omni_range = 5.0
	b.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.5)
	tw.tween_interval(0.6)
	tw.tween_callback(b.queue_free)
	if eigen:
		TON.spiel("seele", -4.0, 1.25, 0.04)
# ---------------------------------------------------------------- Online-Duell
func _orb(id: int):
	for o in orbs:
		if o.id == id:
			return o
	return null

## Gast: der Host hat einen Orb gesetzt
func netz_neu(id: int, farbe: String, p: Vector3) -> void:
	if _orb(id) == null:
		_neu(farbe, p, id)

## Gast: der Orb ist weg (der Host hat ihn genommen oder ihn der Gegnerin gegeben)
func netz_weg(id: int) -> void:
	var o = _orb(id)
	if o:
		_weg(o, false)

## Gast: neue Runde, alle Orbs weg
func netz_leeren() -> void:
	for o in orbs:
		o.knoten.queue_free()
	orbs.clear()
	warten.clear()

## Host: der Gast will diesen Orb. Antwort: bekommt er ihn?
func netz_vergeben(id: int) -> bool:
	var o = _orb(id)
	if o == null:
		return false
	orbs.erase(o)
	warten.append([o.farbe, NEU_NACH])
	_weg_zeigen(o, false)
	return true

## Gast: der Host hat den Orb bestaetigt, jetzt wirkt er auf die eigene Figur
func netz_bekommen(id: int) -> void:
	var o = _orb(id)
	var s := _spielerin()
	if o == null or s == null:
		return
	if o.farbe == s.orb_farbe():
		s.orb()
		_weg(o, true)
	else:
		s.treffer(o.knoten.global_position, SCHADEN)
		_weg(o, false)
