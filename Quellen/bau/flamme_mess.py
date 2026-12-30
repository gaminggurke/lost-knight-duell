# Messen fuer flamme_masse.py: Schnitte, Hautinseln, Vorschlaege fuer Gelenke; Punktbilder mit Raster (nur CPU).
# Aufruf: blender -b -Y --python flamme_mess.py -- <work/flamme> [punkte.json]
import bpy, sys, os, json, math, numpy as np
arg = sys.argv[sys.argv.index('--') + 1:]
WORK = arg[0]; PJ = arg[1] if len(arg) > 1 else None
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK, 'flamme_basis.blend'))
o = bpy.data.objects['Flamme']; me = o.data; me.calc_loop_triangles()
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
NO = np.empty(nv * 3); me.vertices.foreach_get('normal', NO); NO = NO.reshape(-1, 3)
img = next(n.image for m in me.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and 'olor' in n.image.name)
bw, bh = img.size; PX = np.empty(bw * bh * 4, np.float32); img.pixels.foreach_get(PX); PX = PX.reshape(bh, bw, 4)
nl = len(me.loops); lv = np.empty(nl, np.int64); me.loops.foreach_get('vertex_index', lv)
uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) % 1.0
c = PX[np.clip((uv[:, 1] * bh).astype(int), 0, bh - 1), np.clip((uv[:, 0] * bw).astype(int), 0, bw - 1), :3]
col = np.zeros((nv, 3)); cn = np.zeros(nv); np.add.at(col, lv, c); np.add.at(cn, lv, 1); col /= np.maximum(cn, 1)[:, None]
np.save(os.path.join(WORK, 'farbe.npy'), col.astype(np.float32))
r, g, b = col.T; V = col.max(1); S = (V - col.min(1)) / np.maximum(V, 1e-4)
haut = (r > .55) & (g > .35) & (b > .25) & (r >= g) & (g >= b) & (r - b > .08) & ((r - b) / np.maximum(r, 1e-3) < .5)
x, y, z = co.T
def zeige(name, m):
    p = co[m]
    if len(p) == 0: print(name, 'leer'); return None
    print(name, len(p), 'mitte', p.mean(0).round(3), 'min', p.min(0).round(3), 'max', p.max(0).round(3)); return p.mean(0)
# Haende (Hautinseln an den Handgelenken)
zeige('HAND_L', haut & (x > .28) & (z > .9) & (z < 1.3))
zeige('HAND_R', haut & (x < -.28) & (z > .8) & (z < 1.2))
# Oberarm-Haut je Hoehe (oberhalb Kordelring)
for s, sg in (('R', -1), ('L', 1)):
    for zz in np.arange(1.20, 1.47, .02):
        m = haut & (abs(z - zz) < .01) & (sg * x > .10) & (sg * x < .30) & (y > -.16) & (y < .14)
        if m.sum() > 8: print('  OBERARM', s, round(zz, 2), m.sum(), co[m].mean(0).round(3), co[m].min(0).round(3), co[m].max(0).round(3))
# Hals und Rumpf (Haut in der Mitte)
for zz in np.arange(1.30, 1.56, .02):
    m = haut & (abs(z - zz) < .01) & (abs(x) < .09)
    if m.sum() > 8: print('  MITTE', round(zz, 2), m.sum(), co[m].mean(0).round(3), co[m].min(0).round(3), co[m].max(0).round(3))
# rote Kordelringe an den Oberarmen
rot = (r > .5) & (g < .3) & (b < .3)
zeige('KORDEL_R', rot & (x < -.12) & (z > 1.18) & (z < 1.36))
zeige('KORDEL_L', rot & (x > .12) & (z > 1.18) & (z < 1.36))
# Punktbilder mit Raster
def splat(blick, oben, mitte, breite, hoehe, ppm, maske=None, marken=(), rad=1):
    bl = np.array(blick, float); bl /= np.linalg.norm(bl); up = np.array(oben, float); up -= bl * up.dot(bl); up /= np.linalg.norm(up); rt = np.cross(bl, up)
    P, N, C = (co, NO, col) if maske is None else (co[maske], NO[maske], col[maske])
    q = P - np.array(mitte); xx, yy, d = q @ rt, q @ up, q @ bl
    W, Hh = int(breite * ppm), int(hoehe * ppm)
    ix = np.round(xx * ppm + W / 2).astype(int); iy = np.round(Hh / 2 - yy * ppm).astype(int)
    C = C * (0.45 + 0.55 * np.clip(-(N @ bl), 0, 1))[:, None]
    im = np.full((Hh * W, 3), .86); zb = np.full(Hh * W, np.inf); lst = []
    for dx in range(-rad, rad + 1):
        for dy in range(-rad, rad + 1):
            jx, jy = ix + dx, iy + dy; ok = (jx >= 0) & (jx < W) & (jy >= 0) & (jy < Hh)
            lin = jy[ok] * W + jx[ok]; np.minimum.at(zb, lin, d[ok]); lst.append((ok, lin))
    for ok, lin in lst:
        w = d[ok] <= zb[lin] + 1e-9; im[lin[w]] = C[ok][w]
    im = im.reshape(Hh, W, 3)
    # Raster: 2 cm hell, 10 cm dunkel (Weltkoordinaten der Bildachsen)
    m0 = np.array(mitte)
    for ax, vec, n in ((1, rt, W), (0, up, Hh)):
        w0 = m0 @ vec; lo_ = w0 - (n / 2) / ppm; hi_ = w0 + (n / 2) / ppm
        for k in np.arange(math.floor(lo_ / .02) * .02, hi_, .02):
            p = int(round((k - w0) * ppm + n / 2)) if ax == 1 else int(round(n / 2 - (k - w0) * ppm))
            if 0 <= p < n:
                dick = abs(k / .1 - round(k / .1)) < 1e-6
                if ax == 1: im[:, p] = im[:, p] * (.55 if dick else .85)
                else: im[p, :] = im[p, :] * (.55 if dick else .85)
    for pt, farbe in marken:
        q = np.array(pt) - m0; px_, py_ = int(round(q @ rt * ppm + W / 2)), int(round(Hh / 2 - q @ up * ppm))
        for dx in range(-4, 5):
            for dy in range(-4, 5):
                if dx * dx + dy * dy <= 16 and 0 <= px_ + dx < W and 0 <= py_ + dy < Hh: im[py_ + dy, px_ + dx] = farbe
    return im
def speichern(im, name):
    Hh, W, _ = im.shape; rgba = np.concatenate([im, np.ones((Hh, W, 1))], 2)[::-1].astype(np.float32)
    i = bpy.data.images.new(name, W, Hh); i.pixels.foreach_set(rgba.ravel()); i.filepath_raw = os.path.join(WORK, name + '.png'); i.file_format = 'PNG'; i.save()
MK = []
if PJ:
    P_ = json.load(open(PJ)); FAR = [(1, 0, 0), (0, .8, 0), (0, .3, 1), (1, .6, 0), (.8, 0, .8), (0, .8, .8)]
    MK = [(v, FAR[i % 6]) for i, (k, v) in enumerate(sorted(P_.items()))]
    print('MARKEN', sorted(P_.keys()))
ab = lambda *a: np.concatenate([np.concatenate(r, 1) for r in a], 0)
# Oberkoerper/Arme: vorn, links, rechts, oben
A = splat((0, 1, 0), (0, 0, 1), (0, 0, 1.18), 1.1, .7, 900, marken=MK)
B = splat((-1, 0, 0), (0, 0, 1), (0, 0, 1.18), .7, .7, 900, maske=x > -.02, marken=MK)
C = splat((1, 0, 0), (0, 0, 1), (0, 0, 1.18), .7, .7, 900, maske=x < .02, marken=MK)
speichern(np.concatenate([A, np.ones((A.shape[0], 8, 3)) * .2, B, np.ones((A.shape[0], 8, 3)) * .2, C], 1), 'mess_arme')
T = splat((0, 0, -1), (0, 1, 0), (0, .05, 1.2), 1.1, .7, 900, maske=(z > .9) & (z < 1.45), marken=MK)
speichern(T, 'mess_oben')
# Beine: vorn und links
L1 = splat((0, 1, 0), (0, 0, 1), (0, 0, .5), .7, 1.05, 700, maske=(y < .5), marken=MK)
L2 = splat((-1, 0, 0), (0, 0, 1), (0, .05, .5), .8, 1.05, 700, marken=MK)
speichern(np.concatenate([L1, np.ones((L1.shape[0], 8, 3)) * .2, L2], 1), 'mess_beine')
# Kopf/Hals: Seite und vorn
K1 = splat((-1, 0, 0), (0, 0, 1), (0, .02, 1.55), .5, .5, 1400, marken=MK, rad=2)
K2 = splat((0, 1, 0), (0, 0, 1), (0, 0, 1.55), .5, .5, 1400, maske=y < .05, marken=MK, rad=2)
speichern(np.concatenate([K1, np.ones((K1.shape[0], 8, 3)) * .2, K2], 1), 'mess_kopf')
print('FERTIG')