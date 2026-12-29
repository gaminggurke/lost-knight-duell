extends SceneTree
## Prueft, ob das Vorwaermen im Hauptmenue zu sehen ist: Bild mit den winzigen Kopien gegen Bild ohne (Spiel angehalten).
## Aufruf: ... -s ../Quellen/bau/test_vorwaermen_bild.gd -- [figur] [karte]
## Ausgabe: Zahl der Pixel mit Unterschied, dazu als Vergleich zwei Bilder ganz ohne Aenderung.
func _initialize() -> void:
	run()

func diff(a: Image, b: Image, name: String) -> void:
	var n := 0
	var hoechst := 0.0
	var box := Rect2i()
	for y in range(0, a.get_height()):
		for x in range(0, a.get_width()):
			var d := a.get_pixel(x, y) - b.get_pixel(x, y)
			var w := maxf(absf(d.r), maxf(absf(d.g), absf(d.b)))
			hoechst = maxf(hoechst, w)
			if w > 0.02:
				n += 1
				box = Rect2i(x, y, 1, 1) if box.size == Vector2i.ZERO else box.expand(Vector2i(x, y))
	print("T: %s: %d Pixel anders (>2 %%), groesster Unterschied %.3f, Bereich %s" % [name, n, hoechst, box])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	load("res://spielerin.gd").figur = args[0] if args.size() > 0 else "ritterin"
	load("res://karten.gd").fest = args[1] if args.size() > 1 else "ruinen"
	load("res://vorwaermen.gd").bilder = 400
	load("res://vorwaermen.gd").aus = "ohne" in args
	change_scene_to_file("res://main.tscn")
	while root.get_node_or_null("Main") == null:
		await process_frame
	for i in 12:
		await process_frame
	paused = true
	for i in 90: # Nebel und Licht kommen zur Ruhe
		await process_frame
	var m := root.get_node("Main")
	var v = m.get_node_or_null("Vorwaermen")
	print("T: Vorwaermen-Knoten da: ", v != null and is_instance_valid(v.buehne))
	await process_frame
	var wuerfel: MeshInstance3D = null
	if "wuerfel" in args:
		# Gegenprobe ohne Vorwaermen: ein einziger winziger Wuerfel mit neuem Material im Koerper
		wuerfel = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.001
		bm.material = StandardMaterial3D.new()
		wuerfel.mesh = bm
		m.add_child(wuerfel)
		wuerfel.global_position = m.get_node("Spielerin").global_position + Vector3.UP
		await process_frame
		await process_frame
	var a := root.get_texture().get_image()
	if wuerfel:
		wuerfel.visible = false
	# Gegenprobe: Kopien mit Naehe-Ausblendung (liest die Tiefe) ausblenden
	var kopien: Array = v.buehne.find_children("*", "GeometryInstance3D", true, false) if v and is_instance_valid(v.buehne) else []
	for g: GeometryInstance3D in kopien:
		var mat := g.material_override as BaseMaterial3D
		if g is MultiMeshInstance3D and mat == null and g.multimesh.mesh:
			mat = g.multimesh.mesh.surface_get_material(0) as BaseMaterial3D
		if g is MeshInstance3D and mat == null and g.mesh and g.mesh.get_surface_count() > 0:
			mat = g.mesh.surface_get_material(0) as BaseMaterial3D
		if mat and mat.proximity_fade_enabled:
			g.visible = false
	await process_frame
	await process_frame
	var a2 := root.get_texture().get_image()
	if v and is_instance_valid(v.buehne):
		v.buehne.visible = false
	await process_frame
	await process_frame
	var b := root.get_texture().get_image()
	await process_frame
	await process_frame
	var c := root.get_texture().get_image()
	a.save_png("/tmp/opencode/vw_mit.png")
	b.save_png("/tmp/opencode/vw_ohne.png")
	diff(a, b, "mit gegen ohne Kopien")
	diff(b, c, "Vergleich ohne Aenderung")
	diff(a2, b, "mit Kopien ausser Naehe-Ausblendung gegen ohne")
	quit()
