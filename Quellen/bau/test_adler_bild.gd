extends SceneTree
## Bilder vom Adler, der abgeschossen wird (GPU): Adler der Uebungsgegnerin greift die Flammenschuetzin an, ihr Pfeil
## holt ihn herunter, er trudelt zu Boden. Aufruf ueber adler_bild.sh -> /tmp/opencode/adler_bild/
var m
var s
var p
var ad
var cam: Camera3D
var ordner := ""
var nr := 0
var raum := Vector3(8, 0.05, 50)
const WARTET := 1
const ANGRIFF := 3
const ABSTURZ := 5

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func bild(name: String) -> void:
	await process_frame
	print("T: %s Adler bei %s Zustand %d sichtbar %s" % [name, ad.pos, ad.zustand, ad.vogel.visible])
	if ordner == "-":
		return # nur Zahlen (headless)
	root.get_texture().get_image().save_jpg("%s/%d_%s.jpg" % [ordner, nr, name], 0.88)
	print("T: bild ", nr, "_", name)
	nr += 1

## Feste Kamera seitlich auf der Strasse vor ihr: sieht die Schuetzin und den Adler darueber (am Boden: den Adler)
func kamera(boden := false) -> void:
	cam.make_current()
	m.hud.visible = false
	cam.global_position = Vector3(11.0, 2.2, raum.z - 9.0)
	var z: Vector3 = Vector3(ad.pos.x, ad.pos.y + 0.3, ad.pos.z) if boden else Vector3(8.0, 4.0, raum.z - 2.5)
	cam.look_at(z, Vector3.UP)

func run() -> void:
	ordner = OS.get_cmdline_user_args()[0]
	load("res://karten.gd").fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	SP.figur = "flamme"
	SP.gegner_figur = "ritterin"
	change_scene_to_file("res://main.tscn")
	await warte(3.0)
	m = root.get_node("Main")
	cam = Camera3D.new()
	cam.fov = 62.0
	root.add_child(cam)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	p = m.puppe
	ad = m.adler
	s._versetzen(raum)
	s.schutz = 0.0
	s.modell.rotation.y = PI # schaut zur Uebungsgegnerin (-z)
	p.set_physics_process(false)
	p.global_position = raum + Vector3(0, -0.05, -14)
	p.schutz = 0.0
	await warte(0.5)
	ad.zuruecksetzen()
	ad.platz = p.global_position + Vector3(1.2, 0, 0.5)
	ad.winkel = 0.0
	ad.zustand = WARTET
	ad.pos = ad._kreis_punkt()
	ad.vogel.visible = true
	ad.rekrutieren(p)
	await warte(1.0)
	ad.angreifen()
	var n := 0
	while ad.zustand == ANGRIFF and ad.flug_zeit < 0.8 and n < 2000:
		await process_frame
		n += 1
	kamera()
	await bild("angriff")
	while ad.zustand == ANGRIFF and ad.flug_zeit < 1.1 and n < 4000:
		await process_frame
		n += 1
	# echter Pfeil der Schuetzin auf den Adler (schnell, damit er ihn sicher erreicht)
	var pf = load("res://pfeil.gd").new()
	m.add_child(pf)
	var start: Vector3 = s.global_position + Vector3.UP * 1.4
	var ziel: Vector3 = ad.pos + ad.geschw * (start.distance_to(ad.pos) / 150.0)
	pf.starten(s, start, (ziel - start).normalized() * 150.0, "", 10, 25, true, s.bogen.pfeil_netz)
	while ad.zustand == ANGRIFF and n < 6000:
		await process_frame
		n += 1
	kamera()
	await bild("getroffen")
	var t0 := Time.get_ticks_msec()
	for k in [0.3, 0.6, 0.9]:
		while ad.zustand == ABSTURZ and Time.get_ticks_msec() - t0 < k * 1000.0:
			await process_frame
		kamera()
		await bild("trudelt_%d" % int(k * 10))
	while ad.zustand == ABSTURZ and Time.get_ticks_msec() - t0 < 5000:
		await process_frame
	kamera(true)
	await bild("am_boden")
	var unten := root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ad.pos + Vector3.UP * 0.2, ad.pos + Vector3.DOWN * 30.0))
	print("T: Ende: Adler bei %s, darunter %s, Schuetzin bei %s" % [ad.pos, unten.get("position", "nichts"), s.global_position])
	print("T: bilder fertig, Zustand ", ad.zustand)
	quit()