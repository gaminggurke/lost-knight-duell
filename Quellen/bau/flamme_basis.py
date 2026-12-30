# Schritt 1 (Flammenschuetzin): drehen (Blick -Y), skalieren (Scheitel 1,75 m), Fuesse auf z=0,
# doppelte Punkte zusammenfuehren, lose Netzinseln als Objekt "Lose" abtrennen, Koerper reduzieren.
# Aufruf: blender -b -Y --python flamme_basis.py -- <w3-09_sf.glb> <work/flamme> [drehung_grad|auto] [scheitel_z_im_autobild|auto]
# Ergebnis: <work>/flamme_basis.blend (Objekte "Flamme" = Koerper, "Lose" = schwebende Teile mit Punkt-Attribut "insel"),
#           <work>/flamme_basis.json (Zahlen, Inselliste), <work>/vorschau_*.png (Punktbilder, nur CPU)
import bpy, sys, os, math, json, numpy as np
from mathutils import Matrix, Vector, kdtree
from mathutils.bvhtree import BVHTree
arg = sys.argv[sys.argv.index('--') + 1:]
QUELLE, WORK = arg[0], arg[1]
DREH = arg[2] if len(arg) > 2 else 'auto'
SCH = arg[3] if len(arg) > 3 else 'auto'
SCHEITEL = 1.75      # Schaedeldach wie Ritterin und Daemonin
DREIECKE = 330000    # wie die Daemonin
NAH = 0.004          # m: Inseln naeher am Koerper (oder darin steckend) gelten als verwachsen
os.makedirs(WORK, exist_ok=True)
info = {'quelle': os.path.basename(QUELLE)}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=QUELLE)
sc = bpy.context.scene
print('OBJEKTE', [(x.name, x.type) for x in sc.objects])
ms = [x for x in sc.objects if x.type == 'MESH']
o = max(ms, key=lambda x: len(x.data.vertices))
mw = o.matrix_world.copy()
for x in list(sc.objects):
    if x is not o: bpy.data.objects.remove(x)
o.parent = None; o.matrix_world = Matrix(); o.rotation_mode = 'XYZ'
me = o.data; me.transform(mw)
bpy.context.view_layer.objects.active = o; o.select_set(True)
info['roh'] = {'punkte': len(me.vertices), 'flaechen': len(me.polygons), 'material': [m.name for m in me.materials], 'uv': [u.name for u in me.uv_layers]}
print('ROH', info['roh'])
for i in bpy.data.images: print('BILD', i.name, tuple(i.size), i.colorspace_settings.name)

def basisbild():
    for m in me.materials:
        if not m or not m.use_nodes: continue
        for l in m.node_tree.links:
            if l.to_socket.name == 'Base Color' and l.from_node.type == 'TEX_IMAGE': return l.from_node.image
    for i in bpy.data.images:
        if 'olor' in i.name: return i
    return bpy.data.images[0]
BILD = basisbild(); print('FARBBILD', BILD.name)
bw, bh = BILD.size; PX = np.empty(bw * bh * 4, np.float32); BILD.pixels.foreach_get(PX); PX = PX.reshape(bh, bw, 4)

def feld(m):
    a = np.empty(len(m.vertices) * 3); m.vertices.foreach_get('co', a); return a.reshape(-1, 3)
def farben(m):
    nl = len(m.loops); lv = np.empty(nl, np.int64); m.loops.foreach_get('vertex_index', lv)
    uv = np.empty(nl * 2); m.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) % 1.0
    c = PX[np.clip((uv[:, 1] * bh).astype(int), 0, bh - 1), np.clip((uv[:, 0] * bw).astype(int), 0, bw - 1), :3]
    nv = len(m.vertices); col = np.zeros((nv, 3)); cnt = np.zeros(nv)
    np.add.at(col, lv, c); np.add.at(cnt, lv, 1); return col / np.maximum(cnt, 1)[:, None]
def komponenten(n, E):
    lab = np.arange(n, dtype=np.int64); a, b = E[:, 0], E[:, 1]
    while True:
        la, lb = lab[a], lab[b]; d = la != lb
        if not d.any(): return lab
        la, lb = la[d], lb[d]; np.minimum.at(lab, np.maximum(la, lb), np.minimum(la, lb))
        while True:
            l2 = lab[lab]
            if (l2 == lab).all(): break
            lab = l2

# bereinigen (wie daemon_basis), eigene Normalen weg (Tripo-Normalen sind ohnehin weich)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=1e-6)
bpy.ops.mesh.dissolve_degenerate(threshold=1e-7)
bpy.ops.mesh.delete_loose()
try: bpy.ops.mesh.customdata_custom_splitnormals_clear()
except Exception as e: print('NORMALEN', e)
bpy.ops.object.mode_set(mode='OBJECT')
me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
info['sauber'] = {'punkte': len(me.vertices), 'flaechen': len(me.polygons)}
print('SAUBER', info['sauber'])

# Inseln
co = feld(me); nv = len(co)
E = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get('vertices', E); E = E.reshape(-1, 2)
uq, inv = np.unique(komponenten(nv, E), return_inverse=True); cnt = np.bincount(inv)
KOERPER = int(np.argmax(cnt)); kb = inv == KOERPER
print('INSELN', len(cnt), 'Koerper', cnt[KOERPER], 'Rest', nv - cnt[KOERPER])
col = farben(me)

# Ausrichtung (nur Koerperinsel): Blick = Richtung der Gesichtshaut relativ zur Kopfmitte
ck = co[kb]; H0 = ck[:, 2].max() - ck[:, 2].min()
kopf = ck[:, 2] > ck[:, 2].max() - 0.13 * H0
oben = ck[:, 2] > ck[:, 2].max() - 0.03 * H0
hx, hy = np.median(ck[oben, 0]), np.median(ck[oben, 1])
nah = kopf & (abs(ck[:, 0] - hx) < 0.07 * H0) & (abs(ck[:, 1] - hy) < 0.07 * H0)
r, g, b = col[kb, 0], col[kb, 1], col[kb, 2]
haut = (r > .55) & (g > .35) & (b > .25) & (r >= g) & (g >= b) & (r - b > .08) & ((r - b) / np.maximum(r, 1e-3) < .5)
hk = nah & haut
f = ck[hk, :2].mean(0) - ck[nah, :2].mean(0) if hk.sum() > 30 else np.array([0., 0.])
phi = math.degrees(math.atan2(f[1], f[0])); roh_dreh = -90.0 - phi
fu = ck[:, 2] < ck[:, 2].min() + 0.025 * H0; kn = (ck[:, 2] > ck[:, 2].min() + 0.06 * H0) & (ck[:, 2] < ck[:, 2].min() + 0.10 * H0)
ff = ck[fu, :2].mean(0) - ck[kn, :2].mean(0)
print('BLICK Haut', hk.sum(), 'von', nah.sum(), 'Richtung', f.round(4), 'phi', round(phi, 1), 'Fuss-Richtung', ff.round(4), 'phi_fuss', round(math.degrees(math.atan2(ff[1], ff[0])), 1))
if DREH == 'auto':
    dreh = ((round(roh_dreh / 90.0) * 90.0 + 180) % 360) - 180
else: dreh = float(DREH)
print('DREHUNG roh', round(roh_dreh, 1), 'gewaehlt', dreh)
R = np.array(Matrix.Rotation(math.radians(dreh), 3, 'Z'))
cr = co @ R.T; ckr = cr[kb]
lo = ckr[:, 2].min()
# Scheitel: hoechster Punkt der Kopfmitte (wie daemon_basis), Profil zur Kontrolle
ob = ckr[:, 2] > ckr[:, 2].max() - 0.03 * H0
hx, hy = np.median(ckr[ob, 0]), np.median(ckr[ob, 1])
mitte = abs(ckr[:, 0] - hx) < .03 * H0
ztop = ckr[mitte, 2].max(); s = SCHEITEL / (ztop - lo)
if SCH != 'auto': s *= SCHEITEL / float(SCH)
print('SKALIERUNG', round(s, 5), 'roh-Hoehe Koerper', round(H0, 4), 'Kopfmitte roh', round(hx, 4), round(hy, 4))
ck2 = (ckr - [0, 0, lo]) * s
zt = (ztop - lo) * s
hxs, hys = hx * s, hy * s
print('KOPFPROFIL (z, Breite x, Tiefe y, Punkte) ab Scheitel der Mitte', round(zt, 4))
prof = []
for k in range(-6, 30):
    z1 = zt - k * 0.005
    sl = (abs(ck2[:, 2] - z1) < 0.0025) & (abs(ck2[:, 0] - hxs) < 0.16) & (abs(ck2[:, 1] - hys) < 0.16)
    if sl.sum():
        w = ck2[sl, 0].max() - ck2[sl, 0].min(); t = ck2[sl, 1].max() - ck2[sl, 1].min()
        prof.append((round(z1, 3), round(w, 3), round(t, 3), int(sl.sum()))); print('  ', prof[-1])
info['kopfprofil'] = prof
# Mitte: Median der Huefte (z 40..62 %), nah an der Kopfmitte
hb = (ck2[:, 2] > .40 * SCHEITEL) & (ck2[:, 2] < .62 * SCHEITEL) & (np.hypot(ck2[:, 0] - hxs, ck2[:, 1] - hys) < .30)
x0, y0 = np.median(ck2[hb, 0]), np.median(ck2[hb, 1])
print('MITTE Huefte', round(x0, 4), round(y0, 4), 'Kopf', round(hxs, 4), round(hys, 4), 'Fuesse', ck2[ck2[:, 2] < .05, :2].mean(0).round(4))
T = Matrix.Translation((-x0, -y0, -lo * s)) @ Matrix.Scale(s, 4) @ Matrix.Rotation(math.radians(dreh), 4, 'Z')
me.transform(T); me.update()
o.name = me.name = 'Flamme'
info.update({'drehung_grad': dreh, 'drehung_roh_grad': round(roh_dreh, 2), 'skalierung': s, 'mitte_verschoben': [float(x0), float(y0)]})

# Inseln einordnen: Abstand zum Koerper (KD-Baum), steckt im Koerper (naechste Flaeche, Normale)
co = feld(me)
me.calc_loop_triangles(); nt = len(me.loop_triangles)
TR = np.empty(nt * 3, np.int64); me.loop_triangles.foreach_get('vertices', TR); TR = TR.reshape(-1, 3)
trk = TR[kb[TR[:, 0]]]
bvh = BVHTree.FromPolygons(co.tolist(), trk.tolist())
kd = kdtree.KDTree(int(kb.sum()))
for i in np.where(kb)[0]: kd.insert(co[i], int(i))
kd.balance()
order = np.argsort(inv, kind='stable'); start = np.concatenate([[0], np.cumsum(cnt)])
inseln = []
for j in range(len(cnt)):
    if j == KOERPER: continue
    idx = order[start[j]:start[j + 1]]
    smp = idx if len(idx) <= 600 else idx[np.linspace(0, len(idx) - 1, 600).astype(int)]
    dmin = 9.0; drin = 0
    for i in smp:
        v = Vector(co[i]); d = kd.find(v)[2]; dmin = min(dmin, d)
        loc, nor, _, _ = bvh.find_nearest(v)
        if loc is not None and (v - loc).dot(nor) < 0: drin += 1
    p = co[idx]; lo_, hi_ = p.min(0), p.max(0); c = col[idx].mean(0)
    fr = drin / len(smp)
    art = 'innen' if fr > .98 else ('verwachsen' if (dmin < NAH or fr > .02) else 'lose')
    inseln.append({'j': j, 'punkte': int(len(idx)), 'mitte': ((lo_ + hi_) / 2).round(3).tolist(), 'min': lo_.round(3).tolist(), 'max': hi_.round(3).tolist(),
                   'groesse': np.sort(hi_ - lo_)[::-1].round(3).tolist(), 'abstand': round(dmin, 4), 'drin': round(fr, 3),
                   'farbe': '#%02x%02x%02x' % tuple(int(255 * min(1, max(0, x))) for x in c), 'art': art})
inseln.sort(key=lambda d: -d['punkte'])
for k, d in enumerate(inseln): d['insel'] = k
print('INSELN ausser Koerper', len(inseln), {a: sum(1 for d in inseln if d['art'] == a) for a in ('lose', 'verwachsen', 'innen')})
for d in inseln[:80]: print('  ', d['insel'], d['art'], d['punkte'], 'mitte', d['mitte'], 'groesse', d['groesse'], 'abstand', d['abstand'], 'drin', d['drin'], d['farbe'])
# Punkt-Attribut "insel" (Index in der Liste, Koerper -1), dann Lose abtrennen
ins_arr = np.full(len(cnt), -1, np.int64)
for d in inseln: ins_arr[d['j']] = d['insel']
at = me.attributes.new('insel', 'INT', 'POINT'); at.data.foreach_set('value', ins_arr[inv].astype(np.int32))
weg = np.zeros(len(cnt), bool)
for d in inseln:
    if d['art'] != 'verwachsen': weg[d['j']] = True
vm = weg[inv]
info['lose_punkte'] = int(vm.sum())
if vm.any():
    em = vm[E[:, 0]]
    pl = np.empty(len(me.polygons), np.int64); me.polygons.foreach_get('loop_start', pl)
    lv = np.empty(len(me.loops), np.int64); me.loops.foreach_get('vertex_index', lv)
    pm = vm[lv[pl]]
    me.vertices.foreach_set('select', vm); me.edges.foreach_set('select', em); me.polygons.foreach_set('select', pm)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    lose = [x for x in sc.objects if x is not o][0]; lose.name = lose.data.name = 'Lose'
else: lose = None
me.attributes.remove(me.attributes['insel'])
for x in sc.objects: x.select_set(False)
info['koerper_vor_reduktion'] = {'punkte': len(me.vertices), 'flaechen': len(me.polygons)}
# Koerper reduzieren
bpy.context.view_layer.objects.active = o; o.select_set(True)
me.calc_loop_triangles(); ntk = len(me.loop_triangles)
m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1.0, DREIECKE / ntk); bpy.ops.object.modifier_apply(modifier='d')
me = o.data; me.calc_loop_triangles()
import bmesh
bm = bmesh.new(); bm.from_mesh(me)
offen = sum(1 for e in bm.edges if len(e.link_faces) == 1); mehr = sum(1 for e in bm.edges if len(e.link_faces) > 2); bm.free()
E2 = np.empty(len(me.edges) * 2, np.int64); me.edges.foreach_get('vertices', E2); E2 = E2.reshape(-1, 2)
nins = len(np.unique(komponenten(len(me.vertices), E2)))
a = feld(me)
info['koerper'] = {'punkte': len(me.vertices), 'dreiecke': len(me.loop_triangles), 'offene_kanten': offen, 'mehrfach_kanten': mehr, 'inseln': nins,
                   'min': a.min(0).round(4).tolist(), 'max': a.max(0).round(4).tolist()}
if lose:
    al = feld(lose.data); lose.data.calc_loop_triangles()
    info['lose'] = {'punkte': len(lose.data.vertices), 'dreiecke': len(lose.data.loop_triangles), 'min': al.min(0).round(3).tolist(), 'max': al.max(0).round(3).tolist()}
info['inseln'] = inseln
print('FERTIG', json.dumps({k: info[k] for k in ('koerper', 'lose') if k in info}))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, 'flamme_basis.blend'), compress=True)
json.dump(info, open(os.path.join(WORK, 'flamme_basis.json'), 'w'), indent=1, ensure_ascii=False)

# Punktbilder ohne GPU (nur zur Kontrolle von Drehung, Scheitel und losen Teilen)
def punkte(ob, signal=None):
    m = ob.data; p = feld(m); n = np.empty(len(m.vertices) * 3); m.vertices.foreach_get('normal', n)
    c = farben(m) if signal is None else np.tile(signal, (len(p), 1))
    return p, n.reshape(-1, 3), c
def splat(teile, blick, oben, mitte, breite, hoehe, ppm, linien=(), rad=1):
    bl = np.array(blick, float); bl /= np.linalg.norm(bl); up = np.array(oben, float); up -= bl * up.dot(bl); up /= np.linalg.norm(up); rt = np.cross(bl, up)
    P = np.concatenate([t[0] for t in teile]); N = np.concatenate([t[1] for t in teile]); C = np.concatenate([t[2] for t in teile])
    q = P - np.array(mitte); x, y, d = q @ rt, q @ up, q @ bl
    W, Hh = int(breite * ppm), int(hoehe * ppm)
    ix = np.round(x * ppm + W / 2).astype(int); iy = np.round(Hh / 2 - y * ppm).astype(int)
    C = C * (0.45 + 0.55 * np.clip(-(N @ bl), 0, 1))[:, None]
    img = np.full((Hh * W, 3), .82); zb = np.full(Hh * W, np.inf); lst = []
    for dx in range(-rad, rad + 1):
        for dy in range(-rad, rad + 1):
            jx, jy = ix + dx, iy + dy; ok = (jx >= 0) & (jx < W) & (jy >= 0) & (jy < Hh)
            lin = jy[ok] * W + jx[ok]; np.minimum.at(zb, lin, d[ok]); lst.append((ok, lin))
    for ok, lin in lst:
        w = d[ok] <= zb[lin] + 1e-9; img[lin[w]] = C[ok][w]
    img = img.reshape(Hh, W, 3)
    for z, farbe, dick in linien:
        row = int(round(Hh / 2 - (z - mitte[2]) * ppm))
        if 0 <= row < Hh: img[max(0, row - dick + 1):row + 1, :, :] = farbe
    return img
def speichern(img, name):
    Hh, W, _ = img.shape; rgba = np.concatenate([img, np.ones((Hh, W, 1))], 2)[::-1].astype(np.float32)
    im = bpy.data.images.new(name, W, Hh); im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = os.path.join(WORK, name + '.png'); im.file_format = 'PNG'; im.save()
GRUEN = np.array([0.1, 0.95, 0.3])
tk = punkte(o); tl = punkte(lose) if lose else None; tls = punkte(lose, GRUEN) if lose else None
alle = np.concatenate([tk[0]] + ([tl[0]] if lose else []))
lo3, hi3 = alle.min(0), alle.max(0); mid = (lo3 + hi3) / 2
br = max(hi3[0] - lo3[0], hi3[1] - lo3[1]) + .2; ho = hi3[2] - lo3[2] + .2
L = [(z, (.6, .6, .6), 1) for z in np.arange(0, 2.01, .25)] + [(SCHEITEL, (.9, .1, .1), 2)]
teile_s = [tk] + ([tls] if lose else [])
i1 = splat(teile_s, (0, 1, 0), (0, 0, 1), (mid[0], 0, mid[2]), br, ho, 420, L)
i2 = splat(teile_s, (-1, 0, 0), (0, 0, 1), (0, mid[1], mid[2]), br, ho, 420, L)
i3 = splat(teile_s, (0, -1, 0), (0, 0, 1), (mid[0], 0, mid[2]), br, ho, 420, L)
hh = min(i1.shape[0], i2.shape[0], i3.shape[0])
speichern(np.concatenate([i1[:hh], np.ones((hh, 6, 3)) * .3, i2[:hh], np.ones((hh, 6, 3)) * .3, i3[:hh]], 1), 'vorschau_ganz')
LK = [(z, (.55, .55, .55), 1) for z in np.arange(1.45, 1.86, .01)] + [(z, (.3, .3, .3), 2) for z in np.arange(1.5, 1.86, .05)] + [(SCHEITEL, (.9, .1, .1), 2)]
hz = SCHEITEL - .12
k1 = splat([tk], (0, 1, 0), (0, 0, 1), (hxs - x0, 0, hz), .44, .44, 2200, LK, rad=2)
k2 = splat([tk], (-1, 0, 0), (0, 0, 1), (0, hys - y0, hz), .44, .44, 2200, LK, rad=2)
k3 = splat([tk], (0, -1, 0), (0, 0, 1), (hxs - x0, 0, hz), .44, .44, 2200, LK, rad=2)
speichern(np.concatenate([k1, np.ones((k1.shape[0], 6, 3)) * .3, k2, np.ones((k1.shape[0], 6, 3)) * .3, k3], 1), 'vorschau_kopf')
print('VORSCHAU fertig')