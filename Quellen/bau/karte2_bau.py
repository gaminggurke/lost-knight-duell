# Karte 2 (Whitechapel), Schritt 2: optimieren, Spielfeld bestimmen, fuer Godot exportieren.
# Eingabe work/karte2_roh.blend (aus karte2_roh.py). Ausgabe work/karte2.glb, work/karte2.blend, <spiel>/karte2_feld.gd
# Aufruf: blender -b -Y --python karte2_bau.py -- <work> <spielordner> [nur_feld]
import bpy, bmesh, sys, os, math, re
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
arg = sys.argv[sys.argv.index('--') + 1:]
WORK, SPIEL = arg[0], arg[1]
NUR_FELD = 'nur_feld' in arg
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK, 'karte2_roh.blend'))
sc = bpy.context.scene
def dreiecke():
    return sum(len(p.vertices) - 2 for o in sc.objects if o.type == 'MESH' for p in o.data.polygons)
print('VORHER Dreiecke', dreiecke())

# --- Baum: nach Material trennen, jedes Teil behaelt nur seine UV-Karte (Laub: leafUV, Stamm: Orco)
baum = bpy.data.objects['tree.001']
bpy.ops.object.select_all(action='DESELECT'); baum.select_set(True); bpy.context.view_layer.objects.active = baum
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
for o in list(bpy.context.selected_objects):
    m = o.material_slots[0].material
    uvn = next((n for n in m.node_tree.nodes if n.type == 'UVMAP'), None)
    behalten = uvn.uv_map if uvn else 'Orco'
    for u in list(o.data.uv_layers):
        if u.name != behalten: o.data.uv_layers.remove(u)
    o.data.uv_layers[0].active_render = True
    if uvn: uvn.uv_map = o.data.uv_layers[0].name
    o.name = 'baum-' + ('stamm' if m.name == 'arbre-tronc' else m.name)
    print('BAUM', o.name, len(o.data.polygons), [u.name for u in o.data.uv_layers])

# --- Ausduennen: sehr feine Zierteile stark, Fenster und Gesimse behutsam (erst ebene Flaechen zusammenfassen)
STARK = {'fence': 0.2, 'fence-coin': 0.3, 'lampadaire': 0.3, 'baum-stamm': 0.12, 'Cylinder.002': 0.5}
def anwenden(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
for o in [o for o in sc.objects if o.type == 'MESH']:
    n0 = len(o.data.polygons)
    if o.name in STARK:
        m = o.modifiers.new('c', 'DECIMATE'); m.decimate_type = 'COLLAPSE'; m.ratio = STARK[o.name]
    elif re.match(r'bat\d+-(fenetres|moulure|rembarde)', o.name):
        m = o.modifiers.new('p', 'DECIMATE'); m.decimate_type = 'DISSOLVE'; m.angle_limit = math.radians(2); m.delimit = {'UV', 'MATERIAL', 'SEAM', 'SHARP'}
        if 'fenetres' in o.name:
            m2 = o.modifiers.new('c', 'DECIMATE'); m2.decimate_type = 'COLLAPSE'; m2.ratio = 0.55
    else:
        continue
    if not NUR_FELD: anwenden(o)
    print('DUENN', o.name, n0, '->', len(o.data.polygons))
print('NACHHER Dreiecke', dreiecke())

# --- Abschluesse: offene Enden der Strasse und des Hinterhofs mit Kopien vorhandener Haeuser schliessen.
# Quelle: Haus der Westseite (Fassade zeigt nach +x). Ziel: Fassadenmitte T am Rand, Fassade zeigt in Richtung n ins Feld.
from mathutils import Matrix
def gruppe(nr):
    st = next(o for o in sc.objects if re.match(r'bat%d-structure' % nr, o.name) and o.location.x < 8 and
              max((o.matrix_world @ Vector(c)).x for c in o.bound_box) < 3 and max((o.matrix_world @ Vector(c)).y for c in o.bound_box) < 0)
    bb = [st.matrix_world @ Vector(c) for c in st.bound_box]
    lo = Vector((min(p.x for p in bb), min(p.y for p in bb), 0)); hi = Vector((max(p.x for p in bb), max(p.y for p in bb), 0))
    teile = []
    for o in sc.objects:
        if o.type != 'MESH' or not o.name.startswith('bat%d-' % nr): continue
        c = sum((o.matrix_world @ Vector(k) for k in o.bound_box), Vector()) / 8
        if lo.x - 1 < c.x < hi.x + 1 and lo.y - 1 < c.y < hi.y + 1: teile.append(o)
    return teile, lo, hi
def abschluss(nr, T, n, name):
    teile, lo, hi = gruppe(nr)
    F = Vector((hi.x, (lo.y + hi.y) / 2, 0))
    w = math.atan2(n[1], n[0])
    M = Matrix.Translation(Vector((T[0], T[1], 0))) @ Matrix.Rotation(w, 4, 'Z') @ Matrix.Translation(-F)
    for o in teile:
        k = o.copy(); k.name = o.name.split('.')[0] + '.' + name
        for c in o.users_collection: c.objects.link(k)
        k.matrix_world = M @ o.matrix_world
    print('ABSCHLUSS', name, 'bat%d' % nr, 'breit', round(hi.y - lo.y, 1), 'tief', round(hi.x - lo.x, 1), 'teile', len(teile))
def mitte(a, b): return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
# Sueden: Strasse endet bei y=-74,34 (x 1..14,25)
abschluss(6, (7.7, -74.40), (0, 1), 'sued')
# Nordosten: schraeger Rand von (30,0 5,5) nach (42,5 17,5), Feld liegt nordwestlich
A, B = Vector((30.0, 5.5)), Vector((42.5, 17.5)); d = (B - A).normalized(); nn = Vector((-d.y, d.x))
abschluss(7, A + d * 5.4 - nn * 0.1, nn, 'nordost1')
abschluss(4, A + d * 13.2 - nn * 0.1, nn, 'nordost2')
# Hinterhof: Nordrand y=-30,5 (x 19..32), Ostrand x=32 (y -38..-30,5 und -58..-53), Suedrand y=-58 (x 21..32)
abschluss(7, (25.6, -30.45), (0, -1), 'hofnord')
abschluss(5, (32.05, -34.3), (-1, 0), 'hofost1')
abschluss(8, (26.5, -58.05), (0, 1), 'hofsued')
abschluss(3, (32.05, -56.9), (-1, 0), 'hofost2')
# Nordwesten: breite Luecke zwischen bat12 und bat1.002 (fuehrt nur hinter die Haeuser an den Kartenrand)
A, B = Vector((19.7, 21.0)), Vector((25.5, 31.15)); d = (B - A).normalized(); nn = Vector((d.y, -d.x))
abschluss(7, (A + B) / 2 - nn * 0.3, nn, 'nordwest')

# --- Boden ringsum (unter allem, damit hinter Luecken und von oben kein Nichts zu sehen ist), gleiche Kachelung wie ground1
g1 = bpy.data.objects['ground1']
uvl = g1.data.uv_layers.active.data
wa = sum(p.area for p in g1.data.polygons) * g1.scale.x * g1.scale.y
ua = 0.0
for p in g1.data.polygons:
    u = [uvl[li].uv for li in p.loop_indices]
    ua += 0.5 * abs(sum(u[i].x * u[i - 1].y - u[i - 1].x * u[i].y for i in range(len(u))))
dichte = math.sqrt(ua / wa)
me = bpy.data.meshes.new('aussenboden'); bm = bmesh.new()
R = 300.0; vs = [bm.verts.new((x, y, -0.12)) for x, y in ((-R + 18, -R - 17), (R + 18, -R - 17), (R + 18, R - 17), (-R + 18, R - 17))]
fa = bm.faces.new(vs); uv = bm.loops.layers.uv.new('UVMap')
for l in fa.loops: l[uv].uv = (l.vert.co.x * dichte, l.vert.co.y * dichte)
bm.to_mesh(me); bm.free()
ab = bpy.data.objects.new('aussenboden', me); sc.collection.objects.link(ab)
# eigenes schlichtes Material: die Bodentexturen sind gebacken (Raender verschmiert), als Kachel taugen sie nicht
am = bpy.data.materials.new('aussenboden'); am.use_nodes = True
pb = next(n for n in am.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
pb.inputs['Base Color'].default_value = (0.045, 0.047, 0.052, 1); pb.inputs['Roughness'].default_value = 0.9
me.materials.append(am)
print('AUSSENBODEN Kachel je m', round(dichte, 3))

# --- Spielfeld: Raster 0,25 m. Strasse = Boden darunter und nicht im Haus. Im Haus heisst: von oben liegt ein Haus darueber
# und in Hueft-Hoehe treffen die Strahlen in mindestens 3 von 4 Richtungen die Innenseite seiner Mauern (unter
# Dachvorspruengen und Gesimsen trifft man dagegen die Aussenseite). Rand als Vieleck.
dg = bpy.context.evaluated_depsgraph_get()
def bvh(objs):
    V = []; P = []
    for o in objs:
        me = o.evaluated_get(dg).data; mw = o.matrix_world; b = len(V)
        V += [mw @ v.co for v in me.vertices]; P += [[b + i for i in p.vertices] for p in me.polygons]
    return BVHTree.FromPolygons(V, P)
haus = [o for o in sc.objects if o.type == 'MESH' and re.match(r'bat\d+-(structure|toiture)', o.name)]
# fuer den Innen-Test auch Fenster und Gesimse: grosse Schaufenster sind sonst Loecher in den Mauern
huelle = [o for o in sc.objects if o.type == 'MESH' and re.match(r'bat\d+-(structure|toiture|fenetres|moulure|rembarde)', o.name)]
boden = [o for o in sc.objects if o.type == 'MESH' and re.match(r'(ground\d|trottoir|terre)$', o.name)]
TH = bvh(haus); TB = bvh(boden); TW = bvh(huelle)
S = 0.25; X0, X1, Y0, Y1 = -10.0, 46.0, -80.0, 46.0
def im_haus(x, y):
    if TH.ray_cast(Vector((x, y, 60)), Vector((0, 0, -1)))[0] is None: return False
    innen = 0
    for z in (0.6, 1.6):
        m = Vector((x, y, z))
        for r in (Vector((1, 0, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), Vector((0, -1, 0))):
            h = TW.ray_cast(m, r, 30.0)
            if h[0] is not None and h[1].dot(r) > 0: innen += 1
    return innen >= 5
nx, ny = int((X1 - X0) / S), int((Y1 - Y0) / S)
feld = np.zeros((ny, nx), bool)
for j in range(ny):
    for i in range(nx):
        x, y = X0 + (i + .5) * S, Y0 + (j + .5) * S
        if im_haus(x, y): continue
        h = TB.ray_cast(Vector((x, y, 3)), Vector((0, 0, -1)))
        if h[0] is not None and -0.5 < h[0].z < 1.0: feld[j, i] = True
print('FELD Zellen', int(feld.sum()), 'von', feld.size)
# groesste zusammenhaengende Flaeche
from collections import deque
lab = np.zeros(feld.shape, int); k = 0; groesse = {}
for j in range(ny):
    for i in range(nx):
        if feld[j, i] and not lab[j, i]:
            k += 1; q = deque([(j, i)]); lab[j, i] = k; n = 0
            while q:
                a, b = q.popleft(); n += 1
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    c, d = a + da, b + db
                    if 0 <= c < ny and 0 <= d < nx and feld[c, d] and not lab[c, d]: lab[c, d] = k; q.append((c, d))
            groesse[k] = n
haupt = max(groesse, key=groesse.get); print('FELD Teile', sorted(groesse.values())[-5:])
feld = lab == haupt
# Schmale Gassen hinter den Haeusern (unter 4,5 m breit) gehoeren nicht dazu: Kern = mindestens 2,25 m vom Rand,
# daraus 5 Zellen zurueck wachsen (nur im Feld). Der Durchgang zum Hinterhof (zwischen den Haeusern bei y -48..-45) bleibt.
def abstand(f):
    INF = 10 ** 6; d = np.where(f, INF, 0).astype(np.int64)
    for j in range(ny):
        for i in range(nx):
            if d[j, i]: d[j, i] = min(d[j, i], (d[j - 1, i] + 1) if j else 1, (d[j, i - 1] + 1) if i else 1)
    for j in range(ny - 1, -1, -1):
        for i in range(nx - 1, -1, -1):
            if d[j, i]: d[j, i] = min(d[j, i], (d[j + 1, i] + 1) if j < ny - 1 else 1, (d[j, i + 1] + 1) if i < nx - 1 else 1)
    return d
kern = abstand(feld) >= 10
neu = kern.copy()
for schritt in range(10):
    w = neu.copy()
    w[1:, :] |= neu[:-1, :]; w[:-1, :] |= neu[1:, :]; w[:, 1:] |= neu[:, :-1]; w[:, :-1] |= neu[:, 1:]
    w[1:, 1:] |= neu[:-1, :-1]; w[:-1, :-1] |= neu[1:, 1:]; w[1:, :-1] |= neu[:-1, 1:]; w[:-1, 1:] |= neu[1:, :-1] # auch schraeg: Ecken bleiben eckig
    neu = w & feld
for j in range(ny):
    for i in range(nx):
        x, y = X0 + (i + .5) * S, Y0 + (j + .5) * S
        if 11.5 < x < 22.5 and -49.5 < y < -44.5 and feld[j, i]: neu[j, i] = True
lab2 = np.zeros(feld.shape, int); k = 0; gr2 = {}
for j in range(ny):
    for i in range(nx):
        if neu[j, i] and not lab2[j, i]:
            k += 1; q = deque([(j, i)]); lab2[j, i] = k; n = 0
            while q:
                a, b = q.popleft(); n += 1
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    c, d = a + da, b + db
                    if 0 <= c < ny and 0 <= d < nx and neu[c, d] and not lab2[c, d]: lab2[c, d] = k; q.append((c, d))
            gr2[k] = n
feld = lab2 == max(gr2, key=gr2.get)
print('FELD ohne Gassen', int(feld.sum()), 'Zellen, Teile', sorted(gr2.values())[-4:])
# Rand verfolgen: Kanten zwischen Feld- und Nicht-Feld-Zellen zu Schleifen verbinden
kanten = {}
def kante(a, b): kanten.setdefault(a, []).append(b)
for j in range(ny):
    for i in range(nx):
        if not feld[j, i]: continue
        if j == 0 or not feld[j - 1, i]: kante((i, j), (i + 1, j))
        if i == nx - 1 or not feld[j, i + 1]: kante((i + 1, j), (i + 1, j + 1))
        if j == ny - 1 or not feld[j + 1, i]: kante((i + 1, j + 1), (i, j + 1))
        if i == 0 or not feld[j, i - 1]: kante((i, j + 1), (i, j))
schleifen = []
while kanten:
    s = next(iter(kanten)); p = s; L = []
    while True:
        L.append(p); n = kanten[p].pop()
        if not kanten[p]: del kanten[p]
        p = n
        if p == s: break
    schleifen.append(L)
def flaeche(L): return 0.5 * sum(L[i][0] * L[i - 1][1] - L[i - 1][0] * L[i][1] for i in range(len(L)))
aussen = max(schleifen, key=lambda L: abs(flaeche(L)))
pts = [(X0 + a * S, Y0 + b * S) for a, b in aussen]
def rdp(P, eps):
    if len(P) < 3: return P
    a, b = np.array(P[0]), np.array(P[-1]); d = b - a; nd = np.linalg.norm(d)
    dist = [abs(np.cross(d, np.array(p) - a)) / nd if nd > 1e-9 else np.linalg.norm(np.array(p) - a) for p in P]
    i = int(np.argmax(dist))
    if dist[i] > eps: return rdp(P[:i + 1], eps)[:-1] + rdp(P[i:], eps)
    return [P[0], P[-1]]
# geschlossene Schleife: am entferntesten Punkt teilen
i2 = int(np.argmax([math.dist(pts[0], p) for p in pts]))
poly = rdp(pts[:i2 + 1], 0.2)[:-1] + rdp(pts[i2:] + [pts[0]], 0.2)[:-1]
for L in schleifen:
    if L is not aussen: print('FELD Loch bei', X0 + L[0][0] * S, Y0 + L[0][1] * S, 'Zellen', abs(flaeche(L)))
print('FELD Vieleck', len(aussen), '->', len(poly), 'Punkte, Flaeche', round(abs(flaeche(aussen)) * S * S), 'm2, Loecher', len(schleifen) - 1)
# Godot: x bleibt, z = -y
gd = ['extends RefCounted', '## Spielfeld der Karte Whitechapel (erzeugt von Quellen/bau/karte2_bau.py, nicht von Hand aendern):',
      '## Rand der Strasse in Godot-Koordinaten (x, z). Ausserhalb liegen Haeuser oder nichts.',
      'const RAND: Array[Vector2] = [' + ', '.join('Vector2(%.2f, %.2f)' % (x, -y) for x, y in poly) + ']']
# Laternen: Glasflaechen der Strassenlaternen zu Koepfen zusammenfassen (Godot-Koordinaten)
la = bpy.data.objects['lampadaire']; gi = [i for i, s in enumerate(la.material_slots) if s.material and s.material.name == 'lampadaire-verre']
kl = []
for p in la.data.polygons:
    if p.material_index not in gi: continue
    c = la.matrix_world @ p.center
    for g in kl:
        if (g[0] / g[1] - c).length < 1.0: g[0] += c * p.area; g[1] += p.area; break
    else: kl.append([c * p.area, p.area])
lampen = [g[0] / g[1] for g in kl if g[1] > 0.01]
print('LAMPEN', len(lampen), [tuple(round(v, 1) for v in l) for l in lampen][:6])
gd.append('## Koepfe der Strassenlaternen (Glas), dort leuchten die Gaslichter')
gd.append('const LAMPEN: Array[Vector3] = [' + ', '.join('Vector3(%.2f, %.2f, %.2f)' % (l.x, l.z, -l.y) for l in lampen) + ']')
# --- Hochebene: alles, worauf man stehen kann (Strasse, Haeuser, Daecher, Hoefe). Dahinter geht es in den Abgrund.
# Raster 0,5 m ueber die ganze Karte: Strahl von oben trifft Geometrie (ohne Aussenboden, Zeppelin, Laub). Kleine Luecken
# bis 1 m werden geschlossen, Loecher gefuellt. Rand als Vieleck PLATEAU; im Spiel liegt die Grenze ein paar Meter weiter draussen.
alles = [o for o in sc.objects if o.type == 'MESH' and not re.match(r'(aussenboden|zeppelin|Leaves|baum-arbre|3td_Africa|DryWeeds|fgrass)', o.name)]
TA = bvh(alles)
lo = Vector((1e9, 1e9)); hi = Vector((-1e9, -1e9))
for o in alles:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c); lo.x = min(lo.x, w.x); lo.y = min(lo.y, w.y); hi.x = max(hi.x, w.x); hi.y = max(hi.y, w.y)
S2 = 0.5; PX0, PY0 = math.floor(lo.x) - 4.0, math.floor(lo.y) - 4.0
pnx, pny = int((hi.x + 4.0 - PX0) / S2) + 1, int((hi.y + 4.0 - PY0) / S2) + 1
pl = np.zeros((pny, pnx), bool)
for j in range(pny):
    for i in range(pnx):
        h = TA.ray_cast(Vector((PX0 + (i + .5) * S2, PY0 + (j + .5) * S2, 80.0)), Vector((0, 0, -1)), 120.0)
        if h[0] is not None and h[0].z > -1.0: pl[j, i] = True
print('PLATEAU Raster', pnx, 'x', pny, 'belegt', int(pl.sum()), 'Bereich', tuple(round(v, 1) for v in lo), tuple(round(v, 1) for v in hi))
def wachsen(f, n, rein):
    for _ in range(n):
        w = f.copy()
        if rein:
            w[1:, :] |= f[:-1, :]; w[:-1, :] |= f[1:, :]; w[:, 1:] |= f[:, :-1]; w[:, :-1] |= f[:, 1:]
        else:
            w[1:, :] &= f[:-1, :]; w[:-1, :] &= f[1:, :]; w[:, 1:] &= f[:, :-1]; w[:, :-1] &= f[:, 1:]
        f = w
    return f
pl = wachsen(wachsen(pl, 2, True), 2, False)
def teile(f):
    lb = np.zeros(f.shape, int); k = 0; gr = {}
    H, W = f.shape
    for j in range(H):
        for i in range(W):
            if f[j, i] and not lb[j, i]:
                k += 1; q = deque([(j, i)]); lb[j, i] = k; n = 0
                while q:
                    a, b = q.popleft(); n += 1
                    for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        c, d = a + da, b + db
                        if 0 <= c < H and 0 <= d < W and f[c, d] and not lb[c, d]: lb[c, d] = k; q.append((c, d))
                gr[k] = n
    return lb, gr
lb, gr = teile(pl)
pl = lb == max(gr, key=gr.get)
lb, gr = teile(~pl) # Loecher fuellen: alles Freie, das nicht mit dem Rand verbunden ist
for k in gr:
    m = lb == k
    if not (m[0, :].any() or m[-1, :].any() or m[:, 0].any() or m[:, -1].any()): pl |= m
def umriss(f, x0, y0, s, eps):
    H, W = f.shape; kn = {}
    def ka(a, b): kn.setdefault(a, []).append(b)
    for j in range(H):
        for i in range(W):
            if not f[j, i]: continue
            if j == 0 or not f[j - 1, i]: ka((i, j), (i + 1, j))
            if i == W - 1 or not f[j, i + 1]: ka((i + 1, j), (i + 1, j + 1))
            if j == H - 1 or not f[j + 1, i]: ka((i + 1, j + 1), (i, j + 1))
            if i == 0 or not f[j, i - 1]: ka((i, j + 1), (i, j))
    sl = []
    while kn:
        s0 = next(iter(kn)); p = s0; L = []
        while True:
            L.append(p); n = kn[p].pop()
            if not kn[p]: del kn[p]
            p = n
            if p == s0: break
        sl.append(L)
    au = max(sl, key=lambda L: abs(flaeche(L)))
    ps = [(x0 + a * s, y0 + b * s) for a, b in au]
    k2 = int(np.argmax([math.dist(ps[0], p) for p in ps]))
    return rdp(ps[:k2 + 1], eps)[:-1] + rdp(ps[k2:] + [ps[0]], eps)[:-1], abs(flaeche(au)) * s * s
plateau, pfl = umriss(pl, PX0, PY0, S2, 0.35)
print('PLATEAU Vieleck', len(plateau), 'Punkte, Flaeche', round(pfl), 'm2')
gd.append('## Hochebene: Strasse, Haeuser und Daecher (Godot x, z). Dahinter liegt der Abgrund; die Grenze liegt etwas weiter draussen.')
gd.append('const PLATEAU: Array[Vector2] = [' + ', '.join('Vector2(%.2f, %.2f)' % (x, -y) for x, y in plateau) + ']')
pbild = np.where(pl, 255, 0).astype(np.uint8)[::-1]
with open(os.path.join(WORK, 'karte2_plateau.pgm'), 'wb') as h: h.write(b'P5 %d %d 255\n' % (pnx, pny)); h.write(pbild.tobytes())
with open(os.path.join(WORK, 'karte2_plateau.txt'), 'w') as h: h.write('%f %f %f\n' % (PX0, PY0, S2))
open(os.path.join(SPIEL, 'karte2_feld.gd'), 'w').write('\n'.join(gd) + '\n')
np.save(os.path.join(WORK, 'karte2_feld.npy'), feld)
bild = (np.where(feld, 255, np.where(lab > 0, 110, 0))).astype(np.uint8)[::-1]
with open(os.path.join(WORK, 'karte2_feld.pgm'), 'wb') as h: h.write(b'P5 %d %d 255\n' % (nx, ny)); h.write(bild.tobytes())
print('FELD geschrieben')
if NUR_FELD: sys.exit(0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, 'karte2.blend'))
bpy.ops.object.select_all(action='SELECT')
# glTF mit getrennten Dateien: Bilder einzeln (JPEG, Laub/Gras mit Alpha als PNG), keine Datei ueber 100 MB (GitHub)
AUS = os.path.join(WORK, 'karte2_gltf')
import shutil
shutil.rmtree(AUS, ignore_errors=True); os.makedirs(AUS)
bpy.ops.export_scene.gltf(filepath=os.path.join(AUS, 'karte2.gltf'), export_format='GLTF_SEPARATE', export_texture_dir='tex',
                          export_image_format='JPEG', export_jpeg_quality=92, export_apply=True, export_yup=True,
                          export_animations=False, export_cameras=False, export_lights=False)
print('EXPORT OK')