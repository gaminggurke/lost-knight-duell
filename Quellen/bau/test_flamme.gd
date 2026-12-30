extends SceneTree
## Flammenschuetzin mit eigenem Modell (headless, kurz): Bogen aus dem Modell (Kerben, Sehne, Biegen, Drehung beim
## Zielen), Zugfaust/offene Hand, Modell-Sehne und -Pfeil aus, Aermel als Stoff (haengen nach unten, keine Fehler),
## zweiter Skin ohne Top und Hose.
## Aufruf: ... -s ../Quellen/bau/test_flamme.gd [-- frost]   (Standard: flamme; die Frostschuetzin hat dasselbe Modell-Muster)
var m
var s

func _initialize() -> void:
	run()

func warte(x: float) -> void:
	await create_timer(x, true, false, true).timeout

func welt(k: String) -> Vector3:
	var sk: Skeleton3D = s.skelett
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(k)).origin

func run() -> void:
	var K = load("res://karten.gd")
	K.fest = "whitechapel"
	var SP = load("res://spielerin.gd")
	var args := OS.get_cmdline_user_args()
	SP.figur = args[0] if args.size() > 0 else "flamme"
	SP.gegner_figur = "ritterin"
	change_scene_to_file("res://main.tscn")
	await warte(0.5)
	m = root.get_node("Main")
	await warte(2.0)
	m.menue._los()
	await warte(1.5)
	s = m.get_node("Spielerin")
	m.puppe.set_physics_process(false)
	m.puppe.global_position = s.global_position + Vector3(0, 0, -12)
	var b = s.bogen
	print("T: Figur %s: eigener Bogen %s, Knochen bogen %d, Kerben (Raum bogen) %s / %s, Sehnenmitte %s, Stand %.3f m, vorn %s" % [s.art, b.eigener, b.k_bogen, b.mess.bogen.kerbe_o.snapped(Vector3.ONE * 0.001), b.mess.bogen.kerbe_u.snapped(Vector3.ONE * 0.001), b.sehne_ruhe.snapped(Vector3.ONE * 0.001), b.stand, b.vorn_lokal.snapped(Vector3.ONE * 0.01)])
	print("T: Recurve (Ohren) %s, Knie (Raum bogen) %s / %s" % [b.ohren, b.mess.bogen.knie_o.snapped(Vector3.ONE * 0.001), b.mess.bogen.knie_u.snapped(Vector3.ONE * 0.001)])
	var mo: Node3D = s.modell
	print("T: Modell-Sehne sichtbar %s, Modell-Pfeil %s, HandR %s, ZugR %s, Umhang (Aermel) %s" % [mo.find_child("Sehne", true, false).visible, mo.find_child("Pfeil", true, false).visible, b.hand_r.visible, b.zug_r.visible, s.umhang != null])
	await warte(1.5)
	# Aermel in Ruhe: Saum unter der oberen Reihe
	var sk: Skeleton3D = s.skelett
	var ok := true
	var tiefe := []
	for q in ["R", "L"]:
		for i in [0, 4, 7]:
			var o := welt("wing%s%d_0" % [q, i])
			var u := welt("wing%s%d_9" % [q, i])
			if not (is_finite(u.x) and is_finite(u.y) and is_finite(u.z)):
				ok = false
			tiefe.append("%s%d %.2f" % [q, i, o.y - u.y])
	print("T: Aermel in Ruhe: Saum so weit unter dem Arm (m) ", tiefe, " endlich ", ok, " Rechenzeit ", s.umhang.kosten, " us")
	# Spannen: Zugfaust, Bogen quer zur Schussrichtung, Wurfarme biegen sich
	var d: Vector3 = m.puppe.global_position - s.global_position
	s.kamera_yaw = atan2(-d.x, -d.z)
	s.kamera_pitch = -0.05
	b.maus_pruefen = false
	await warte(0.2)
	var ko0: Vector3 = b.mess.spitzen[0]
	var g0: Vector3 = b.mess.spitzen[2]
	var v0: Vector3 = b.mess.bogen_vorn
	b.spannen(true)
	await warte(0.9)
	# im Skelett gemessen (nach der IK, vor dem Zuruecksetzen der Haltung)
	var vorn: Vector3 = b.mess.bogen_vorn
	var oben: Vector3 = b.mess.bogen_oben
	var ko: Vector3 = b.mess.spitzen[0]
	var ku: Vector3 = b.mess.spitzen[1]
	var bt := Transform3D(Basis.IDENTITY, b.mess.spitzen[2])
	var r: Vector3 = b.richtung
	print("T: gespannt (%.2f): Bogen vorn . Schussrichtung %.3f, oben . Welt-oben %.2f, Kerben %.2f m auseinander, obere Kerbe %.3f m hinter dem Griff (in Ruhe %.3f)" % [b.spann, vorn.dot(r), oben.dot(Vector3.UP), ko.distance_to(ku), -(ko - bt.origin).dot(r), -(ko0 - g0).dot(v0)])
	print("T: Sehne an der Zugfaust: Abstand Sehne-Faust %.3f m, Pfeil sichtbar %s, HandR %s, ZugR %s, Auszug Griff-Sehne %.2f m" % [b._sehne.distance_to(b.mess.hr), b.pfeil_hand.visible, b.hand_r.visible, b.zug_r.visible, bt.origin.distance_to(b._sehne)])
	b.spannen(false)
	await warte(0.8)
	print("T: nach dem Schuss: HandR %s, ZugR %s" % [b.hand_r.visible, b.zug_r.visible])
	# Zweiter Skin: Top und Hose unsichtbar
	var uk: MeshInstance3D = s.ult_effekt.koerper
	var aus := []
	for i in uk.mesh.get_surface_count():
		var roh: Material = uk.mesh.surface_get_material(i)
		var a := uk.get_surface_override_material(i) as BaseMaterial3D
		aus.append("%s:%s" % [roh.resource_name, "aus" if a and a.albedo_color.a < 0.01 else "an"])
	print("T: zweiter Skin ", aus, " Verwandlung ", s.ult_effekt.verwandlung, " Huelle ", s.ult_effekt.huelle.map(func(x): return x.name))
	# Goldpfeil mit fruehem Klick: Schnitt in ult_schuss
	s.ult_ladung = s.ULT_ORBS
	s.ulti()
	await warte(0.3)
	var ba: AnimationTree = s.baum
	var ult_an: bool = ba.get("parameters/ult/active")
	var n := 0
	while s.ult_zeit < s.bogen_ult.ZIELEN + 0.3 and n < 900:
		await physics_frame
		n += 1
	s.bogen_ult.klick()
	await warte(0.15)
	print("T: Goldpfeil frueh (bei %.1f s): Ult-Animation vorher %s, nachher %s, ult_schuss %s, Pfeil %s" % [s.bogen_ult.schuss_zeit, ult_an, ba.get("parameters/ult/active"), ba.get("parameters/ult_schuss/active"), is_instance_valid(s.bogen_ult.pfeil)])
	await warte(1.6)
	print("T: danach: Ult vorbei %s, Hoehe %.2f, ult_schuss %s" % [s.ult_zeit <= 0.0, s.modell.position.y, ba.get("parameters/ult_schuss/active")])
	quit()