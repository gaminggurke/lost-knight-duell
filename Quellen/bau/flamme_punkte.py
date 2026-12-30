# Schnelle Vorschau ohne GPU: alle Netze (mit Modifikatoren, z.B. Pose) als Punktbild mit Texturfarbe aus mehreren Richtungen.
# Aufruf: blender -b -Y --python flamme_punkte.py -- <datei.blend> <ziel.png> [aktion:bild] [ansichten] [ausblenden,...]
#   ansichten: z.B. "vorn,seite_l,hinten,seite_r" oder "vorn" ; aktion:bild = Animation und Bildnummer (z.B. idle:1)
import bpy, sys, os, numpy as np
arg = sys.argv[sys.argv.index('--') + 1:]
SRC, ZIEL = arg[0], arg[1]; AKT = arg[2] if len(arg) > 2 and arg[2] != '-' else None
ANS = (arg[3] if len(arg) > 3 and arg[3] != '-' else 'vorn,seite_l,hinten,seite_r').split(',')
AUS = set(arg[4].split(',')) if len(arg) > 4 and arg[4] != '-' else set()
bpy.ops.wm.open_mainfile(filepath=SRC); sc = bpy.context.scene
if AKT:
    n, f = AKT.split(':'); ar = next(o for o in sc.objects if o.type == 'ARMATURE'); ar.animation_data_create(); ar.animation_data.action = bpy.data.actions[n]
    for t in list(ar.animation_data.nla_tracks): t.mute = True
    sc.frame_set(int(f))
dg = bpy.context.evaluated_depsgraph_get(); BILD = {}
def bildpx(img):
    if img.name not in BILD:
        w, h = img.size; p = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(p); BILD[img.name] = p.reshape(h, w, 4)
    return BILD[img.name]
PP, NN, CC = [], [], []
for ob in sc.objects:
    if ob.type != 'MESH' or ob.name in AUS or ob.hide_render or ob.hide_get(): continue
    ev = ob.evaluated_get(dg); me = ev.to_mesh(); mw = np.array(ob.matrix_world)
    nv = len(me.vertices)
    if nv == 0: ev.to_mesh_clear(); continue
    co = np.empty(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); no = np.empty(nv * 3); me.vertices.foreach_get('normal', no); no = no.reshape(-1, 3)
    co = co @ mw[:3, :3].T + mw[:3, 3]; no = no @ mw[:3, :3].T; no /= np.maximum(np.linalg.norm(no, axis=1, keepdims=True), 1e-9)
    col = np.full((nv, 3), .7)
    if me.uv_layers and me.materials:
        nl = len(me.loops); lv = np.empty(nl, np.int64); me.loops.foreach_get('vertex_index', lv); uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) % 1.0
        pm = np.empty(len(me.polygons), np.int64); me.polygons.foreach_get('material_index', pm); ls = np.empty(len(me.polygons), np.int64); me.polygons.foreach_get('loop_start', ls); lt = np.empty(len(me.polygons), np.int64); me.polygons.foreach_get('loop_total', lt)
        lm = np.repeat(pm, lt); acc = np.zeros((nv, 3)); cnt = np.zeros(nv)
        for mi, mat in enumerate(me.materials):
            if mat is None or not mat.use_nodes: continue
            tx = [n for n in mat.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and any(l.to_socket.name == 'Base Color' for s in n.outputs for l in s.links)]
            sel = lm == mi
            if not sel.any(): continue
            if tx:
                px = bildpx(tx[0].image); h, w = px.shape[:2]; c = px[np.clip((uv[sel, 1] * h).astype(int), 0, h - 1), np.clip((uv[sel, 0] * w).astype(int), 0, w - 1), :3]
            else:
                b = [n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED']; c = np.tile(np.array(b[0].inputs['Base Color'].default_value[:3]) if b else np.array([.7, .7, .7]), (sel.sum(), 1))
            np.add.at(acc, lv[sel], c); np.add.at(cnt, lv[sel], 1)
        ok = cnt > 0; col[ok] = acc[ok] / cnt[ok][:, None]
        col = np.where(col <= 0.0031308, col * 12.92, 1.055 * np.power(np.clip(col, 0, 1), 1 / 2.4) - .055) if False else col
    PP.append(co); NN.append(no); CC.append(col); ev.to_mesh_clear()
co = np.concatenate(PP); NO = np.concatenate(NN); col = np.concatenate(CC)
lo, hi = co.min(0), co.max(0); mitte = (lo + hi) / 2
RICHT = {'vorn': (0, 1, 0), 'hinten': (0, -1, 0), 'seite_l': (-1, 0, 0), 'seite_r': (1, 0, 0), 'oben': (0, 0, -1), 'schraeg': (-.6, .8, -.15), 'schraeg_r': (.6, .8, -.15)}
def splat(blick, ppm=420, rad=1):
    bl = np.array(blick, float); bl /= np.linalg.norm(bl); up = np.array((0, 0, 1.)) if abs(bl[2]) < .9 else np.array((0, 1., 0)); up -= bl * up.dot(bl); up /= np.linalg.norm(up); rt = np.cross(bl, up)
    q = co - mitte; xx, yy, d = q @ rt, q @ up, q @ bl; ext = max(np.abs(xx).max(), 0.01) * 2 + .06; eyy = max(np.abs(yy).max(), .01) * 2 + .06
    Wd, Hh = int(ext * ppm), int(eyy * ppm)
    ix = np.round(xx * ppm + Wd / 2).astype(int); iy = np.round(Hh / 2 - yy * ppm).astype(int); Cc = col * (0.45 + 0.55 * np.clip(-(NO @ bl), 0, 1))[:, None]
    im = np.full((Hh * Wd, 3), .82); zb = np.full(Hh * Wd, np.inf); lst = []
    for dx in range(-rad, rad + 1):
        for dy in range(-rad, rad + 1):
            jx, jy = ix + dx, iy + dy; ok = (jx >= 0) & (jx < Wd) & (jy >= 0) & (jy < Hh); lin = jy[ok] * Wd + jx[ok]; np.minimum.at(zb, lin, d[ok]); lst.append((ok, lin))
    for ok, lin in lst:
        w = d[ok] <= zb[lin] + 1e-9; im[lin[w]] = Cc[ok][w]
    return im.reshape(Hh, Wd, 3)
ims = [splat(RICHT[a]) for a in ANS]; H = max(i.shape[0] for i in ims)
ims = [np.concatenate([i, np.full((H - i.shape[0], i.shape[1], 3), .82)], 0) for i in ims]
out = np.concatenate(sum([[i, np.full((H, 6, 3), .3)] for i in ims], [])[:-1], 1); Hh, Wd, _ = out.shape
rgba = np.concatenate([out, np.ones((Hh, Wd, 1))], 2)[::-1].astype(np.float32)
i = bpy.data.images.new('p', Wd, Hh); i.pixels.foreach_set(rgba.ravel()); i.filepath_raw = ZIEL; i.file_format = 'PNG'; i.save(); print('PUNKTE', len(co), 'BILD', ZIEL, Wd, Hh)