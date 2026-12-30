# Kontrollbilder (Eevee, GPU) fuer beliebige Schritte (Frostschuetzin, Kopie von flamme_render.py): alle Netze einer .blend, Ansichten aus einer JSON-Liste, optional Pose (aktion:bild),
# dazu je Ansicht die Bildlage der Knochen (fuer Skelett-Ueberlagerung mit PIL). Aufruf:
# blender -b -Y --python frost_render.py -- <datei.blend> <ausgabe-ordner> <ansichten.json>
# ansichten.json: [{"name":..,"ziel":[x,y,z],"richtung":[dx,dy,dz],"ortho":1.9 | "linse":85,"abstand":6,"aufl":[w,h],"aktion":"idle:1","aus":["ZugR"],"ton":false,"proben":48,"stoff":true}, ...]
# Haut_Ult zeigt wie im Spiel die Vertexfarbe "Farbe" (Grundfarbe * Farbe).
# "stoff" (Standard an): Aermeltuch fuer das Bild genaehert (obere Reihe am Arm, darunter in Richtung wing<S>2); im Spiel rechnet umhang.gd.
import bpy, sys, os, math, json, re
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
arg = sys.argv[sys.argv.index('--') + 1:]
SRC, AUS, VJ = arg[0], arg[1], arg[2]; os.makedirs(AUS, exist_ok=True); ANS = json.load(open(VJ))
bpy.ops.wm.open_mainfile(filepath=SRC); sc = bpy.context.scene
for x in list(sc.objects):
    if x.type not in ('MESH', 'ARMATURE'): bpy.data.objects.remove(x)
ar = next((o for o in sc.objects if o.type == 'ARMATURE'), None)
sc.render.engine = 'BLENDER_EEVEE'; ee = sc.eevee
for k, v in (('taa_render_samples', 48), ('use_raytracing', True), ('use_shadows', True), ('shadow_ray_count', 3), ('shadow_step_count', 10), ('use_gtao', True), ('fast_gi_method', 'GLOBAL_ILLUMINATION'), ('use_fast_gi', True)):
    try:
        if hasattr(ee, k): setattr(ee, k, v)
    except Exception as e: print('EEVEE', k, e)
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
    if hasattr(l, 'use_shadow'): l.use_shadow = True
    ob = bpy.data.objects.new(name, l); sc.collection.objects.link(ob); SONNEN.append(ob)
def licht(d):
    f = Vector((d.x, d.y, 0)); f = f.normalized() if f.length > 1e-6 else Vector((0, 1, 0)); r = f.cross(Vector((0, 0, 1))).normalized(); u = Vector((0, 0, 1))
    for ob, v in zip(SONNEN, (f * .65 + r * .55 - u * .65, f * .8 - r * .6 - u * .25, -f * .8 + r * .25 - u * .6)): ob.rotation_euler = v.normalized().to_track_quat('-Z', 'Y').to_euler()
cam = bpy.data.cameras.new('K'); ko = bpy.data.objects.new('K', cam); sc.collection.objects.link(ko); sc.camera = ko
ton = bpy.data.materials.new('Ton'); ton.use_nodes = True; tb = [n for n in ton.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'][0]; tb.inputs['Base Color'].default_value = (.72, .70, .68, 1); tb.inputs['Roughness'].default_value = .6
ORIG = {o.name: [s.material for s in o.material_slots] for o in sc.objects if o.type == 'MESH'}
# Haut_Ult wie im Spiel (ult.gd: farbe_an = 1, Albedo = Grundfarbe * Vertexfarbe); nur fuer das Bild, die .blend bleibt unveraendert
FNAME = next((o.data.color_attributes[0].name for o in sc.objects if o.type == 'MESH' and len(o.data.color_attributes) and any(s_.material and s_.material.name == 'Haut_Ult' for s_ in o.material_slots)), None)
for m_ in bpy.data.materials:
    if m_.name == 'Haut_Ult' and m_.use_nodes and FNAME:
        b_ = next((n for n in m_.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if b_ is None or b_.inputs['Base Color'].is_linked: continue
        at = m_.node_tree.nodes.new('ShaderNodeAttribute'); at.attribute_name = FNAME; at.attribute_type = 'GEOMETRY'
        mx = m_.node_tree.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs['Factor'].default_value = 1.0
        mx.inputs[6].default_value = b_.inputs['Base Color'].default_value[:]; m_.node_tree.links.new(at.outputs['Color'], mx.inputs[7]); m_.node_tree.links.new(mx.outputs[2], b_.inputs['Base Color'])
        print('FARBE Haut_Ult mit Vertexfarbe', FNAME)
INFO = {}
TU = {}
if ar:
    for b in ar.data.bones:
        m = re.match(r'^wing([RL])(\d+)_(\d+)$', b.name)
        if m: TU.setdefault(m.group(1), {}).setdefault(int(m.group(2)), {})[int(m.group(3))] = b.name
def tuch_vorschau():
    # Naeherung fuer Bilder: obere Reihe starr am Arm (Spalten 0-1 Oberarm, sonst Unterarm), darunter gerade in Richtung wing<S>2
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
for a in ANS:
    if ar and a.get('aktion'):
        n, f = a['aktion'].split(':'); ad = ar.animation_data_create(); act = bpy.data.actions[n]; ad.action = act
        if hasattr(ad, 'action_slot') and ad.action_slot is None and len(getattr(act, 'slots', [])): ad.action_slot = act.slots[0]
        for t in list(ad.nla_tracks): t.mute = True
        sc.frame_set(int(f))
        if a.get('stoff', True) and TU: tuch_vorschau()
    elif ar:
        if ar.animation_data: ar.animation_data.action = None
        for pb in ar.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
        sc.frame_set(1)
    for o in sc.objects:
        if o.type == 'MESH':
            o.hide_render = o.name in a.get('aus', [])
            for i, s in enumerate(o.material_slots): s.material = ton if a.get('ton') else ORIG[o.name][i]
    try: ee.taa_render_samples = a.get('proben', 48)
    except Exception: pass
    d = Vector(a['richtung']).normalized(); ziel = Vector(a['ziel']); ab = a.get('abstand', 8.0)
    ko.location = ziel - d * ab; ko.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    if a.get('ortho'): cam.type = 'ORTHO'; cam.ortho_scale = a['ortho']
    else: cam.type = 'PERSP'; cam.lens = a.get('linse', 85); cam.sensor_fit = 'AUTO'; cam.sensor_width = 36
    cam.clip_start = .05; cam.clip_end = 60; sc.render.resolution_x, sc.render.resolution_y = a.get('aufl', [1000, 1400]); licht(d)
    sc.render.filepath = os.path.join(AUS, a['name'] + '.png'); bpy.ops.render.render(write_still=True)
    kn = {}
    if ar:
        bpy.context.view_layer.update()
        for pb in ar.pose.bones:
            h = ar.matrix_world @ pb.head; t = ar.matrix_world @ pb.tail; hc = world_to_camera_view(sc, ko, h); tc = world_to_camera_view(sc, ko, t)
            kn[pb.name] = [hc.x, 1 - hc.y, tc.x, 1 - tc.y, hc.z]
    INFO[a['name']] = dict(knochen=kn, aufl=a.get('aufl', [1000, 1400])); print('BILD', a['name'])
json.dump(INFO, open(os.path.join(AUS, 'render_info.json'), 'w'))