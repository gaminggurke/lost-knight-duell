# Rueckimport der exportierten glb (Pruefung): leere Szene, glb laden, Aktionen auf die Animationsnamen bringen, als .blend speichern
# Aufruf: blender -b -Y --python frost_glb_import.py -- <datei.glb> <ziel.blend>   (Kopie von flamme_glb_import.py)
import bpy, sys
G,ZIEL=sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps=120 # wie im Bau (120 Bilder je Sekunde), sonst legt der Import die Schluessel auf 24 fps
bpy.ops.import_scene.gltf(filepath=G)
for o in bpy.data.objects: print('IMPORT obj',o.name,o.type,len(o.data.vertices) if o.type=='MESH' else (len(o.data.bones) if o.type=='ARMATURE' else ''), o.parent.name if o.parent else None)
ar=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
if ar.name!='Skelett': ar.name='Skelett'
for a in list(bpy.data.actions):
    n=a.name
    for suf in ('_Skelett','Skelett'):
        if n.endswith(suf) and len(n)>len(suf): n=n[:-len(suf)].rstrip('_')
    if n!=a.name: a.name=n
print('IMPORT aktionen',len(bpy.data.actions),sorted(a.name for a in bpy.data.actions)[:40])
if ar.animation_data:
    for t in list(ar.animation_data.nla_tracks): ar.animation_data.nla_tracks.remove(t)
    ar.animation_data.action=None
for o in bpy.data.objects:
    if o.type=='MESH': print('IMPORT gruppen',o.name,len(o.vertex_groups),'max Einfluesse',max((len(v.groups) for v in o.data.vertices),default=0))
for a in bpy.data.actions: a.use_fake_user=True # sonst werden die nun unbenutzten Aktionen nicht gespeichert
bpy.ops.wm.save_as_mainfile(filepath=ZIEL,compress=True); print('IMPORT gespeichert',ZIEL)