extends SceneTree
func _init() -> void:
	for n in ["farbe", "effekte", "pfeil", "bogen", "blick", "spielerin", "orbs", "hud", "main", "menue", "sync", "netz", "ult", "power", "spezial", "finisher"]:
		var sc = load("res://%s.gd" % n)
		print("T: ", n, " ", sc != null and sc.can_instantiate())
	quit()
