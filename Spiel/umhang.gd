extends SkeletonModifier3D
## Umhang der Daemonenkoenigin (die zwei Armteile): echte Stoffberechnung (Vorlage: Quellen/bau/daemon_tuch.py).
## Gerechnet wird relativ zur Figur in zwei Hintergrund-Aufgaben, das Ergebnis erscheint einen Physikschritt spaeter.
## Ihr Rock (Ketten rock*) laeuft wie bei der Ritterin ueber die Federphysik in spielerin.gd.
## Aermel der Bogenschuetzinnen (stoff_daten.gd): gleiche Rechnung, aber jede Spalte haengt an ihrem Knochen (Ober- bzw.
## Unterarm), der Stoff haengt wie im Modell nach unten (mit dem Koerper gedreht, nicht mit dem Arm) und weht im Flug
## (Fluegel offen) nach hinten wie ein Fluegel.
const DATEN := preload("res://stoff_daten.gd")

const CU := 8 # Stoffpunkte je Umhanghaelfte quer
const CV := 10 # und abwaerts
const LAENGE := 1.22
# Befestigung am Oberarm (Ruhelage im Modell)
const OBEN := {
	"R": [Vector3(-0.2574, 1.25, 0.1199), Vector3(-0.2396, 1.25, 0.1030), Vector3(-0.2172, 1.25, 0.0890), Vector3(-0.1946, 1.25, 0.0855), Vector3(-0.1776, 1.25, 0.0992), Vector3(-0.1659, 1.25, 0.1262), Vector3(-0.1591, 1.25, 0.1547), Vector3(-0.1578, 1.25, 0.1796)],
	"L": [Vector3(0.2225, 1.25, 0.0193), Vector3(0.2078, 1.25, 0.0127), Vector3(0.1919, 1.25, 0.0098), Vector3(0.1746, 1.25, 0.0117), Vector3(0.1581, 1.25, 0.0195), Vector3(0.1448, 1.25, 0.0354), Vector3(0.1345, 1.25, 0.0604), Vector3(0.1263, 1.25, 0.0912)]}
const RUNDEN := 5

## Ein Stueck Stoff. Alles hier drin laeuft im Hintergrund.
class Tuchnetz extends RefCounted:
	var nu := 0
	var nv := 0
	var vz := 1.0 # Seite: -1 rechts, 1 links
	var p := PackedVector3Array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var bind := PackedVector3Array()
	var ok := PackedByteArray()
	var frei := PackedByteArray()
	var ia := PackedInt32Array()
	var ib := PackedInt32Array()
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	var ka := PackedFloat32Array()
	var kb := PackedFloat32Array()
	var ruhe: Array[Basis] = [] # Stoffrahmen der Ruhelage, umgekehrt, mal Knochen-Ruhelage
	var knochen := PackedInt32Array()
	var oben := PackedVector3Array()
	var aus: Array[Transform3D] = []
	var fest_alt := PackedVector3Array() # Befestigungspunkte, mit denen gerechnet wurde
	# Eingaben
	var dt := 0.0
	var zeit := 0.0
	var halt := Transform3D() # Bewegung des Oberarms gegen die Ruhelage
	var fl := Basis()
	var d0 := Vector3.DOWN
	var auf := 0.0
	var wind := Vector3.ZERO
	var boe := 0.3
	var boden := -100.0
	var kapsel_a := PackedVector3Array()
	var kapsel_b := PackedVector3Array()
	var kapsel_r := PackedFloat32Array()
	var dauer := 0
	# Aermel
	var aermel := false
	var laengen := PackedFloat32Array() # je Spalte bis zum Saum (Umhang: ueberall LAENGE)
	var richtungen := PackedVector3Array() # Haengerichtung je Spalte in der Ruhelage (Modellraum)
	var halt_namen := PackedStringArray() # Halteknochen je Spalte
	var halt_spalten: Array[Transform3D] = [] # dessen Bewegung gegen die Ruhelage
	var koerper_basis := Basis() # Drehung der Figur (Welt)

	func _regel(a: int, b: int, k: float, l: float, h: float) -> void:
		if not ok[a] or not ok[b]:
			return
		var w := float(frei[a]) + float(frei[b])
		if w == 0.0:
			return
		var d := bind[a].distance_to(bind[b])
		ia.append(a)
		ib.append(b)
		lo.append(d * l)
		hi.append(d * h)
		ka.append(k * frei[a] / w)
		kb.append(k * frei[b] / w)

	func bauen(dehn: float, falt: float) -> void:
		p = bind.duplicate()
		v.resize(p.size())
		n.resize(p.size())
		aus.resize(p.size())
		frei.resize(p.size())
		for i in p.size():
			frei[i] = 1 if i % nv > 0 and ok[i] else 0
		for i in nu:
			for j in nv:
				var a := i * nv + j
				if j + 1 < nv: _regel(a, a + 1, 1.0, 1.0, 1.0)
				if i + 1 < nu: _regel(a, a + nv, 1.0, falt, dehn)
				if i + 1 < nu and j + 1 < nv:
					_regel(a, a + nv + 1, 0.5, 0.5, 1.03)
					_regel(a + nv, a + 1, 0.5, 0.5, 1.03)
				if j + 2 < nv: _regel(a, a + 2, 0.12, 0.90, 1.0)
				if i + 2 < nu: _regel(a, a + 2 * nv, 0.05, 0.80, 1.0)

	func normalen() -> void:
		var q := p
		for i in nu:
			var i0 := maxi(i - 1, 0) * nv
			var i1 := mini(i + 1, nu - 1) * nv
			for j in nv:
				var z := i * nv
				n[z + j] = (q[i1 + j] - q[i0 + j]).cross(q[z + mini(j + 1, nv - 1)] - q[z + maxi(j - 1, 0)]).normalized()

	func rahmen(a: int) -> Basis:
		var j := a % nv
		var y := (p[a + (1 if j < nv - 1 else 0)] - p[a - (1 if j > 0 else 0)]).normalized()
		var z := n[a]
		z = (z - y * z.dot(y)).normalized()
		return Basis(y.cross(z), y, z)

	func rechnen() -> void:
		var start := Time.get_ticks_usec()
		var q := p
		var anzahl := q.size()
		var alt := q.duplicate()
		# --- Befestigung und Fuehrung
		var ziel := PackedVector3Array()
		ziel.resize(anzahl)
		var zug := PackedFloat32Array()
		zug.resize(anzahl)
		var fest := PackedVector3Array()
		var d1 := (fl * Vector3(vz * 0.62, -0.55, -0.62)).normalized()
		var om := acos(clampf(d0.dot(d1), -1.0, 1.0))
		var so := maxf(sin(om), 0.0001)
		for i in nu:
			var s := float(i) / (nu - 1)
			if aermel:
				# Aermel: in Ruhe nach unten wie im Modell, offen (Flug) unter dem ausgestreckten Arm nach unten und hinten (Fluegel)
				var oa := halt_spalten[i] * oben[i]
				fest.append(oa)
				var hh := (koerper_basis * richtungen[i]).normalized()
				var dd := (koerper_basis * Vector3(vz * (0.08 + 0.10 * s), -0.80, -0.55)).normalized()
				var rr := (dd * auf + hh * (1.0 - auf)) * laengen[i]
				for j in nv:
					var w := float(j) / (nv - 1)
					ziel[i * nv + j] = oa + rr * w
					zug[i * nv + j] = auf * 2.2 * (1.0 - 0.5 * w) + (1.0 - auf) * 0.9 * (1.0 - 0.75 * w)
				continue
			var o := halt * oben[i]
			fest.append(o)
			var d := ((d0 * sin((1.0 - s) * om) + d1 * sin(s * om)) / so).normalized()
			var h := (fl * Vector3(vz * (0.30 - 0.22 * s), -0.93, -(0.12 + 0.20 * s))).normalized()
			var r := (d * auf + h * (1.0 - auf)) * LAENGE
			var e := 26.0 * exp(-1.5 * i)
			for j in nv:
				var w := float(j) / (nv - 1)
				ziel[i * nv + j] = o + r * w
				zug[i * nv + j] = auf * (e * clampf(1.0 - 1.05 * w, 0.05, 1.0) + 0.9 * (1.0 - 0.6 * w)) + (1.0 - auf) * 3.0 * (1.0 - 0.7 * w)
		# --- Kraefte
		for a in anzahl:
			if not frei[a]:
				if ok[a]:
					q[a] = ziel[a]
				continue
			var x := q[a]
			var s1 := sin(2.1 * x.x + 3.0 * x.y - 7.3 * zeit) + 0.6 * sin(5.2 * x.y - 2.2 * x.z - 12.1 * zeit + 1.3)
			var s2 := sin(-3.3 * x.z - 2.4 * x.y + 5.9 * zeit + 0.7) + 0.5 * sin(6.1 * x.x + 10.3 * zeit)
			var s3 := sin(2.7 * x.x + 3.9 * x.z - 6.7 * zeit + 2.1)
			var g := v[a]
			var rel := wind + Vector3(0.75 * s1, 0.45 * s3, -0.55 * s2) * boe - g
			var no := n[a]
			g += (rel * 0.5 + no * (rel.dot(no) * 3.7)) * dt
			g.y -= 6.5 * dt
			x += g * dt
			q[a] = x + (ziel[a] - x) * (1.0 - exp(-zug[a] * dt))
		# --- Abstaende
		var m := ia.size()
		var kn := kapsel_r.size()
		for runde in RUNDEN:
			for i in m:
				var a := ia[i]
				var b := ib[i]
				var pa := q[a]
				var pb := q[b]
				var d := pb - pa
				var l := d.length()
				if l > hi[i]:
					d *= (l - hi[i]) / l
				elif l < lo[i]:
					d *= (l - lo[i]) / maxf(l, 0.000001)
				else:
					continue
				q[a] = pa + d * ka[i]
				q[b] = pb - d * kb[i]
			if runde != RUNDEN - 1:
				continue
			# --- Koerper und Boden
			for k in kn:
				var ka_ := kapsel_a[k]
				var ab := kapsel_b[k] - ka_
				var iq := 1.0 / maxf(ab.length_squared(), 0.000001)
				var r := kapsel_r[k]
				var r2 := r * r
				for a in anzahl:
					var d := q[a] - ka_
					d -= ab * clampf(d.dot(ab) * iq, 0.0, 1.0)
					var l2 := d.length_squared()
					if l2 < r2 and frei[a]:
						var l := maxf(sqrt(l2), 0.000001)
						q[a] += d * ((r - l) / l)
			for a in anzahl:
				if q[a].y < boden and frei[a]:
					q[a].y = boden
		var brems := exp(-0.5 * dt)
		for a in anzahl:
			v[a] = ((q[a] - alt[a]) / dt).limit_length(9.0) * brems
			if not ok[a]: # Kette ist kuerzer als das Netz: einfach verlaengern
				q[a] = 2.0 * q[a - 1] - q[a - 2]
		normalen()
		for a in anzahl:
			if knochen[a] >= 0:
				aus[a] = Transform3D(rahmen(a) * ruhe[a], q[a])
		fest_alt = fest
		dauer = Time.get_ticks_usec() - start

var koerper: CharacterBody3D
var netze: Array[Tuchnetz] = []
var aufgaben: Array[int] = []
var ids := {}
var ruhe_um := {}
var zeit := 0.0
var rest_zeit := 0.0
var ort_alt := Vector3.ZERO
var tempo := Vector3.ZERO
var boe := 0.3
var erster := true
var kosten := 0 # Mikrosekunden im Hauptprogramm (nur fuer Messungen)
var aermel_kapseln: Array = [] # Aermel: Kapseln aus stoff_daten.gd ("<S>" = Seite)

func einrichten(k: CharacterBody3D, s: Skeleton3D) -> void:
	koerper = k
	s.add_child(self)
	var cfg: Dictionary = DATEN.AERMEL.get(k.art, {})
	aermel_kapseln = cfg.get("kapseln", [])
	for n in ["root", "hips", "chest", "neck", "thighR", "shinR", "footR", "thighL", "shinL", "footL", "upperarmR", "forearmR", "handR", "upperarmL", "forearmL", "handL", "wingR1", "wingR2", "wingL1", "wingL2"]:
		ids[n] = s.find_bone(n)
		ruhe_um[n] = s.get_bone_global_rest(ids[n]).affine_inverse()
	for q in ["R", "L"]:
		var t := Tuchnetz.new()
		var c: Dictionary = cfg.get(q, {})
		t.aermel = not c.is_empty()
		t.nu = int(c.get("CU", CU))
		t.nv = int(c.get("CV", CV))
		t.vz = -1.0 if q == "R" else 1.0
		t.oben = PackedVector3Array(c.oben if t.aermel else OBEN[q])
		for i in t.nu:
			t.laengen.append(float(c.laenge[i]) if t.aermel else LAENGE)
			if t.aermel:
				t.richtungen.append(c.richtung[i])
				t.halt_namen.append(c.halt[i])
				t.halt_spalten.append(Transform3D())
		for i in t.nu:
			for j in t.nv:
				_punkt(t, s, "wing%s%d_%d" % [q, i, j])
		_fertig(t, s, 1.0, 0.35)
		if not t.aermel:
			for i in CU: # Anfang: haengt gefaltet herunter
				for j in CV:
					var w := float(j) / (CV - 1)
					t.p[i * CV + j] = t.oben[i] + Vector3(t.vz * 0.16, -LAENGE * 0.97, -(0.10 + (0.05 if i % 2 == 0 else -0.05))) * w
		t.normalen()

func _punkt(t: Tuchnetz, s: Skeleton3D, n: String) -> void:
	var b := s.find_bone(n)
	var a := t.bind.size()
	t.knochen.append(b)
	if b >= 0:
		t.bind.append(s.get_bone_global_rest(b).origin)
		t.ok.append(1)
	else: # hinter dem letzten Knochen: erst dessen Ende, danach nur Fuellung
		t.bind.append(2.0 * t.bind[a - 1] - t.bind[a - 2])
		t.ok.append(1 if t.knochen[a - 1] >= 0 else 0)

func _fertig(t: Tuchnetz, s: Skeleton3D, dehn: float, falt: float) -> void:
	t.bauen(dehn, falt)
	t.normalen()
	for a in t.p.size():
		t.ruhe.append(t.rahmen(a).transposed() * s.get_bone_global_rest(t.knochen[a]).basis if t.knochen[a] >= 0 else Basis())
	netze.append(t)

func _warten() -> void:
	for a in aufgaben:
		WorkerThreadPool.wait_for_task_completion(a)
	aufgaben.clear()

func _exit_tree() -> void:
	_warten()

func _process_modification_with_delta(delta: float) -> void:
	var s := get_skeleton()
	if s == null or koerper == null or netze.is_empty():
		return
	_warten()
	var start := Time.get_ticks_usec()
	var ort := koerper.global_position
	var welt := s.global_transform
	welt.origin -= ort # alles relativ zur Figur, die Richtungen bleiben wie in der Welt
	var bew := {}
	var lage := {}
	for n in ids:
		lage[n] = welt * s.get_bone_global_pose(ids[n])
	for n in ["upperarmR", "upperarmL", "forearmR", "forearmL", "wingR1", "wingL1"]:
		bew[n] = lage[n] * ruhe_um[n]
	if erster: # Ruhelage in die Welt drehen
		for t in netze:
			for a in t.p.size():
				t.p[a] = welt * t.p[a]
	# --- Neue Rechnung anstossen. Beim kurzen Einfrieren nach Treffern sammelt sich die Zeit erst.
	rest_zeit += delta
	if delta > 0.0:
		var w := (ort - ort_alt) / delta if not erster else Vector3.ZERO
		tempo = tempo.lerp(w.limit_length(8.0) if w.length() < 60.0 else Vector3.ZERO, 1.0 - exp(-12.0 * delta))
	ort_alt = ort
	var rechne := rest_zeit > 0.005 or erster
	if rechne:
		var dt := clampf(rest_zeit, 0.004, 0.0167)
		rest_zeit = 0.0
		zeit += dt
		var ziel_boe := 0.25 + 0.13 * Vector2(tempo.x, tempo.z).length()
		if not koerper.boden:
			ziel_boe = maxf(ziel_boe, 1.5 if koerper.fliegt else 1.0)
		boe = lerpf(boe, ziel_boe, 1.0 - exp(-4.0 * dt))
		var boden := 0.012
		if not koerper.boden:
			var h: Dictionary = koerper.strahl(ort + Vector3.UP * 0.5, ort + Vector3.DOWN * 1.6)
			boden = h.position.y - ort.y + 0.012 if h else -100.0
		for t in netze:
			t.dt = dt
			t.zeit = zeit
			t.wind = -tempo * (1.0 + 0.12 * sin(2.3 * zeit))
			t.boe = boe
			t.boden = boden
			var q := "R" if t.vz < 0.0 else "L"
			t.halt = bew["upperarm" + q]
			if t.aermel:
				for i in t.nu:
					t.halt_spalten[i] = bew[t.halt_namen[i]]
				t.koerper_basis = (lage["root"] as Transform3D).basis.orthonormalized()
			var f: Basis = bew["wing%s1" % q].basis
			var g := f.x.length()
			t.fl = f.scaled(Vector3.ONE / g)
			t.auf = clampf((g / welt.basis.x.length() - 1.0) / 0.30, 0.0, 1.0)
			t.d0 = (lage["wing%s2" % q] as Transform3D).basis.y.normalized()
			_kapseln(t, lage)
	# --- Letztes Ergebnis zeigen, die Befestigung sitzt dabei genau auf der jetzigen Haltung
	if not erster:
		var zu := (welt * s.get_bone_global_pose(ids["root"])).affine_inverse()
		for t in netze:
			var h: Transform3D = bew["upperarmR" if t.vz < 0.0 else "upperarmL"]
			for i in t.nu:
				var hs: Transform3D = bew[t.halt_namen[i]] if t.aermel else h
				var weg := hs * t.oben[i] - t.fest_alt[i]
				for j in t.nv:
					var a := i * t.nv + j
					var x := t.aus[a]
					x.origin += weg * (1.0 - float(j) / t.nv)
					s.set_bone_pose(t.knochen[a], zu * x)
	if rechne:
		if erster:
			erster = false
			for t in netze:
				t.rechnen()
		else:
			aufgaben.append(WorkerThreadPool.add_task(netze[0].rechnen, true))
			aufgaben.append(WorkerThreadPool.add_task(netze[1].rechnen, true))
	kosten = Time.get_ticks_usec() - start

func _kapseln(t: Tuchnetz, l: Dictionary) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var r := PackedFloat32Array()
	var q := "R" if t.vz < 0.0 else "L"
	var liste := [["thighR", "shinR", 0.090], ["thighL", "shinL", 0.090], ["shinR", "footR", 0.066], ["shinL", "footL", 0.066], ["thighR", "thighL", 0.125], ["hips", "chest", 0.115],
		["chest", "neck", 0.13], ["upperarm" + q, "forearm" + q, 0.050], ["forearm" + q, "hand" + q, 0.048]]
	if t.aermel and not aermel_kapseln.is_empty():
		liste = [["shinR", "footR", 0.060], ["shinL", "footL", 0.060]]
		for x in aermel_kapseln:
			liste.append([String(x[0]).replace("<S>", q), String(x[1]).replace("<S>", q), float(x[2])])
	for k in liste:
		a.append(l[k[0]].origin)
		b.append(l[k[1]].origin)
		r.append(k[2])
	t.kapsel_a = a
	t.kapsel_b = b
	t.kapsel_r = r