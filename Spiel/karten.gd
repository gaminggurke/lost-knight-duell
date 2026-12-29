extends RefCounted
## Karten zur Auswahl. Jede Karte bringt ihr Modell, ihr Licht und ihr Spielfeld mit; aktiv ist daten()[aktiv].
## Spielfeld: ein Rechteck (feld_min/feld_max, Ruinen) oder ein Vieleck in x/z (rand, Whitechapel: die Strasse
## zwischen den Hausfassaden, aus Quellen/bau/karte2_bau.py). Dort erscheinen Orbs, Adler und Uebungsgegner.
## Die unsichtbare Grenze ist das Rechteck bzw. grenze_rand: bei Whitechapel die Hochebene (Strasse, Haeuser, Daecher)
## plus grenze_weite Meter Luft. Hinter den Haeusern geht es in den Abgrund (Absturz wie auf den Ruinen).

const FELD2 := preload("res://karte2_feld.gd")
const REIHE := ["ruinen", "whitechapel"]

static var aktiv := "ruinen"
static var fest := "" # feste Karte fuer Tests (Startargument karte=...), ueberstimmt die gespeicherte Wahl
static var _daten := {}

static func daten() -> Dictionary:
	if _daten.is_empty():
		_daten = {
			"ruinen": {
				"name": "Ruinen", "modell": "res://modelle/karte.glb", "licht": "res://karte.gd",
				"start": Vector3(0, 0.1, 0),
				"startpunkte": [Vector3(0.6, 0.0, 1.5), Vector3(0.6, 0.0, -25.5)],
				"puppe": [Vector3(0, 0, -7), Vector3(5, 0, -5), Vector3(-4, 0, -6), Vector3(6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -4)],
				"feld_min": Vector3(-5, 0, -41), "feld_max": Vector3(34, 0, 20.5), "rand": PackedVector2Array(),
				"decke": 24.0, # so hoch kann man fliegen
				"orb_hoehe": 12.0, # Orbs liegen auf Boeden bis zu dieser Hoehe
				"adler_hoehe": 17.5, # die obere Halle liegt bei 16,7 m, darueber sind nur Daecher
				"adler_rand": 7.0, # der Adler erscheint nur so nah am Rand des Spielfelds
				"obergeschoss": true, "ohne_kollision": [],
			},
			"whitechapel": {
				"name": "Whitechapel", "modell": "res://modelle/karte2/karte2.gltf", "licht": "res://karte2.gd",
				"start": Vector3(8, 0.1, 46),
				"startpunkte": [Vector3(8.0, 0.0, 60.0), Vector3(8.0, 0.0, 33.0)],
				"puppe": [Vector3(0, 0, -7), Vector3(3, 0, -5), Vector3(-3, 0, -6), Vector3(0, 0, -10), Vector3(0, 0, 6), Vector3(0, 0, -4)],
				"rand": PackedVector2Array(FELD2.RAND),
				"plateau": PackedVector2Array(FELD2.PLATEAU), # Hochebene: darauf kann man stehen und kaempfen
				"grenze_weite": 5.0, # so weit hinter den Haeusern liegt die unsichtbare Wand (in der Luft ueber dem Abgrund)
				"decke": 20.0, "orb_hoehe": 1.6, "adler_hoehe": 2.0,
				"adler_rand": 3.5, # die Gasse ist nur gut 13 m breit: nah an den Hauswaenden
				"obergeschoss": false,
				# Laub, Gras und der Zeppelin am Himmel bremsen niemanden
				"ohne_kollision": ["baum-arbre", "Leaves", "3td_Africa", "zeppelin", "aussenboden"],
			},
		}
		for k in _daten:
			var d: Dictionary = _daten[k]
			if not (d.rand as PackedVector2Array).is_empty():
				var lo := Vector2(INF, INF)
				var hi := -lo
				for p: Vector2 in d.rand:
					lo = lo.min(p)
					hi = hi.max(p)
				d.feld_min = Vector3(lo.x, 0, lo.y)
				d.feld_max = Vector3(hi.x, 0, hi.y)
			if d.has("plateau"):
				var beste := PackedVector2Array()
				for g: PackedVector2Array in Geometry2D.offset_polygon(d.plateau, d.grenze_weite, Geometry2D.JOIN_ROUND):
					if not Geometry2D.is_polygon_clockwise(g) or beste.is_empty():
						if g.size() > beste.size():
							beste = g
				d.grenze_rand = beste
	return _daten

static func k() -> Dictionary:
	return daten()[aktiv]

static func name_von(n: String) -> String:
	return daten()[n].name if daten().has(n) else n

static func naechste(n: String) -> String:
	return REIHE[(REIHE.find(n) + 1) % REIHE.size()]

## Liegt der Punkt (x/z) im Spielfeld?
static func im_feld(p: Vector3) -> bool:
	var d := k()
	var r: PackedVector2Array = d.rand
	if r.is_empty():
		return p.x >= d.feld_min.x and p.x <= d.feld_max.x and p.z >= d.feld_min.z and p.z <= d.feld_max.z
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), r)

## Abstand (x/z) zum Rand des Spielfelds, innen positiv
static func zum_rand(p: Vector3) -> float:
	var d := k()
	var r: PackedVector2Array = d.rand
	if r.is_empty():
		return minf(minf(p.x - d.feld_min.x, d.feld_max.x - p.x), minf(p.z - d.feld_min.z, d.feld_max.z - p.z))
	var q := Vector2(p.x, p.z)
	var a := _naechster(q, r).distance_to(q)
	return a if Geometry2D.is_point_in_polygon(q, r) else -a

## Zufaelliger Punkt (x/z, y = 0) im Spielfeld
static func zufall() -> Vector3:
	var d := k()
	for i in 60:
		var p := Vector3(randf_range(d.feld_min.x + 1.0, d.feld_max.x - 1.0), 0, randf_range(d.feld_min.z + 1.0, d.feld_max.z - 1.0))
		if im_feld(p):
			return p
	return d.start

## Unsichtbare Grenze fuer eine Kaempferin: draussen wird die Geschwindigkeit nach draussen gekappt (am Vieleck
## zum naechsten Randpunkt hin). Nur wer weit draussen landet (nach einem Versetzen), kommt auf einen freien Platz
## knapp innerhalb des Rands. Die Mauern selbst halten die Physik auf; die Grenze zaehlt vor allem ueber den Daechern.
static func grenze(s: CharacterBody3D) -> void:
	var d := k()
	var r: PackedVector2Array = d.get("grenze_rand", d.rand)
	var p := s.global_position
	if r.is_empty():
		for a in [0, 2]:
			if p[a] < d.feld_min[a]:
				s.velocity[a] = maxf(s.velocity[a], 0.0)
			elif p[a] > d.feld_max[a]:
				s.velocity[a] = minf(s.velocity[a], 0.0)
		return
	var q := Vector2(p.x, p.z)
	if Geometry2D.is_point_in_polygon(q, r):
		return
	var rp := _naechster(q, r)
	var n := rp - q
	var weit := n.length()
	if weit < 0.001:
		return
	n /= weit # zeigt nach innen
	if weit > 1.0:
		var ziel: Vector3 = d.start
		for innen: float in [0.6, 1.2, 2.0, 3.0]:
			var z := rp + n * innen
			var v3 := Vector3(z.x, p.y, z.y)
			if _frei(s, v3):
				ziel = v3
				break
		if s.has_method("_versetzen"):
			s.call("_versetzen", ziel)
		else:
			s.global_position = ziel
		return
	var v := Vector2(s.velocity.x, s.velocity.z)
	if v.dot(n) < 0.0:
		v -= n * v.dot(n)
	s.velocity.x = v.x
	s.velocity.z = v.y

## Rettungssturz der E-Attacke ueber dem Abgrund von Whitechapel: Punkte (x/z) auf der Hochebene (Strasse, Dach,
## Hof) je 1,2 m innerhalb des Rands, der naechste zuerst, dann alle 2 m am Rand entlang bis weite. spielerin.gd
## nimmt den ersten, der frei zu sehen ist und nicht hoeher liegt. Ruinen: leer (dort wie bisher).
static func rettungspunkte(p: Vector3, weite := 22.0) -> Array[Vector2]:
	var r: PackedVector2Array = k().get("plateau", PackedVector2Array())
	var aus: Array[Vector2] = []
	if r.is_empty():
		return aus
	var q := Vector2(p.x, p.z)
	if Geometry2D.is_point_in_polygon(q, r):
		aus.append(q)
		return aus
	var rp := _naechster(q, r)
	aus.append(rp + (rp - q).normalized() * 1.2)
	var n := r.size()
	for i in n:
		var a := r[i]
		var b := r[(i + 1) % n]
		var l := a.distance_to(b)
		if l < 0.01:
			continue
		var o := (b - a) / l
		o = Vector2(-o.y, o.x)
		for s in range(0, ceili(l / 2.0)):
			var c := a.lerp(b, minf(s * 2.0 / l, 1.0))
			if c.distance_to(q) > weite:
				continue
			var z := c + o * 1.2
			if not Geometry2D.is_point_in_polygon(z, r):
				z = c - o * 1.2
			aus.append(z)
	var erst := aus[0]
	var rest := aus.slice(1)
	rest.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.distance_squared_to(q) < y.distance_squared_to(q))
	aus = [erst]
	aus.append_array(rest.slice(0, 24))
	return aus
## Passt die Kaempferin an diese Stelle, ohne in einer Mauer zu stecken?
static func _frei(s: CharacterBody3D, wo: Vector3) -> bool:
	for c in s.get_children():
		if c is CollisionShape3D:
			var f := c as CollisionShape3D
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = f.shape
			q.transform = Transform3D(Basis(), wo + f.position)
			q.collision_mask = 1
			return s.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
	return true
static func _naechster(q: Vector2, r: PackedVector2Array) -> Vector2:
	var best := r[0]
	var bd := INF
	var n := r.size()
	for i in n:
		var c := Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % n])
		var dd := c.distance_squared_to(q)
		if dd < bd:
			bd = dd
			best = c
	return best