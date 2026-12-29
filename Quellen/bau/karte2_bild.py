# Karte 2: Ansichten rendern (Eevee auf der Grafikkarte). Aufruf: blender -b <blend> --python karte2_bild.py -- <ordner> [name x y z rx ry rz linse|ortho ...]
import bpy, sys, os, math
arg = sys.argv[sys.argv.index('--') + 1:]
AUS = arg[0]; os.makedirs(AUS, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = 'BLENDER_EEVEE'
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.render.resolution_percentage = 100
sc.render.image_settings.file_format = 'JPEG'
w = bpy.data.worlds.new('W'); sc.world = w
if w.node_tree is None: w.use_nodes = True
nt = w.node_tree
bg = next((n for n in nt.nodes if n.type == 'BACKGROUND'), None) or nt.nodes.new('ShaderNodeBackground')
wo = next((n for n in nt.nodes if n.type == 'OUTPUT_WORLD'), None) or nt.nodes.new('ShaderNodeOutputWorld')
nt.links.new(bg.outputs[0], wo.inputs[0])
bg.inputs[0].default_value = (0.45, 0.55, 0.7, 1); bg.inputs[1].default_value = 0.8
s = bpy.data.objects.new('Sonne', bpy.data.lights.new('Sonne', 'SUN')); sc.collection.objects.link(s)
s.data.energy = 3.5; s.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
cam = bpy.data.objects.new('K', bpy.data.cameras.new('K')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.clip_end = 2000
liste = arg[1:]
i = 0
while i + 7 < len(liste) + 1 and i < len(liste):
    name, x, y, z, rx, ry, rz, l = liste[i:i + 8]; i += 8
    cam.location = (float(x), float(y), float(z)); cam.rotation_euler = (math.radians(float(rx)), math.radians(float(ry)), math.radians(float(rz)))
    if l.startswith('ortho'):
        cam.data.type = 'ORTHO'; cam.data.ortho_scale = float(l[5:])
        sc.render.resolution_x, sc.render.resolution_y = 1100, 1400
    else:
        cam.data.type = 'PERSP'; cam.data.lens = float(l)
        sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.render.filepath = os.path.join(AUS, name + '.jpg')
    bpy.ops.render.render(write_still=True)
    print('BILD', name)