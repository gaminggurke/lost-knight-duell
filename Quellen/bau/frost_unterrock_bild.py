# Kontrollbilder fuer frost_unterrock.py (Cycles, GPU): Rock von Hand hochgeklappt wie beim Sprinten bzw. rundum aufgebauscht, in beliebigen Posen.
# Kopie/Abwandlung von frost_render.py. Aufruf: blender -b -Y --factory-startup --python frost_unterrock_bild.py -- <datei.blend> <ausgabe-ordner> <ansichten.json>
# ansichten.json: [{"name":..,"aktion":"run:30" | null,"faktor":1.0,"rock":{"modus":"sprint"|"bausch"|"ruhe","winkel":85,"seite":75},
#                   "kamera":"hinten"|"hinten_tief"|"schraeg_hinten"|"seite"|"seite_r"|"vorn_tief" | "richtung":[..],"ziel":[..],"abstand":3,"linse":90,
#                   "ziel_knochen":"hips","ziel_versatz":[..] (Ziel folgt der Pose), "aufl":[w,h],"aus":["UltKoerper",..],"proben":64}, ...]
# Rock (Ketten rock<k>_0..5 an hips): jede Kette wird als Ganzes um den Kopf von rock<k>_0 gedreht (Form der Kette bleibt).
#   sprint: Ziel = winkel Grad aus der Senkrechten nach hinten oben, waagerecht Richtung normiert(hinten + 0,5 * eigene Richtung nach aussen);
#           Seitenketten (nach aussen fast quer) mit "seite" Grad. Wie im Spiel (spielerin.gd _rock): Fahrtwind gegen die Laufrichtung (+Y hier = hinten).
#   bausch: Ziel = winkel Grad aus der Senkrechten nach aussen (eigene Richtung), wie bei Hieben im Stand und im freien Fall.
# "faktor" > 1 uebertreibt die Pose (Drehung von Becken, Ober- und Unterschenkeln) fuer einen extremen Ausfallschritt.
import bpy, sys, os, math, json, re
from mathutils import Vector, Matrix, Quaternion
arg = sys.argv[sys.argv.index('--') + 1:]
SRC, AUS, VJ = arg[0], arg[1], arg[2]; os.makedirs(AUS, exist_ok=True); ANS = json.load(open(VJ))
bpy.ops.wm.open_mainfile(filepath=SRC); sc = bpy.context.scene
for x in list(sc.objects):
    if x.type not in ('MESH', 'ARMATURE'): bpy.data.objects.remove(x)
ar = next((o for o in sc.objects if o.type == 'ARMATURE'), None)
sc.render.engine = 'CYCLES'; cy = sc.cycles
pr = bpy.context.preferences.addons['cycles'].preferences; GER = 'CPU'
for typ in ('OPTIX', 'CUDA', 'HIP'):
    try:
        pr.compute_device_type = typ
        try: pr.refresh_devices()
        except Exception: pr.get_devices()
        ds = [d for d in pr.devices if d.type == typ]
        if ds:
            for d in pr.devices: d.use = d.type == typ
            GER = typ; break
    except Exception as e: print('GERAET', typ, e)
cy.device = 'GPU' if GER != 'CPU' else 'CPU'; print('GERAET', GER, cy.device)
cy.use_adaptive_sampling = True; cy.use_denoising = True
cy.denoiser = 'OPENIMAGEDENOISE'  # OptiX-Entrauscher hat im Flatpak keine Gewichte (nvoptix.bin fehlt)
try: cy.denoising_use_gpu = False
except Exception: pass
cy.max_bounces = 6; cy.diffuse_bounces = 3; cy.glossy_bounces = 3; cy.transparent_max_bounces = 8; cy.seed = 7
sc.render.film_transparent = True; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.resolution_percentage = 100
try: sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'None'
except Exception as e: print('FARBE', e)
w = bpy.data.worlds.new('Licht'); sc.world = w
if w.node_tree is None: w.use_nodes = True
nt = w.node_tree; bg = next((n for n in nt.nodes if n.type == 'BACKGROUND'), None) or nt.nodes.new('ShaderNodeBackground'); wo = next((n for n in nt.nodes if n.type == 'OUTPUT_WORLD'), None) or nt.nodes.new('ShaderNodeOutputWorld')
nt.links.new(bg.outputs[0], wo.inputs[0]); bg.inputs[0].default_value = (0.62, 0.62, 0.64, 1); bg.inputs[1].default_value = 0.85
SONNEN = []
for name, kraft, winkel in (('Haupt', 2.4, 28), ('Fuell', 0.75, 45), ('Kante', 1.4, 20)):
    l = bpy.data.lights.new(name, 'SUN'); l.energy = kraft; l.angle = math.radians(winkel)
    ob = bpy.data.objects.new(name, l); sc.collection.objects.link(ob); SONNEN.append(ob)
def licht(d):
    f = Vector((d.x, d.y, 0)); f = f.normalized() if f.length > 1e-6 else Vector((0, 1, 0)); r = f.cross(Vector((0, 0, 1))).normalized(); u = Vector((0, 0, 1))
    for ob, v in zip(SONNEN, (f * .65 + r * .55 - u * .65, f * .8 - r * .6 - u * .25, -f * .8 + r * .25 - u * .6)): ob.rotation_euler = v.normalized().to_track_quat('-Z', 'Y').to_euler()
# nur fuer Diagnosebilder: Haare von Frost im Speicher entfernen (Flaechen mit ueberwiegend haar*-Gewicht), die .blend bleibt unveraendert
if any(a.get('ohne_haar') for a in ANS) and 'Frost' in bpy.data.objects:
    import bmesh
    fo = bpy.data.objects['Frost']; gh = {g.index for g in fo.vertex_groups if g.name.startswith('haar')}
    bmh = bmesh.new(); bmh.from_mesh(fo.data); dlh = bmh.verts.layers.deform.verify()
    hv = {v for v in bmh.verts if sum(w for g, w in v[dlh].items() if g in gh) > .5}
    bmesh.ops.delete(bmh, geom=[f for f in bmh.faces if sum(v in hv for v in f.verts) * 2 > len(f.verts)], context='FACES')
    bmh.to_mesh(fo.data); bmh.free(); print('OHNE HAAR')
cam = bpy.data.cameras.new('K'); ko = bpy.data.objects.new('K', cam); sc.collection.objects.link(ko); sc.camera = ko
FNAME = next((o.data.color_attributes[0].name for o in sc.objects if o.type == 'MESH' and o.name == 'UltKoerper' and len(o.data.color_attributes)), None)
for m_ in bpy.data.materials:
    if m_.name == 'Haut_Ult' and m_.use_nodes and FNAME:
        b_ = next((n for n in m_.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if b_ is None or b_.inputs['Base Color'].is_linked: continue
        at = m_.node_tree.nodes.new('ShaderNodeAttribute'); at.attribute_name = FNAME; at.attribute_type = 'GEOMETRY'
        mx = m_.node_tree.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs['Factor'].default_value = 1.0
        mx.inputs[6].default_value = b_.inputs['Base Color'].default_value[:]; m_.node_tree.links.new(at.outputs['Color'], mx.inputs[7]); m_.node_tree.links.new(mx.outputs[2], b_.inputs['Base Color'])
TU = {}
for b in ar.data.bones:
    m = re.match(r'^wing([RL])(\d+)_(\d+)$', b.name)
    if m: TU.setdefault(m.group(1), {}).setdefault(int(m.group(2)), {})[int(m.group(3))] = b.name
def tuch_vorschau():
    bpy.context.view_layer.update()
    for S, sp in TU.items():
        if 'wing%s2' % S not in ar.pose.bones: continue
        d = (ar.pose.bones['wing%s2' % S].matrix.to_3x3() @ Vector((0, 1, 0))).normalized()
        for i, reihe in sp.items():
            h = ar.pose.bones[('upperarm' if i < 2 else 'forearm') + S]; Dm = h.matrix @ h.bone.matrix_local.inverted()
            js = sorted(reihe); weg = 0.0; prev = None; top = Dm @ ar.data.bones[reihe[js[0]]].head_local
            for j in js:
                b = ar.data.bones[reihe[j]]
                if prev is not None: weg += (b.head_local - prev).length
                prev = b.head_local.copy()
                rot = Vector((0, 0, -1)).rotation_difference(d).to_matrix() @ b.matrix_local.to_3x3()
                M = rot.to_4x4(); M.translation = top + d * weg; ar.pose.bones[reihe[j]].matrix = M
    bpy.context.view_layer.update()
KET = {}
for b in ar.data.bones:
    m = re.match(r'^rock(\d+)_(\d+)$', b.name)
    if m: KET.setdefault(int(m.group(1)), []).append((int(m.group(2)), b.name))
KET = {k: [n for _, n in sorted(v)] for k, v in KET.items()}
cH = ar.data.bones['hips'].head_local
def rock_stellen(r):
    modus = r.get('modus', 'ruhe')
    if modus == 'ruhe': return
    bpy.context.view_layer.update()
    for k, kette in sorted(KET.items()):
        b0 = ar.data.bones[kette[0]]; o = b0.head_local - cH; o.z = 0; o.normalize()
        p0 = ar.pose.bones[kette[0]]; h = p0.head.copy(); tip = ar.pose.bones[kette[-1]].tail.copy(); c = (tip - h).normalized()
        if modus == 'sprint':
            hinten = Vector((0, 1, 0)); quer = 1 - abs(o.dot(hinten))  # 0 = ganz hinten, 1 = genau seitlich
            wa = math.radians(r.get('winkel', 85) * (1 - quer) + r.get('seite', r.get('winkel', 85)) * quer)
            hz = (hinten + o * r.get('aussen', 0.5)); hz.z = 0; hz.normalize()
        else:
            wa = math.radians(r.get('winkel', 50)); hz = o
        t = (Vector((0, 0, -1)) * math.cos(wa) + hz * math.sin(wa)).normalized()
        R = c.rotation_difference(t).to_matrix().to_4x4()
        p0.matrix = Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ p0.matrix
        bpy.context.view_layer.update()
KAM = {'hinten': ((0, -1, 0), (0, -.08, .82), 3.4, 85), 'hinten_tief': ((0, -1, .42), (0, -.06, .86), 2.8, 70),
       'schraeg_hinten': ((-.62, -.76, -.10), (0, -.08, .82), 3.4, 85), 'seite': ((-1, 0, 0), (0, -.08, .82), 3.4, 85),
       'seite_r': ((1, 0, 0), (0, -.08, .82), 3.4, 85), 'vorn_tief': ((0, 1, .42), (0, -.12, .86), 2.8, 70)}
STATT = {}
for a in ANS:
    if a.get('aktion'):
        n, f = a['aktion'].split(':'); ad = ar.animation_data_create(); act = bpy.data.actions[n]; ad.action = act
        if hasattr(ad, 'action_slot') and ad.action_slot is None and len(getattr(act, 'slots', [])): ad.action_slot = act.slots[0]
        for t in list(ad.nla_tracks): t.mute = True
        sc.frame_set(int(f)); bpy.context.view_layer.update()
        MB = {pb.name: pb.matrix_basis.copy() for pb in ar.pose.bones}
        ad.action = None
        for pb in ar.pose.bones: pb.matrix_basis = MB[pb.name]
        fa = a.get('faktor', 1.0)
        if fa != 1.0:
            for bn in a.get('faktor_knochen', ['hips', 'thighR', 'thighL', 'shinR', 'shinL']):
                pb = ar.pose.bones[bn]; lo, q, s_ = pb.matrix_basis.decompose(); ax, an = q.to_axis_angle()
                pb.matrix_basis = Matrix.LocRotScale(lo, Quaternion(ax, an * fa), s_)
        bpy.context.view_layer.update()
        if TU: tuch_vorschau()
    else:
        if ar.animation_data: ar.animation_data.action = None
        for pb in ar.pose.bones: pb.matrix_basis = Matrix.Identity(4)
        sc.frame_set(1); bpy.context.view_layer.update()
    rock_stellen(a.get('rock', {}))
    for o in sc.objects:
        if o.type == 'MESH': o.hide_render = o.name in a.get('aus', [])
    cy.samples = a.get('proben', 64)
    k = KAM.get(a.get('kamera', ''), None)
    d = Vector(a.get('richtung', k[0] if k else (0, -1, 0))).normalized(); ziel = Vector(a.get('ziel', k[1] if k else (0, -.08, .82)))
    ab = a.get('abstand', k[2] if k else 3.4)
    if a.get('ziel_knochen'):
        bpy.context.view_layer.update(); ziel = ar.matrix_world @ ar.pose.bones[a['ziel_knochen']].head + Vector(a.get('ziel_versatz', (0, 0, 0)))
    ko.location = ziel - d * ab; ko.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    cam.type = 'PERSP'; cam.lens = a.get('linse', k[3] if k else 85); cam.sensor_fit = 'AUTO'; cam.sensor_width = 36
    cam.clip_start = .05; cam.clip_end = 60; sc.render.resolution_x, sc.render.resolution_y = a.get('aufl', [800, 1000]); licht(d)
    sc.render.filepath = os.path.join(AUS, a['name'] + '.png'); bpy.ops.render.render(write_still=True); print('BILD', a['name'])
