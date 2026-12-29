extends SceneTree
## Karten-Test: laedt eine Karte im Training, macht Bilder von festen Blickpunkten und misst die Leistung.
## Aufruf (GPU): bash Quellen/bau/karte.sh <karte> <name>   -> /tmp/opencode/karte/<name>/*.png und Messwerte
var m
var s
var aus := "/tmp/opencode/karte/test"
var cam: Camera3D

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(n: String, von: Vector3, nach: Vector3, warten := 1.2) -> void:
	cam.global_position = von
	cam.look_at(nach, Vector3.UP)
	await warte(warten)
	var t_ms := RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var fps := Engine.get_frames_per_second()
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	root.get_texture().get_image().save_png("%s/%s.png" % [aus, n])
	print("T: Bild %s fps %d GPU %.1f ms Aufrufe %d Dreiecke %d" % [n, fps, t_ms, dc, pr])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var K = load("res://karten.gd")
	K.fest = args[0] if args.size() > 0 else "whitechapel"
	if args.size() > 1:
		aus = "/tmp/opencode/karte/" + args[1]
	DirAccess.make_dir_recursive_absolute(aus)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED) # echte Bildrate messen
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Engine.max_fps = 0
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	print("T: geladen nach %d ms" % (Time.get_ticks_msec() - t0))
	await warte(2.5)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	m.hud.visible = true
	var G = load("res://grafik.gd")
	var stufe_vorher: int = G.stufe
	if args.size() > 2:
		G.setzen(int(args[2]))
		await warte(0.5)
	print("T: Grafikstufe ", G.NAMEN[G.stufe])
	print("T: Spielerin ", s.global_position, " Puppe ", m.puppe.global_position if m.puppe else Vector3.ZERO)
	# Orbs und Adler: liegen sie im Feld?
	var orbs: Array = m.orbs.orbs if "orbs" in m.orbs else []
	for o in orbs:
		var p: Vector3 = o.knoten.global_position
		print("T: Orb %s bei %s im Feld %s Rand %.1f" % [o.farbe if "farbe" in o else "?", p, K.im_feld(p), K.zum_rand(p)])
	await warte(1.0)
	var a = m.adler
	print("T: Adler Zustand %d Platz %s im Feld %s Rand %.1f" % [a.zustand, a.platz, K.im_feld(a.platz), K.zum_rand(a.platz)])
	# Spielerkamera (wie im Spiel)
	await warte(1.0)
	root.get_texture().get_image().save_png(aus + "/spieler.png")
	print("T: Bild spieler fps %d" % Engine.get_frames_per_second())
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 1500
	m.add_child(cam)
	cam.make_current()
	m.hud.visible = false
	var punkte := {}
	if K.aktiv == "whitechapel":
		punkte = {
			"strasse_sued": [Vector3(8, 1.8, 71), Vector3(8, 2.2, 40)],
			"strasse_mitte": [Vector3(8, 1.8, 40), Vector3(10, 2.5, 10)],
			"kurve": [Vector3(11, 1.8, 6), Vector3(28, 3, -18)],
			"nordost": [Vector3(26, 1.8, -16), Vector3(36, 2.5, -10)],
			"hof": [Vector3(25, 1.8, 55), Vector3(25, 2.5, 33)],
			"hof_rueck": [Vector3(25, 1.8, 33), Vector3(25, 2.5, 55)],
			"durchgang": [Vector3(9, 1.8, 47), Vector3(22, 1.8, 47)],
			"laterne": [Vector3(6.5, 1.6, 52), Vector3(2.9, 2.8, 48)],
			"hoch": [Vector3(8, 19, 78), Vector3(9, 0, 35)],
			"oben": [Vector3(18, 60, 17), Vector3(18, 0, 16.9)],
			"fenster_nah": [Vector3(10.5, 2.2, 50), Vector3(15, 3.2, 47)],
			"pflaster_nah": [Vector3(8, 1.2, 50), Vector3(8.5, 0, 46.5)],
			"laterne_nah": [Vector3(5.5, 2.6, 50.5), Vector3(2.9, 3.4, 48)],
			"himmel": [Vector3(8, 1.6, 60), Vector3(14, 12, 20)],
			"flug": [Vector3(14, 19, 30), Vector3(60, 8, -20)],
			"zeppelin": [Vector3(20, 15, 10), Vector3(244, 202, -258)],
			"zeppelin_nah": [Vector3(200, 190, -190), Vector3(244, 202, -258)],
			"dach_west": [Vector3(-2.5, 11.5, 4), Vector3(-20, -25, 10)],
			"dach_kampf": [Vector3(4, 14, -8), Vector3(-1, 9, 12)],
			"dach_blick": [Vector3(1, 13, 0), Vector3(-60, 2, -10)],
			"schlucht": [Vector3(-14, -6, 22), Vector3(0, 6, 18)],
			"rand_aussen": [Vector3(-38, 22, 22), Vector3(8, 0, 18)],
			"ost_aussen": [Vector3(62, 16, -4), Vector3(35, 2, -6)],
		}
	else:
		punkte = {"start": [Vector3(0, 1.8, 6), Vector3(0, 1.5, -20)], "hoch": [Vector3(10, 22, 20), Vector3(5, 0, -10)],
			"mitte": [Vector3(14, 1.8, -10), Vector3(14, 2, -35)], "halle": [Vector3(5, 3, -20), Vector3(25, 3, -20)]}
	var kl = m.get_node_or_null("Kartenlicht")
	if kl and "zeppelin" in kl and kl.zeppelin:
		print("T: Zeppelin ", kl.zeppelin.global_position, " Lichter ", kl._zeppelin_lichter.size())
	for n in punkte:
		if n == "zeppelin_nah" and kl and kl.zeppelin:
			var zp: Vector3 = kl.zeppelin.global_position
			punkte[n] = [zp + Vector3(-50, -8, 60), zp]
			print("T: Zeppelin Massstab ", kl.zeppelin.global_transform.basis.get_scale(), " Huelle ", kl.zeppelin.get_aabb())
			kl.set_process(false)
			for z in kl._zeppelin_lichter:
				z.visible = true
		await bild(n, punkte[n][0], punkte[n][1])
		if n.begins_with("zeppelin") and kl:
			for z in kl._zeppelin_lichter:
				print("T: Licht ", z.global_position, " sichtbar ", z.visible, " im Baum ", z.is_visible_in_tree())
	print("T: Grafikspeicher %d MB Texturen %d MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576])
	# Grenze: Spielerin weit nach draussen versetzen, sie muss zurueck ins Feld
	s._versetzen(Vector3(-20, 5, 40))
	await warte(0.3)
	print("T: Grenze nachher ", s.global_position, " im Feld ", K.im_feld(s.global_position))
	if G.stufe != stufe_vorher:
		G.setzen(stufe_vorher)
	quit()