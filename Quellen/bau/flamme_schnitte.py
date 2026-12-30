# Analyse: waagerechte Schnitte durch flamme_basis, Teile je Schnitt (zusammenhaengende Umrisse) -> Bild + Tabelle.
# Aufruf: blender -b -Y --python flamme_schnitte.py -- <work/flamme> [z1,z2,...]
import bpy, sys, os, json, numpy as np
arg = sys.argv[sys.argv.index('--') + 1:]
WORK = arg[0]
HS = [float(x) for x in arg[1].split(',')] if len(arg) > 1 else [round(0.02 + 0.04 * k, 3) for k in range(44)]
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK, 'flamme_basis.blend'))
me = bpy.data.objects['Flamme'].data; me.calc_loop_triangles()
co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
T = np.empty(len(me.loop_triangles) * 3, np.int64); me.loop_triangles.foreach_get('vertices', T); T = T.reshape(-1, 3)
P = co[T]  # (n,3,3)
X0, X1, Y0, Y1, Z = -0.66, 0.66, -0.36, 0.56, 0.003
NX, NY = int((X1 - X0) / Z), int((Y1 - Y0) / Z)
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
rng = np.random.default_rng(3); FARB = rng.uniform(.15, .95, (4000, 3))
bilder = []; tab = {}
for h in HS:
    s = P[:, :, 2] - h; m = (s.min(1) < 0) & (s.max(1) > 0); p = P[m]; s = s[m]
    pts = []
    for i, j in ((0, 1), (1, 2), (2, 0)):
        c = (s[:, i] * s[:, j]) < 0
        t = (s[c, i] / (s[c, i] - s[c, j]))[:, None]; pts.append((np.where(c)[0], p[c, i] + (p[c, j] - p[c, i]) * t))
    idx = np.concatenate([a for a, _ in pts]); q = np.concatenate([b for _, b in pts])
    o = np.argsort(idx, kind='stable'); idx, q = idx[o], q[o]
    ok = np.r_[idx[1:] == idx[:-1], False]; A, B = q[ok], q[np.r_[False, ok[:-1]]]
    g = np.zeros((NY, NX), bool)
    for t in np.linspace(0, 1, 6):
        r = A + (B - A) * t; ix = ((r[:, 0] - X0) / Z).astype(int); iy = ((r[:, 1] - Y0) / Z).astype(int)
        k = (ix >= 0) & (ix < NX) & (iy >= 0) & (iy < NY); g[iy[k], ix[k]] = True
    occ = np.flatnonzero(g.ravel()); lut = -np.ones(NX * NY, np.int64); lut[occ] = np.arange(len(occ))
    yy, xx = occ // NX, occ % NX; E = []
    for dy, dx in ((0, 1), (1, 0), (1, 1), (1, -1)):
        y2, x2 = yy + dy, xx + dx; k = (y2 < NY) & (x2 >= 0) & (x2 < NX)
        nb = lut[y2[k] * NX + x2[k]]; v = nb >= 0; E.append(np.stack([np.arange(len(occ))[k][v], nb[v]], 1))
    E = np.concatenate(E) if E else np.zeros((0, 2), np.int64)
    lab = komponenten(len(occ), E) if len(occ) else np.zeros(0, np.int64)
    uq, inv, cnt = np.unique(lab, return_inverse=True, return_counts=True)
    teile = []
    for u in np.argsort(-cnt):
        if cnt[u] < 12: continue
        w = inv == u; x = X0 + xx[w] * Z; y = Y0 + yy[w] * Z
        teile.append([round(float(x.min()), 3), round(float(x.max()), 3), round(float(y.min()), 3), round(float(y.max()), 3), int(cnt[u])])
    tab[h] = teile
    img = np.full((NY, NX, 3), .93); img.reshape(-1, 3)[occ] = FARB[inv % 4000]
    bilder.append(img[::-1])  # +y (hinten) oben im Bild
print('SCHNITTE')
for h in HS:
    print('z=%.3f' % h, len(tab[h]), ' '.join('[x%.2f..%.2f y%.2f..%.2f n%d]' % tuple(t) for t in tab[h][:9]))
json.dump({str(k): v for k, v in tab.items()}, open(os.path.join(WORK, 'schnitte.json'), 'w'))
# Bildbogen: 8 Spalten, Hoehe von unten nach oben
nc = 8; nr = (len(bilder) + nc - 1) // nc; H2, W2 = NY + 4, NX + 4
mont = np.full((nr * H2, nc * W2, 3), .5)
for k, im in enumerate(bilder):
    r, c = k // nc, k % nc; mont[r * H2 + 2:r * H2 + 2 + NY, c * W2 + 2:c * W2 + 2 + NX] = im
rgba = np.concatenate([mont, np.ones(mont.shape[:2] + (1,))], 2)[::-1].astype(np.float32)
i = bpy.data.images.new('s', mont.shape[1], mont.shape[0]); i.pixels.foreach_set(rgba.ravel())
i.filepath_raw = os.path.join(WORK, 'schnitte.png'); i.file_format = 'PNG'; i.save()
json.dump({'hs': HS, 'nc': nc, 'zelle': [W2, H2]}, open(os.path.join(WORK, 'schnitte_info.json'), 'w'))
print('FERTIG')