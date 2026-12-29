extends SceneTree
## Lobby-Bild (GPU): Host per IP, Kartenwahl in der Lobby. Aufruf ueber gamescope wie karte.sh, Bilder in /tmp/opencode/karte/lobby
var aus := "/tmp/opencode/karte/lobby"
func _initialize() -> void:
	run()
func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout
func run() -> void:
	DirAccess.make_dir_recursive_absolute(aus)
	load("res://karten.gd").fest = "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	var m = root.get_node("Main")
	var netz = root.get_node("Netz")
	netz.direkt_hosten()
	await warte(0.3)
	m.menue.lobby_zeigen()
	await warte(1.0)
	root.get_texture().get_image().save_png(aus + "/1_lobby.png")
	netz.karte_waehlen("whitechapel")
	await warte(0.3)
	m.menue._lobby_auffrischen()
	await warte(0.2)
	root.get_texture().get_image().save_png(aus + "/2_laedt.png")
	while m.karte_laedt() != "":
		await process_frame
	await warte(2.0)
	root.get_texture().get_image().save_png(aus + "/3_fertig.png")
	print("T: Lobby-Bilder fertig")
	netz.trennen()
	quit()