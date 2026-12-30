extends SceneTree
## Bild der Einstellungen (Credits-Text pruefen). Aufruf (GPU): ... -s ../Quellen/bau/test_einstellungen_bild.gd -- <ordner>

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var aus: String = args[0] if args.size() > 0 else "/tmp/opencode"
	change_scene_to_file("res://main.tscn")
	await warte(4.0)
	var m = root.get_node("Main")
	m.menue._einstellungen_zeigen()
	await warte(1.5)
	var sp: Control = m.menue.spalte
	print("T: Spalte Position %s Groesse %s, Fenster %s" % [sp.position, sp.size, root.get_visible_rect().size])
	root.get_texture().get_image().save_jpg(aus + "/einstellungen.jpg", 0.9)
	print("T: bild einstellungen")
	quit()