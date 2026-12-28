# Hautschattierung fuer die Ult-Haut (Vertexfarben, Material Haut_Ult): dunklere, waermere Toene in Falten und Rundungen
# (Umgebungsverdeckung per Strahlen), rosige Gelenke, am offenen Rand (Hals, Arme, Stiefel) weiss, damit zu UltRest keine Kante entsteht.
# Benutzt von ritterin_schatten.py (daemon_ult.py hat denselben Ablauf eingebaut). Ergebnis: Faktor je Punkt, wird mit vorhandenen Farben multipliziert.
import math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

def ssv(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def schattieren(me, ao, mat='Haut_Ult'):
    hi = [i for i, m_ in enumerate(me.materials) if m_ and m_.name == mat][0]
    VC = np.array([v.co[:] for v in me.vertices]); VN = np.array([v.normal[:] for v in me.vertices]); NV = len(VC)
    hpol = [p_.vertices[:] for p_ in me.polygons if p_.material_index == hi]; ist = np.zeros(NV, bool)
    for p_ in hpol: ist[list(p_)] = True
    bvh = BVHTree.FromPolygons([tuple(c) for c in VC], hpol)
    gi_ = np.arange(200) + .5; th = np.arccos(1 - 2 * gi_ / 200); ph = math.pi * (1 + 5 ** .5) * gi_
    DIRS = np.stack([np.sin(th) * np.cos(ph), np.sin(th) * np.sin(ph), np.cos(th)], 1)
    rng = np.random.default_rng(3); occ = np.zeros(NV); RW = .11
    for i in np.nonzero(ist)[0]:
        n_ = VN[i]; ds = DIRS[rng.choice(200, 40, replace=False)]; cs = ds @ n_; ds = ds[cs > .15]; cs = cs[cs > .15]; o_ = Vector(VC[i] + n_ * .0025); a_ = 0.0
        for d_, c_ in zip(ds, cs):
            h_ = bvh.ray_cast(o_, Vector(d_), RW)
            if h_[0] is not None: a_ += c_ * (1 - h_[3] / RW) ** .7
        occ[i] = a_ / max(cs.sum(), 1e-6)
    nb2 = [[] for _ in range(NV)]; kz = {}
    for p_ in hpol:
        for a_, b_ in zip(p_, p_[1:] + p_[:1]):
            nb2[a_].append(b_); nb2[b_].append(a_); e_ = (min(a_, b_), max(a_, b_)); kz[e_] = kz.get(e_, 0) + 1
    rand = np.zeros(NV, bool)
    for (a_, b_), z_ in kz.items():
        if z_ == 1: rand[a_] = rand[b_] = True
    for _ in range(6): occ = np.array([(occ[i] + np.mean(occ[nb2[i]])) * .5 if nb2[i] else occ[i] for i in range(NV)])
    rp = np.nonzero(rand)[0]; rd = np.ones(NV)
    if len(rp):
        kd_ = KDTree(len(rp))
        for j, i in enumerate(rp): kd_.insert(Vector(VC[i]), j)
        kd_.balance(); rd = np.array([kd_.find(Vector(c))[2] for c in VC])
    BK = {b.name: np.array(b.head_local) for b in ao.data.bones}
    rosig = np.zeros(NV)
    for s_ in 'RL':
        for bn, r_, st in (('shin' + s_, .075, 1.0), ('forearm' + s_, .055, .8), ('upperarm' + s_, .075, .55)):
            if bn in BK: rosig = np.maximum(rosig, st * ssv(r_, 0, np.linalg.norm(VC - BK[bn], axis=1)))
    if 'hips' in BK: rosig = np.maximum(rosig, .35 * ssv(.0, -.06, VC[:, 2] - BK['hips'][2] + .13) * ssv(.02, .10, VC[:, 1]))
    tief = np.clip((occ - .05) / .55, 0, 1) ** 1.1
    warm = np.array([1.0, .90, .83]); rose = np.array([1.0, .78, .72]); schatten = np.array([.60, .42, .39])
    col = np.ones((NV, 3)) * warm
    col *= 1 - (1 - rose)[None, :] * (rosig * .6)[:, None]
    col *= 1 - (1 - schatten)[None, :] * (tief * .75)[:, None]
    col = 1 - (1 - col) * ssv(.0, .07, rd)[:, None]
    col[~ist] = 1.0
    print('SCHATTIERUNG occ mittel', round(float(occ[ist].mean()), 3), 'max', round(float(occ.max()), 3), 'Rand', int(rand.sum()))
    return col

def anwenden(me, ao, mat='Haut_Ult', name='Farbe'):
    col = schattieren(me, ao, mat); NV = len(me.vertices)
    ca = me.color_attributes.get(name)
    if ca is None or ca.domain != 'POINT':
        alt = np.ones((NV, 4), np.float32)
        if ca is not None: me.color_attributes.remove(ca)
        ca = me.color_attributes.new(name=name, type='FLOAT_COLOR', domain='POINT')
    else:
        alt = np.empty(NV * 4, np.float32); ca.data.foreach_get('color', alt); alt = alt.reshape(NV, 4)
    alt[:, :3] *= col; ca.data.foreach_set('color', alt.ravel()); me.color_attributes.active_color = ca; me.update()