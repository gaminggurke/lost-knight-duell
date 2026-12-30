# Kontrollbilder (Eevee, GPU) fuer beliebige Schritte: alle Netze einer .blend, Ansichten aus einer JSON-Liste, optional Pose (aktion:bild),
# dazu je Ansicht die Bildlage der Knochen (fuer Skelett-Ueberlagerung mit PIL). Aufruf:
# blender -b -Y --python flamme_render.py -- <datei.blend> <ausgabe-ordner> <ansichten.json>
# ansichten.json: [{"name":..,"ziel":[x,y,z],"richtung":[dx,dy,dz],"ortho":1.9 | "linse":85,"abstand":6,"aufl":[w,h],"aktion":"idle:1","aus":["ZugR"],"ton":false,"proben":48,"stoff":true}, ...]
# Haut_Ult (und Rock_Innen) zeigen wie im Spiel die Vertexfarbe "Farbe" (Grundfarbe * Farbe); Rueckseiten von Materialien mit Backface Culling
# sind wie im Spiel unsichtbar (Cycles beachtet die Einstellung sonst nicht).
# "stoff" (Standard an): Aermeltuch fuer das Bild genaehert (obere Reihe am Arm, darunter in Richtung wing<S>2); im Spiel rechnet umhang.gd.
# "motor": "cycles" (bei der ersten Ansicht, die es setzt): Cycles auf der GPU (OptiX, wie frost_bild.py) statt Eevee, "proben" = Samples.
# "rock": {"art": "wind" | "bausch", "winkel": Grad}: Rockketten fuer das Bild von Hand gestellt (im Spiel rechnet die Federphysik):
#   wind = Fahrtwind beim Sprinten, hinten und an den Seiten nach hinten oben (winkel ab senkrecht nach unten), vorn liegt der Rock an;
#   bausch = rundum nach aussen aufgebauscht (winkel ab senkrecht). "haare": "aus" blendet die Haare im Netz Flamme fuer das Bild aus,
#   "maske": [Teile] blendet weitere Teile (Etikett lab, z. B. "rock") aus, "teile": true faerbt das Netz Flamme nach Teilen.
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
MOTOR = next((a['motor'] for a in ANS if a.get('motor')), 'eevee')
if MOTOR == 'cycles':
    pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
    for d_ in pr.devices: d_.use = (d_.type == 'OPTIX')
    print('GERAETE', [(d_.name, d_.type, d_.use) for d_ in pr.devices])
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'GPU'; sc.cycles.samples = 64; sc.cycles.use_adaptive_sampling = True
    sc.cycles.use_denoising = True; sc.cycles.denoiser = 'OPENIMAGEDENOISE'; sc.cycles.max_bounces = 6; sc.cycles.transparent_max_bounces = 8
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
    if m_.name in ('Haut_Ult', 'Rock_Innen') and m_.use_nodes and FNAME:
        b_ = next((n for n in m_.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if b_ is None or b_.inputs['Base Color'].is_linked: continue
        at = m_.node_tree.nodes.new('ShaderNodeAttribute'); at.attribute_name = FNAME; at.attribute_type = 'GEOMETRY'
        mx = m_.node_tree.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs['Factor'].default_value = 1.0
        mx.inputs[6].default_value = b_.inputs['Base Color'].default_value[:]; m_.node_tree.links.new(at.outputs['Color'], mx.inputs[7]); m_.node_tree.links.new(mx.outputs[2], b_.inputs['Base Color'])
        print('FARBE Haut_Ult mit Vertexfarbe', FNAME)
# Rueckseiten wie im Spiel ausblenden: Godot zeichnet Materialien mit Backface Culling nur von vorn, Cycles kennt die Einstellung nicht.
# Fuer das Bild wird bei diesen Materialien die Rueckseite durchsichtig (Geometrie "Backfacing" -> Transparent BSDF).
for m_ in bpy.data.materials:
    if not (m_.use_backface_culling and m_.use_nodes and m_.node_tree): continue
    nt_ = m_.node_tree; out_ = next((x for x in nt_.nodes if x.type == 'OUTPUT_MATERIAL' and x.is_active_output), None) or next((x for x in nt_.nodes if x.type == 'OUTPUT_MATERIAL'), None)
    if out_ is None or not out_.inputs['Surface'].is_linked: continue
    src_ = out_.inputs['Surface'].links[0].from_socket; ge_ = nt_.nodes.new('ShaderNodeNewGeometry'); tr_ = nt_.nodes.new('ShaderNodeBsdfTransparent'); mx_ = nt_.nodes.new('ShaderNodeMixShader')
    nt_.links.new(ge_.outputs['Backfacing'], mx_.inputs[0]); nt_.links.new(src_, mx_.inputs[1]); nt_.links.new(tr_.outputs[0], mx_.inputs[2]); nt_.links.new(mx_.outputs[0], out_.inputs['Surface'])
    print('RUECKSEITE aus', m_.name[:24])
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
RK = {}
if ar:
    for b in ar.data.bones:
        m = re.match(r'^rock(\d+)_(\d+)$', b.name)
        if m: RK.setdefault(int(m.group(1)), {})[int(m.group(2))] = b.name
def _ss(a, b, x): t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)
def rock_stellen(art, winkel):
    # Je Kette: Richtung aus dem Winkel, beide Glieder darauf ausgerichtet (das zweite etwas weiter), Drehpunkt am Kopf des ersten Glieds
    bpy.context.view_layer.update(); hc = ar.pose.bones['hips'].matrix.translation; hin = Vector((0, 1, 0)); w0 = math.radians(winkel)
    for k, kette in sorted(RK.items()):
        for j in sorted(kette):
            pb = ar.pose.bones[kette[j]]; bpy.context.view_layer.update(); M = pb.matrix.copy(); h = M.translation.copy()
            y_ = (M.to_3x3() @ Vector((0, 1, 0))).normalized(); o = Vector((h.x - hc.x, h.y - hc.y, 0)).normalized()
            if art == 'wind':
                s = _ss(-.75, 0.0, o.dot(hin)); w = w0 + math.radians(6) * j
                ziel = (hin * math.sin(w) - Vector((0, 0, 1)) * math.cos(w) + o * .25).normalized()
                d = y_.lerp(ziel, s).normalized() if s > 0 else y_
            else:
                w = w0 + math.radians(5) * j; d = (o * math.sin(w) - Vector((0, 0, 1)) * math.cos(w)).normalized()
            R = y_.rotation_difference(d).to_matrix().to_4x4(); N_ = R @ M; N_.translation = h; pb.matrix = N_
    bpy.context.view_layer.update()
MASKEN = {}
TEILE_NAMEN = ['kopf','haare','rumpf','armR','armL','handR','handL','bogen','sehne','aermelR','aermelL','rock','beinR','beinL','unterleib','rockinnen']
def maske_setzen(namen):
    # Teile (Etikett "lab" im Netz Flamme) fuer das Bild ausblenden; "haare": "aus" = ["haare"]
    fl = sc.objects.get('Flamme')
    if fl is None or 'lab' not in fl.data.attributes: return
    key = tuple(sorted(namen))
    for k_, md in MASKEN.items(): md.show_render = md.show_viewport = (k_ == key)
    if not key or key in MASKEN: return
    import numpy as np
    me_ = fl.data; nf_ = len(me_.polygons); lb = np.empty(nf_, np.int32); me_.attributes['lab'].data.foreach_get('value', lb)
    ids = {TEILE_NAMEN.index(x) for x in key if x in TEILE_NAMEN}; vs = set(); alle = set()
    for p in me_.polygons:
        alle.update(p.vertices)
        if lb[p.index] in ids: vs.update(p.vertices)
    # nur Punkte, die ausschliesslich an ausgeblendeten Flaechen haengen
    rest_ = set()
    for p in me_.polygons:
        if lb[p.index] not in ids: rest_.update(p.vertices)
    vg = fl.vertex_groups.new(name='_maske_%d' % len(MASKEN)); vg.add(sorted(vs - rest_), 1.0, 'REPLACE')
    md = fl.modifiers.new('_maske_%d' % len(MASKEN), 'MASK'); md.vertex_group = vg.name; md.invert_vertex_group = True; MASKEN[key] = md
TEILE_MAT = None
def teile_material():
    global TEILE_MAT
    if TEILE_MAT: return TEILE_MAT
    import numpy as np
    fl = sc.objects['Flamme']; me_ = fl.data; nf_ = len(me_.polygons); lb = np.empty(nf_, np.int32); me_.attributes['lab'].data.foreach_get('value', lb)
    PAL = np.array([[.9,.8,.6],[.15,.15,.2],[.2,.5,.9],[.3,.8,.3],[.3,.8,.3],[.9,.9,.2],[.9,.9,.2],[.5,.3,.1],[.5,.3,.1],[.6,.6,.6],[.6,.6,.6],[.9,.15,.1],[.9,.4,.9],[.2,.9,.9]])
    at = me_.attributes.new('_teile', 'FLOAT_COLOR', 'FACE'); c = np.ones((nf_, 4), np.float32); c[:, :3] = PAL[np.clip(lb, 0, len(PAL) - 1)]; at.data.foreach_set('color', c.ravel())
    m_ = bpy.data.materials.new('Teile'); m_.use_nodes = True; b_ = [x for x in m_.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'][0]
    an = m_.node_tree.nodes.new('ShaderNodeAttribute'); an.attribute_name = '_teile'; an.attribute_type = 'GEOMETRY'; m_.node_tree.links.new(an.outputs['Color'], b_.inputs['Base Color']); b_.inputs['Roughness'].default_value = .7
    TEILE_MAT = m_; return m_
HAAR_MASKE = None
def haare_aus(an):
    global HAAR_MASKE
    fl = sc.objects.get('Flamme')
    if fl is None or 'lab' not in fl.data.attributes: return
    if HAAR_MASKE is None:
        import numpy as np
        me_ = fl.data; nf_ = len(me_.polygons); lb = np.empty(nf_, np.int32); me_.attributes['lab'].data.foreach_get('value', lb)
        vg = fl.vertex_groups.new(name='_haare_bild'); vs = set()
        for p in me_.polygons:
            if lb[p.index] == 1: vs.update(p.vertices)
        vg.add(sorted(vs), 1.0, 'REPLACE'); HAAR_MASKE = fl.modifiers.new('_haare_bild', 'MASK'); HAAR_MASKE.vertex_group = vg.name; HAAR_MASKE.invert_vertex_group = True
    HAAR_MASKE.show_render = an; HAAR_MASKE.show_viewport = an
for a in ANS:
    if ar and a.get('aktion'):
        n, f = a['aktion'].split(':'); ad = ar.animation_data_create(); act = bpy.data.actions[n]; ad.action = act
        if hasattr(ad, 'action_slot') and ad.action_slot is None and len(getattr(act, 'slots', [])): ad.action_slot = act.slots[0]
        for t in list(ad.nla_tracks): t.mute = True
        sc.frame_set(int(f))
        if a.get('stoff', True) and TU: tuch_vorschau()
        if a.get('rock') and RK: rock_stellen(a['rock'].get('art', 'wind'), a['rock'].get('winkel', 80))
    elif ar:
        if ar.animation_data: ar.animation_data.action = None
        for pb in ar.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.rotation_euler = (0, 0, 0); pb.scale = (1, 1, 1)
        sc.frame_set(1)
        if a.get('rock') and RK: rock_stellen(a['rock'].get('art', 'wind'), a['rock'].get('winkel', 80))
    for o in sc.objects:
        if o.type == 'MESH':
            o.hide_render = o.name in a.get('aus', [])
            for i, s in enumerate(o.material_slots): s.material = ton if a.get('ton') else (teile_material() if a.get('teile') and o.name == 'Flamme' and ORIG[o.name][i] and ORIG[o.name][i].name.startswith('tripo') else ORIG[o.name][i])
    maske_setzen(list(a.get('maske', [])) + (['haare'] if a.get('haare') == 'aus' else []))
    try: ee.taa_render_samples = a.get('proben', 48)
    except Exception: pass
    if MOTOR == 'cycles': sc.cycles.samples = a.get('proben', 64)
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