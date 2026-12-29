# Export fuers Spiel (Kette: daemon_anim.py -> daemon_ult.py -> daemon_wippe.py -> daemon_rock.py -> daemon_rock2.py -> daemon_unterleib.py -> daemon_rock3.py -> daemon_stiefel.py -> hier). Aufruf: blender -b --python daemon_export.py -- <work> <ziel.glb>
import bpy,sys
W,ZIEL=sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.open_mainfile(filepath=W+'/daemon_stiefel.blend') # saubere Stiefelschaefte (daemon_stiefel.py); Rock neu gebaut (daemon_rock3.py); Unterleib aus dem Ult-Koerper (daemon_unterleib.py); ohne lange Rock-Seitenteile (daemon_rock2.py); mit Ult-Koerper (daemon_ult.py), Brustknochen brustL/brustR (daemon_wippe.py) und dem Rock statt Schurz/Schleppe (daemon_rock.py)
for i in bpy.data.images: # das Schild ist klein, 1024 reichen
    if (i.name.startswith('Schild_') or i.name.startswith('Image_')) and i.size[0]>1024: i.scale(1024,1024)
# Hautglanz (dezent, auf allen Hautflaechen der Daemonin gleich): im ORM-Bild der Daemonin auf der Haut Rauheit 0,38 und kein Metall,
# die Ult-Haut (Haut_Ult, Unterleib) ebenso 0,38, damit kein Glanzunterschied zwischen alter Haut und Unterleib entsteht
import numpy as np
HAUT_RAU=.38
om=[n.image for n in bpy.data.objects['Daemonin'].data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image.name.startswith('ORM')][0]
cm=[n.image for n in bpy.data.objects['Daemonin'].data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image.name.startswith('Color')][0]
def _px(i): w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); return a.reshape(h,w,4)
C_=_px(cm)[...,:3]; O_=_px(om); sat_=(C_.max(-1)-C_.min(-1))/np.maximum(C_.max(-1),1e-4)
hm=(C_[...,0]>.25)&(C_[...,0]>C_[...,1]*1.15)&(C_[...,1]>C_[...,2]*.9)&(C_[...,2]<C_[...,0]*.9)&(sat_<.55)&(O_[...,2]<.35)
for ax in (0,1):
    for s_ in (-1,1): hm=hm&np.roll(hm,s_,ax) # Raender (Gold, Naehte) nicht anfassen
O_[hm,1]=HAUT_RAU; O_[hm,2]=0.0; om.pixels.foreach_set(O_.ravel()); om.update(); print('Hautglanz: Pixel',int(hm.sum()))
bh=[n for n in bpy.data.materials['Haut_Ult'].node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; bh.inputs['Roughness'].default_value=HAUT_RAU
ao=bpy.data.objects['Skelett']
for t in ao.animation_data.nla_tracks: t.mute=False
for o in bpy.data.objects: o.hide_set(False); o.select_set(o.type in ('MESH','ARMATURE'))
bpy.context.view_layer.objects.active=ao
bpy.ops.export_scene.gltf(filepath=ZIEL,use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True,export_image_format='AUTO',export_force_sampling=True,export_optimize_animation_size=True,export_optimize_animation_keep_anim_armature=True,export_tangents=False,export_vertex_color='ACTIVE')