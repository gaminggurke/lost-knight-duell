# Export fuers Spiel (Kette: daemon_anim.py -> daemon_ult.py -> daemon_wippe.py -> daemon_rock.py -> daemon_rock2.py -> daemon_unterleib.py -> hier). Aufruf: blender -b --python daemon_export.py -- <work> <ziel.glb>
import bpy,sys
W,ZIEL=sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.open_mainfile(filepath=W+'/daemon_unterleib.blend') # Unterleib aus dem Ult-Koerper (daemon_unterleib.py); ohne lange Rock-Seitenteile (daemon_rock2.py); mit Ult-Koerper (daemon_ult.py), Brustknochen brustL/brustR (daemon_wippe.py) und dem Rock statt Schurz/Schleppe (daemon_rock.py)
for i in bpy.data.images: # das Schild ist klein, 1024 reichen
    if (i.name.startswith('Schild_') or i.name.startswith('Image_')) and i.size[0]>1024: i.scale(1024,1024)
ao=bpy.data.objects['Skelett']
for t in ao.animation_data.nla_tracks: t.mute=False
for o in bpy.data.objects: o.hide_set(False); o.select_set(o.type in ('MESH','ARMATURE'))
bpy.context.view_layer.objects.active=ao
bpy.ops.export_scene.gltf(filepath=ZIEL,use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True,export_image_format='AUTO',export_force_sampling=True,export_optimize_animation_size=True,export_optimize_animation_keep_anim_armature=True,export_tangents=False,export_vertex_color='ACTIVE')