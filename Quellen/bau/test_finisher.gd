extends SceneTree
func _initialize() -> void:
	run()
func warte(s: float) -> void:
	await create_timer(s, true, false, true).timeout
func run() -> void:
	load("res://spielerin.gd").figur = "ritterin"
	var opfer_figur := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("opfer="):
			opfer_figur = a.substr(6) # z. B. opfer=flamme
	load("res://spielerin.gd").gegner_figur = opfer_figur
	# Tests laufen auf der ersten Karte, mit Argument "whitechapel" auf der zweiten (nahe an einer Hauswand)
	var wc := "whitechapel" in OS.get_cmdline_user_args()
	load("res://karten.gd").fest = "whitechapel" if wc else "ruinen"
	change_scene_to_file("res://main.tscn")
	await warte(4.0)
	var m := root.get_node("Main")
	m.menue._los()
	await warte(2.0)
	var s = m.get_node("Spielerin")
	var p = m.puppe
	if wc:
		s._versetzen(Vector3(2.2, 0.1, 41.0))
		await warte(0.5)
	p.global_position = s.global_position + Vector3(0, 0, -1.2)
	p.schutz = 0.0
	p.treffer_schutz = 0.0
	p.leben = 8
	var t0 := Time.get_ticks_msec()
	print("T: puppe ", p.art, " treffer -> ", p.treffer(s.global_position, 8, 0.35, true), " finisher_tod ", p.finisher_tod)
	await warte(6.0)
	print("T: nach Finisher lebt ", p.lebt(), " puppe gleich ", p == m.puppe)
	await warte(4.0)
	print("T: Puppe wieder da ", is_instance_valid(m.puppe) and m.puppe.lebt())
	quit()