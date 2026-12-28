# Ritterin: Ult-Haut schattieren (haut_schatten.py) und neu exportieren. Liest minigame work/ult_detail.blend (wird nicht veraendert),
# danach dieselben Schritte wie das Ende von minigame ult_detail.py. Aufruf: blender -b --python ritterin_schatten.py -- <minigame work> <ziel.glb>
import bpy, sys, os
from mathutils import Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import haut_schatten
W, ZIEL = sys.argv[sys.argv.index('--') + 1:][:2]
bpy.ops.wm.open_mainfile(filepath=W + '/ult_detail.blend')
ao = bpy.data.objects['Skelett']; k = bpy.data.objects['Koerper']; rest = bpy.data.objects['Rest']
for t in ao.animation_data.nla_tracks: t.mute = True
haut_schatten.anwenden(k.data, ao)
for n_ in ('Top', 'Hose', 'Knopf'): bpy.data.objects[n_].data.transform(bpy.data.objects[n_].matrix_basis); bpy.data.objects[n_].matrix_basis = Matrix()
bpy.ops.object.select_all(action='DESELECT')
for n_ in ('Koerper', 'Top', 'Hose', 'Knopf'): bpy.data.objects[n_].select_set(True)
bpy.context.view_layer.objects.active = k; bpy.ops.object.join(); k.name = 'UltKoerper'; rest.name = 'UltRest'
k.data.color_attributes.active_color = k.data.color_attributes['Farbe']
for t in ao.animation_data.nla_tracks: t.mute = False
bpy.ops.object.select_all(action='DESELECT'); ao.select_set(True)
for q in bpy.data.objects:
    if q.type == 'MESH':
        q.select_set(True); q.hide_render = False
        for c in list(q.data.color_attributes):
            if not (q == k and c.name == 'Farbe'): q.data.color_attributes.remove(c)
bpy.ops.export_scene.gltf(filepath=ZIEL, use_selection=True, export_animation_mode='NLA_TRACKS', export_yup=True, export_image_format='AUTO', export_force_sampling=True, export_optimize_animation_size=False, export_tangents=False, export_vertex_color='ACTIVE')
print('RITTERIN EXPORT ok')