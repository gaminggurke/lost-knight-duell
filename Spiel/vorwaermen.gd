extends Node
## Vorwaermen gegen Ruckler: Beim Spielstart (noch vor dem ersten Bild des Hauptmenues) wird alles, was die grossen
## Attacken zeigen (Q, E, X, Adler, Treffer, Lichtstaebe, Tarnung), einmal gezeichnet. Godot uebersetzt Shader und
## baut die Grafik-Pipelines erst beim ersten Zeichnen; ohne Vorwaermen geschah das mitten im Kampf (Haenger bis
## mehrere hundert Millisekunden, beim allerersten Start Sekunden).
## Ablauf: Je Figur (Ritterin gold, Daemonin violett, Frostschuetzin eisblau, Flammenschuetzin feuerrot) entsteht eine unsichtbare Probe-Figur mit allen Effekten. Von allem,
## was gezeichnet werden kann, kommt eine winzige Kopie (gleiches Material, gleiches Netzformat) mitten in den Koerper
## der Menuefigur: unter einem Pixel gross und vom Koerper verdeckt, also nicht zu sehen. Nach wenigen Bildern ist alles
## wieder weg. Godot merkt sich Uebersetzungen und Pipelines je Shader-Code, darum profitieren auch die spaeter gebauten
## Figuren (eigene Figur nach dem Wechsel, Uebungsgegner, Netz-Gegnerin) davon.

const SPIELERIN := preload("res://spielerin.gd")
const EFFEKTE := preload("res://effekte.gd")
const FARBE := preload("res://farbe.gd")
const PFEIL := preload("res://pfeil.gd")
const KLEIN := 0.0002 # Massstab der Kopien (70 m hohe Lichtsaeule -> 1,4 cm, alles im Koerper der Menuefigur)
static var bilder := 3 # so viele Bilder bleiben die Kopien stehen (Test: laenger)

static var fertig := false # einmal je Programmstart
static var aus := false # fuer Messungen (Quellen/bau/test_ruckler.gd)
static var dauer_ms := 0.0 # Aufbauzeit (ohne das Zeichnen)
static var zeiten := {} # Aufbauzeit je Teil in ms (fuer Messungen)

var lager: Node3D # unsichtbar und angehalten: Probe-Figuren und ihre Effekte, nur Quelle fuer die Kopien
var buehne: Node3D # sichtbar, winzig, angehalten
var _klein_netz := {} # Original-Grundform -> winzige Grundform
var _gesehen := {} # schon gezeigte Kombinationen aus Shader (bzw. Material), Netzformat und Zeichenart

## Aufbauen und nach einigen Bildern wieder abraeumen. p: Punkt mitten im Koerper der Menuefigur
func starten(p: Vector3) -> void:
	if fertig or aus:
		queue_free()
		return
	fertig = true
	var t0 := Time.get_ticks_usec()
	var welt := get_parent() as Node3D
	lager = Node3D.new()
	lager.name = "VorwaermenLager"
	lager.visible = false
	lager.process_mode = Node.PROCESS_MODE_DISABLED
	welt.add_child(lager)
	lager.global_position = p
	buehne = Node3D.new()
	buehne.name = "VorwaermenBuehne"
	buehne.process_mode = Node.PROCESS_MODE_DISABLED
	welt.add_child(buehne)
	buehne.global_position = p
	buehne.scale = Vector3.ONE * KLEIN
	var eigen: bool = SPIELERIN.FIGUREN[SPIELERIN.figur].get("violett", false)
	var eigen_ton: String = SPIELERIN.FIGUREN[SPIELERIN.figur].get("ton", "")
	for art in SPIELERIN.FIGUREN:
		var t1 := Time.get_ticks_usec()
		_figur(String(art), p)
		zeiten[art] = (Time.get_ticks_usec() - t1) / 1000.0
	FARBE.violett = eigen
	FARBE.ton = eigen_ton
	_adler(welt.get_node_or_null("Adler"), p)
	# Alles, was im Lager entstanden ist (Effekte der Figuren, Splitter, Funken, Lichtstaebe ...), als Kopie zeigen
	for g: GeometryInstance3D in lager.find_children("*", "GeometryInstance3D", true, false):
		_kopie(g)
	for l: Light3D in buehne.find_children("*", "Light3D", true, false):
		l.visible = false
	# Weder Schatten noch Raumlicht (SDFGI): sonst rechnet Godot Schatten und indirektes Licht der Umgebung mit den
	# Kopien neu, das gab feine Unterschiede im Menuebild
	for g: GeometryInstance3D in buehne.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	dauer_ms = (Time.get_ticks_usec() - t0) / 1000.0
	for i in bilder:
		await get_tree().process_frame
	buehne.queue_free()
	lager.queue_free()
	queue_free()

## Probe-Figur einer Art: alle Effekte anlegen, Koerper in allen Materialsaetzen zeigen
func _figur(art: String, p: Vector3) -> void:
	var fig := CharacterBody3D.new()
	fig.set_script(SPIELERIN)
	fig.name = "Probe_" + art
	fig.art = art
	fig.puppe = true # keine eigene Kamera
	fig.process_mode = Node.PROCESS_MODE_DISABLED
	lager.add_child(fig)
	fig.remove_from_group("gegner")
	fig.collision_layer = 0
	fig.collision_mask = 0
	FARBE.fuer(fig)
	# Effekte, die erst im Kampf entstehen (landen im Lager, weil die Figur dort steht)
	var c := FARBE.c(Color(1.0, 0.70, 0.25))
	var g := Vector3(0.05, 0.10, 0.01)
	EFFEKTE.stoss(lager, p, c, 4, 1.0, 0.05, true)
	EFFEKTE.stoss(lager, p, c, 4, 1.0, 0.05, false)
	EFFEKTE.ring(lager, p, 1.0, c)
	EFFEKTE.risse(lager, p, 1.0)
	EFFEKTE.krater(lager, p)
	EFFEKTE.schnitt(lager, p, Vector3.RIGHT, 1.0)
	EFFEKTE.funken(lager, p, Vector3.UP, c, 4)
	EFFEKTE.spritzer(lager, p, Vector3.UP, 4)
	var u = fig.ult_effekt
	u._splitter(p, c, 0.25, 4, 1.0, g)
	u._staub(4, 1.0, 1.0, p, 1.0)
	u._stern(p, 1.0, 0.3)
	var pw = fig.power_effekt
	if pw.geht:
		pw._splitter(p, Vector3.UP, c, 1.0, 4, 1.0, g, 30.0)
		pw._lichtspalt(p, 1.0, 0.3)
	lager.add_child(fig._stachel_bauen())
	fig._stachel_welle(p, Vector3.UP, 1.0, true)
	if fig.bogen:
		# Bogenschuetzinnen: fliegende Pfeile (Leuchtstreifen, Eis, Feuer, Gold) und die Nachbilder des Dashes
		for a: String in ["", "eis", "feuer", "gold"]:
			var pf := PFEIL.new()
			lager.add_child(pf)
			pf.starten(fig, p, Vector3.FORWARD, a, 0, 0, false, fig.bogen.x_netze.get(a, fig.bogen.pfeil_netz))
		var geist := ShaderMaterial.new()
		geist.shader = fig.bogen._geist_shader()
		for x: MeshInstance3D in fig.modell.find_children("*", "MeshInstance3D", true, false):
			if x.mesh and x.mesh.get_surface_count() > 0 and x.visible:
				var mats := []
				mats.resize(x.mesh.get_surface_count())
				mats.fill(geist)
				_koerper(x.mesh, mats, null, 0.0)
				break
		# Goldpfeil (Q): Seidenfetzen, Bluetenblaetter und Glut beim Zerspringen (Staub, Aura und Licht haengen schon an der Figur)
		if fig.bogen_ult:
			fig.bogen_ult.vorwaermen(lager, p)
	# Baender, die erst im Kampf Punkte bekommen (Schwertspur, Blitze der Ult)
	_band(fig.spur.material_override, true, false)
	_band(u.blitze.material_override, false, true)
	# Koerper: feste Kopien jedes Netzes (ohne Knochen) mit allen Materialsaetzen, die im Kampf vorkommen
	var blitz := ShaderMaterial.new()
	blitz.shader = SPIELERIN._glut()
	for x: MeshInstance3D in fig.modell.find_children("*", "MeshInstance3D", true, false):
		if x.mesh == null or x.mesh.get_surface_count() == 0:
			continue
		var jetzt := []
		for i in x.mesh.get_surface_count():
			jetzt.append(x.get_surface_override_material(i))
		if art != SPIELERIN.figur or not x.visible:
			_koerper(x.mesh, jetzt, null, 0.0) # normal (bei Ult-Koerper und -Rest: Materialien der Ult)
		_koerper(x.mesh, jetzt, blitz, 0.0) # Treffer-Aufleuchten
		_koerper(x.mesh, jetzt, null, 0.5) # Tarnung der Daemonin (durchsichtig)
	if u.verwandlung:
		for x: MeshInstance3D in u.huelle:
			_koerper(x.mesh, x.get_meta("ult"), null, 0.0) # Ruestung in der Ult
	for n: Array in pw.netze:
		_koerper((n[0] as MeshInstance3D).mesh, n[1], null, 0.0) # X der Ritterin: Ruestung reisst auf, Ult-Koerper
	# Eis- und Feuerpfeil (zustand.gd): Kleidung mit Eis-, Brand- und Nahtkante, Eishuelle, Kristalle, Flammen, Splitter
	var zf = fig.zustand_fx
	if zf:
		for e: Array in zf.vorwaermen_liste():
			_koerper(e[0], e[1], null, 0.0)
		for g2: GeometryInstance3D in zf.vorwaermen_teilchen():
			lager.add_child(g2)

## Feste Kopie eines Koerperteils mit den Materialien "mats" (je Flaeche, null = eigenes Material des Netzes)
func _koerper(m: Mesh, mats: Array, overlay: Material, durchsichtig: float) -> void:
	# Nur zeigen, wenn mindestens eine Flaeche etwas Neues bringt (gleicher Shader und gleiches Netzformat
	# brauchen Godot nur einmal)
	var neu := false
	for i in m.get_surface_count():
		var mat: Material = mats[i] if i < mats.size() and mats[i] else m.surface_get_material(i)
		var s: Object = mat
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
			s = (mat as ShaderMaterial).shader
		var am := m as ArrayMesh # Grundformen haben alle dasselbe Format
		var k := [s.get_instance_id() if s else 0, am.surface_get_format(i) if am else -1, am.surface_get_primitive_type(i) if am else -1, overlay != null, durchsichtig > 0.0]
		if not _gesehen.has(k):
			_gesehen[k] = true
			neu = true
	if not neu:
		return
	var d := MeshInstance3D.new()
	d.mesh = m
	for i in mini(mats.size(), m.get_surface_count()):
		if mats[i]:
			d.set_surface_override_material(i, mats[i])
	d.material_overlay = overlay
	d.transparency = durchsichtig
	buehne.add_child(d)

## Adler: goldener Angriff (Gold-Haut, Glut, Flammen, Spuren, Einschlag-Effekte)
func _adler(a: Node, p: Vector3) -> void:
	if a == null or a.netz == null:
		return
	var vorher := a.get_children()
	a._stern(p, 1.0, 0.3)
	a._kugelwelle(p, 1.0, 0.3)
	a._ring_senkrecht(p, Vector3.UP, 1.0, 0.3)
	a._funken_kugel(p, 4, 1.0)
	a._federn(p, Vector3.UP, 4, 1.0, 1.0)
	a._splitter(p, Vector3.UP, 4)
	a._feuerball(p, Vector3.UP)
	for n in a.get_children():
		if not n in vorher:
			n.reparent(lager, true)
	EFFEKTE.funken(lager, p, Vector3.UP, Color(1.0, 0.78, 0.3), 4)
	for f: CPUParticles3D in a.flammen:
		_kopie(f)
	for s: Array in a.spuren:
		_band(s[0].material_override, true, true)
	for haut: Material in [null, a.gold_haut]:
		var mi := MeshInstance3D.new()
		mi.mesh = a.netz.mesh
		mi.material_override = haut
		mi.material_overlay = a.glut if haut else null
		buehne.add_child(mi)

## Winzige Kopie eines Effekts: gleiches Material, gleiche Netzart (Grundformen durch eine winzige Grundform ersetzt,
## weil Billboard-Shader den Massstab des Knotens nicht beachten)
func _kopie(g: GeometryInstance3D) -> void:
	var n: GeometryInstance3D
	if g is CPUParticles3D:
		var c := g as CPUParticles3D
		if c.mesh == null:
			return
		n = _viele(c.mesh, MultiMesh.TRANSFORM_3D, true, true, c.material_override)
	elif g is MultiMeshInstance3D:
		var alt: MultiMesh = (g as MultiMeshInstance3D).multimesh
		if alt == null or alt.mesh == null:
			return
		n = _viele(alt.mesh, alt.transform_format, alt.use_colors, alt.use_custom_data, g.material_override)
	elif g is MeshInstance3D:
		var x := g as MeshInstance3D
		var m: Mesh = x.mesh
		if m == null or m is ImmediateMesh or m.get_surface_count() == 0:
			return # leere Baender: siehe _band
		var mi := MeshInstance3D.new()
		mi.mesh = _klein(m)
		mi.material_override = x.material_override
		mi.material_overlay = x.material_overlay
		for i in mini(m.get_surface_count(), mi.mesh.get_surface_count()):
			if x.get_surface_override_material(i):
				mi.set_surface_override_material(i, x.get_surface_override_material(i))
		n = mi
	else:
		return
	n.cast_shadow = g.cast_shadow
	n.transparency = g.transparency
	buehne.add_child(n)

func _viele(m: Mesh, art: MultiMesh.TransformFormat, farben: bool, daten: bool, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = art
	mm.use_colors = farben
	mm.use_custom_data = daten
	mm.mesh = _klein(m)
	mm.instance_count = 1
	if art == MultiMesh.TRANSFORM_3D:
		mm.set_instance_transform(0, Transform3D.IDENTITY)
	else:
		mm.set_instance_transform_2d(0, Transform2D.IDENTITY)
	if farben:
		mm.set_instance_color(0, Color(1, 1, 1, 0))
	if daten:
		mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	return mi

## Grundformen (Quad, Kugel, Kiste, ...) haben alle dasselbe Netzformat: winzige Ebene mit demselben Material
func _klein(m: Mesh) -> Mesh:
	if not m is PrimitiveMesh:
		return m
	if not _klein_netz.has(m):
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.001
		q.material = (m as PrimitiveMesh).material
		_klein_netz[m] = q
	return _klein_netz[m]

## Band ohne Punkte (ImmediateMesh): ein winziges Stueck mit derselben Zeichenart (Streifen oder Dreiecke, mit/ohne Farbe)
func _band(mat: Material, streifen: bool, farbe: bool) -> void:
	if mat == null:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP if streifen else Mesh.PRIMITIVE_TRIANGLES)
	for i in (4 if streifen else 3):
		if farbe:
			im.surface_set_color(Color(1, 1, 1, 0))
		var e := Vector2(i % 2, floori(i / 2.0))
		im.surface_set_uv(e)
		im.surface_add_vertex(Vector3(e.x, e.y, 0.0) * 0.001)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	buehne.add_child(mi)
