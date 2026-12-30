# Kontrollbilder der Flammenschuetzin (Eevee auf der GPU, weiches Licht, transparenter Hintergrund -> flamme_kontakt.py).
# Aufruf: blender -b -Y --python flamme_bild.py -- <work/flamme> <work/daemon_basis.blend> <png-ordner>
import bpy, sys, os, math, json, numpy as np
from mathutils import Vector, Matrix
arg = sys.argv[sys.argv.index('--') + 1:]
WORK, DAEMON, AUS = arg[0], arg[1], arg[2]
os.makedirs(AUS, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(WORK, 'flamme_basis.blend'))
sc = bpy.context.scene
fl = bpy.data.objects['Flamme']; lose = bpy.data.objects.get('Lose')
for x in list(sc.objects):
    if x.type not in ('MESH',): bpy.data.objects.remove(x)
sc.render.engine = 'BLENDER_EEVEE'
ee = sc.eevee
for k, v in (('taa_render_samples', 64), ('use_raytracing', True), ('use_shadows', True), ('shadow_ray_count', 3), ('shadow_step_count', 10),
             ('use_gtao', True), ('fast_gi_method', 'GLOBAL_ILLUMINATION'), ('use_fast_gi', True)):
    try:
        if hasattr(ee, k): setattr(ee, k, v)
    except Exception as e: print('EEVEE', k, e)
sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
sc.render.resolution_percentage = 100
try: sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'None'
except Exception as e: print('FARBE', e)
sc.view_settings.exposure = 0.0
w = bpy.data.worlds.new('Licht'); sc.world = w
if w.node_tree is None: w.use_nodes = True
nt = w.node_tree
bg = next((n for n in nt.nodes if n.type == 'BACKGROUND'), None) or nt.nodes.new('ShaderNodeBackground')
wo = next((n for n in nt.nodes if n.type == 'OUTPUT_WORLD'), None) or nt.nodes.new('ShaderNodeOutputWorld')
nt.links.new(bg.outputs[0], wo.inputs[0]); bg.inputs[0].default_value = (0.62, 0.62, 0.64, 1); bg.inputs[1].default_value = 0.85
SONNEN = []
for name, kraft, winkel in (('Haupt', 2.4, 28), ('Fuell', 0.75, 45), ('Kante', 1.4, 20)):
    l = bpy.data.lights.new(name, 'SUN'); l.energy = kraft; l.angle = math.radians(winkel)
    if hasattr(l, 'use_shadow'): l.use_shadow = True
    ob = bpy.data.objects.new(name, l); sc.collection.objects.link(ob); SONNEN.append(ob)
def licht(d):
    f = Vector((d.x, d.y, 0)).normalized(); r = f.cross(Vector((0, 0, 1))).normalized(); u = Vector((0, 0, 1))
    for ob, v in zip(SONNEN, (f * .65 + r * .55 - u * .65, f * .8 - r * .6 - u * .25, -f * .8 + r * .25 - u * .6)):
        ob.rotation_euler = v.normalized().to_track_quat('-Z', 'Y').to_euler()
cam = bpy.data.cameras.new('K'); ko = bpy.data.objects.new('K', cam); sc.collection.objects.link(ko); sc.camera = ko
def ansicht(name, ziel, richtung, ortho=None, linse=None, abstand=8.0, aufl=(1100, 1600)):
    d = Vector(richtung).normalized()
    ko.location = Vector(ziel) - d * abstand; ko.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    if ortho: cam.type = 'ORTHO'; cam.ortho_scale = ortho
    else: cam.type = 'PERSP'; cam.lens = linse; cam.sensor_fit = 'AUTO'; cam.sensor_width = 36
    cam.clip_start = 0.05; cam.clip_end = 60
    sc.render.resolution_x, sc.render.resolution_y = aufl
    licht(d); sc.render.filepath = os.path.join(AUS, name + '.png')
    bpy.ops.render.render(write_still=True); print('BILD', name)

# Lage der Haende (Hautfarbe aus der Textur, seitlich am Koerper)
me = fl.data
img = next(n.image for m in me.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and 'olor' in n.image.name)
bw, bh = img.size; PX = np.empty(bw * bh * 4, np.float32); img.pixels.foreach_get(PX); PX = PX.reshape(bh, bw, 4)
nv = len(me.vertices); co = np.empty(nv * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
nl = len(me.loops); lv = np.empty(nl, np.int64); me.loops.foreach_get('vertex_index', lv)
uv = np.empty(nl * 2); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2) % 1.0
c = PX[np.clip((uv[:, 1] * bh).astype(int), 0, bh - 1), np.clip((uv[:, 0] * bw).astype(int), 0, bw - 1), :3]
col = np.zeros((nv, 3)); cn = np.zeros(nv); np.add.at(col, lv, c); np.add.at(cn, lv, 1); col /= np.maximum(cn, 1)[:, None]
r, g, b = col.T
haut = (r > .55) & (g > .35) & (b > .25) & (r >= g) & (g >= b) & (r - b > .08) & ((r - b) / np.maximum(r, 1e-3) < .5)
def hand(m, ersatz):
    if m.sum() < 30: print('HAND ersatz', ersatz); return Vector(ersatz)
    p = co[m]; med = np.median(p, 0); p = p[np.linalg.norm(p - med, axis=1) < .15]
    print('HAND', m.sum(), p.mean(0).round(3), p.min(0).round(3), p.max(0).round(3)); return Vector(p.mean(0))
zb = (co[:, 2] > .65) & (co[:, 2] < 1.35)
HL = hand(haut & zb & (co[:, 0] > .28), (.44, -.05, 1.08)); HR = hand(haut & zb & (co[:, 0] < -.28), (-.46, -.05, .94))
lo, hi = co.min(0), co.max(0); cx, cy = (lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2
kopf = co[co[:, 2] > 1.45]; gesicht = co[(co[:, 2] > 1.45) & (co[:, 2] < 1.70) & haut & (abs(co[:, 0]) < .12)]
KX = float(np.median(gesicht[:, 0])) if len(gesicht) > 20 else 0.0; KY = float(np.median(gesicht[:, 1])) if len(gesicht) > 20 else 0.0
print('GESICHT', len(gesicht), round(KX, 3), round(KY, 3), 'BOX', lo.round(3), hi.round(3))
ton = bpy.data.materials.new('Ton'); ton.use_nodes = True
pb = next(n for n in ton.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); pb.inputs['Base Color'].default_value = (.62, .62, .62, 1); pb.inputs['Roughness'].default_value = .55
orig = list(me.materials)
def tonmodus(an):
    for i in range(len(me.materials)): me.materials[i] = ton if an else orig[i]

Z = .89
ansicht('vorn', (cx, 0, Z), (0, 1, 0), ortho=2.0)
ansicht('seite_links', (0, cy, Z), (-1, 0, 0), ortho=2.0)
ansicht('seite_rechts', (0, cy, Z), (1, 0, 0), ortho=2.0)
ansicht('hinten', (cx, 0, Z), (0, -1, 0), ortho=2.0)
ansicht('schraeg', (0, 0, .9), (.6, 1, -.1), linse=70, abstand=5.4)
ansicht('kopf_vorn', (KX, KY, 1.51), (0, 1, -.04), linse=100, abstand=1.95, aufl=(1000, 1000))
ansicht('kopf_schraeg', (KX, KY, 1.51), (.7, 1, -.04), linse=100, abstand=1.95, aufl=(1000, 1000))
ansicht('hand_links', HL, (-.45, 1, -.25), linse=100, abstand=1.25, aufl=(800, 800))
ansicht('hand_rechts', HR, (.45, 1, -.25), linse=100, abstand=1.25, aufl=(800, 800))
tonmodus(True)
ansicht('ton_vorn', (0, 0, .9), (-.6, 1, -.1), linse=70, abstand=5.4)
ansicht('ton_hinten', (0, 0, .9), (.6, -1, -.1), linse=70, abstand=5.4)
ansicht('ton_kopf', (KX, KY, 1.51), (.35, 1, -.04), linse=100, abstand=1.95, aufl=(1000, 1000))
ansicht('hand_links_ton', HL, (-.45, 1, -.25), linse=100, abstand=1.25, aufl=(800, 800))
ansicht('hand_rechts_ton', HR, (.45, 1, -.25), linse=100, abstand=1.25, aufl=(800, 800))
tonmodus(False)
if lose:
    sig = bpy.data.materials.new('Signal'); sig.use_nodes = True
    ps = next(n for n in sig.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); ps.inputs['Base Color'].default_value = (0, 1, .25, 1)
    ps.inputs['Emission Color'].default_value = (0, 1, .25, 1); ps.inputs['Emission Strength'].default_value = 1.5
    lose.data.materials.clear(); lose.data.materials.append(sig)
    ansicht('lose_vorn', (cx, 0, Z), (0, 1, 0), ortho=2.4); ansicht('lose_seite', (0, cy, Z), (-1, 0, 0), ortho=2.4)

# Groessenvergleich mit der Daemonin
with bpy.data.libraries.load(DAEMON, link=False) as (src, dst): dst.objects = ['Daemonin']
dm = dst.objects[0]; sc.collection.objects.link(dm)
dc = np.array([dm.matrix_world @ v.co for v in dm.data.vertices]); dlo, dhi = dc.min(0), dc.max(0)
dm.location.x += hi[0] + .10 - dlo[0]; dm.location.y += -(dlo[1] + dhi[1]) / 2
links, rechts = lo[0] - .30, hi[0] + .10 + (dhi[0] - dlo[0]) + .08
dunkel = bpy.data.materials.new('Linie'); dunkel.use_nodes = True
pl = next(n for n in dunkel.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); pl.inputs['Base Color'].default_value = (.08, .08, .09, 1); pl.inputs['Roughness'].default_value = 1
rot = bpy.data.materials.new('LinieRot'); rot.use_nodes = True
pr = next(n for n in rot.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); pr.inputs['Base Color'].default_value = (.6, .02, .02, 1)
pr.inputs['Emission Color'].default_value = (.8, .02, .02, 1); pr.inputs['Emission Strength'].default_value = .6
for hz in (0.5, 1.0, 1.5, 1.75):
    bpy.ops.mesh.primitive_cube_add(size=1, location=((links + rechts) / 2, 1.5, hz)); bar = bpy.context.object
    bar.scale = (rechts - links, .01, .004 if hz != 1.75 else .006); bar.data.materials.append(rot if hz == 1.75 else dunkel)
    cu = bpy.data.curves.new('t%g' % hz, 'FONT'); cu.body = ('%.2f m' % hz).replace('.', ','); cu.size = .055; cu.align_x = 'LEFT'
    t = bpy.data.objects.new('t%g' % hz, cu); sc.collection.objects.link(t); t.location = (links + .01, 1.45, hz + .012); t.rotation_euler = (math.radians(90), 0, 0)
    t.data.materials.append(rot if hz == 1.75 else dunkel)
wid = rechts - links + .06
ansicht('vergleich', ((links + rechts) / 2, 0, .92), (0, 1, 0), ortho=max(wid, 2.0), aufl=(int(round(wid * 800)), 1600))
json.dump({'hand_links': list(HL), 'hand_rechts': list(HR), 'gesicht': [KX, KY], 'daemon_box': [dlo.tolist(), dhi.tolist()],
           'daemon_hoehe': float(dhi[2] - dlo[2]), 'flamme_box': [lo.tolist(), hi.tolist()]}, open(os.path.join(AUS, 'bild.json'), 'w'), indent=1)
print('FERTIG')