extends SceneTree
## Kartenwechsel-Test: im Startmenue hin und her wechseln, Bilder vom Menue, Speicher und Knoten zaehlen.
## Aufruf (GPU): bash Quellen/bau/wechsel.sh   -> /tmp/opencode/karte/wechsel/*.png
var m
var aus := "/tmp/opencode/karte/wechsel"

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func stand(n: String) -> void:
	var K = load("res://karten.gd")
	var s = m.get_node("Spielerin")
	var knoten: int = m.get_child_count()
	var alle: int = get_node_count()
	print("T: %s aktiv %s laedt '%s' Spielerin %s Knopf '%s' Kinder %d Knoten %d Video %d MB Tex %d MB Statisch %d MB" % [n, K.aktiv, m.karte_laedt(), s.global_position,
		m.menue.knoepfe.get_child(2).text if m.menue.knoepfe.get_child_count() > 2 else "?", knoten, alle,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576])
	var orbs: Array = m.orbs.orbs
	var drin := 0
	for o in orbs:
		if K.im_feld(o.knoten.global_position):
			drin += 1
	print("T: %s Orbs %d davon im Feld %d, Adler Platz %s im Feld %s" % [n, orbs.size(), drin, m.adler.platz, K.im_feld(m.adler.platz)])
	print("T: %s Szene im Speicher %s, Textur %s, Ruinen %s, Ressourcen %d" % [n, ResourceLoader.has_cached("res://modelle/karte2/karte2.gltf"), ResourceLoader.has_cached("res://modelle/karte2/tex/bat1-structure_BaseColor.jpg"), ResourceLoader.has_cached("res://modelle/karte.glb"), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	root.get_texture().get_image().save_png("%s/%s.png" % [aus, n])

func run() -> void:
	DirAccess.make_dir_recursive_absolute(aus)
	var K = load("res://karten.gd")
	K.fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	await stand("1_ruinen")
	m.menue.karte_wechseln.emit("whitechapel")
	await warte(0.1)
	print("T: Knopf beim Laden '%s'" % m.menue.knoepfe.get_child(2).text)
	var t0 := Time.get_ticks_msec()
	while m.karte_laedt() != "" or K.aktiv != "whitechapel":
		await process_frame
		if Time.get_ticks_msec() - t0 > 60000:
			print("T: FEHLER Laden dauert zu lange")
			break
	print("T: gewechselt nach %d ms" % (Time.get_ticks_msec() - t0))
	await warte(2.0)
	await stand("2_whitechapel")
	# schnell hin und her: erst Ruinen anfordern, gleich wieder Whitechapel (die alte Anfrage muss sauber enden)
	m.menue.karte_wechseln.emit("ruinen")
	await warte(0.05)
	m.menue.karte_wechseln.emit("whitechapel")
	await warte(1.0)
	print("T: nach hin-und-her aktiv %s laedt '%s'" % [K.aktiv, m.karte_laedt()])
	m.menue.karte_wechseln.emit("ruinen")
	t0 = Time.get_ticks_msec()
	while m.karte_laedt() != "" or K.aktiv != "ruinen":
		await process_frame
		if Time.get_ticks_msec() - t0 > 60000:
			print("T: FEHLER Laden dauert zu lange")
			break
	print("T: zurueck nach %d ms" % (Time.get_ticks_msec() - t0))
	for i in 6:
		print("T: nach %.1f s Tex %d MB Puffer %d MB" % [i * 1.5, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])
		await warte(1.5)
	await stand("3_ruinen")
	m.menue.karte_wechseln.emit("whitechapel")
	while m.karte_laedt() != "" or K.aktiv != "whitechapel":
		await process_frame
	await warte(2.0)
	await stand("4_whitechapel")
	# Training auf Whitechapel
	m.menue._los()
	await warte(2.0)
	await stand("5_training")
	# Pause, Hauptmenue, wieder Ruinen (gespeicherte Wahl bleibt am Ende Ruinen)
	m.menue.karte_wechseln.emit("ruinen")
	while m.karte_laedt() != "" or K.aktiv != "ruinen":
		await process_frame
	await warte(1.0)
	await stand("6_ruinen_im_spiel")
	quit()