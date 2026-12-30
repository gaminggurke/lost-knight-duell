# Export fuers Spiel (Kette: flamme_basis -> flamme_teile -> flamme_rig -> flamme_aermel -> flamme_bogen -> flamme_anim -> flamme_ult -> flamme_wippe -> flamme_unterleib -> flamme_unterrock -> hier; Vorlage daemon_export.py).
# Aufruf: blender -b -Y --python flamme_export.py -- <work/flamme> <ziel.glb>   (Ziel zuerst in /tmp/opencode, danach mit mv -f nach work/flamme/flamme.glb)
import bpy,sys
import numpy as np
W,ZIEL=sys.argv[sys.argv.index('--')+1:][:2]
bpy.ops.wm.open_mainfile(filepath=W+'/flamme_unterrock.blend') # Ult-Koerper (flamme_ult.py, Punkt 2 aus flamme_unterleib.py), Brustknochen brustL/brustR (flamme_wippe.py), Po unter dem Rock und Rock-Innenseite (flamme_unterrock.py)
# Hautglanz wie bei der Daemonin (dezent, auf allen Hautflaechen gleich): im ORM-Bild auf der Haut Rauheit 0,38 und kein Metall,
# die Ult-Haut (Haut_Ult) ebenso 0,38, damit zwischen Kopf/Haenden und dem Ult-Koerper kein Glanzunterschied entsteht
HAUT_RAU=.38
mt=bpy.data.objects['Flamme'].data.materials[0]
om=[n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith('ORM')][0]
cm=[n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith('Color')][0]
def _px(i): w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); return a.reshape(h,w,4)
C_=_px(cm)[...,:3]; O_=_px(om); sat_=(C_.max(-1)-C_.min(-1))/np.maximum(C_.max(-1),1e-4)
hm=(C_[...,0]>.25)&(C_[...,0]>C_[...,1]*1.15)&(C_[...,1]>C_[...,2]*.9)&(C_[...,2]<C_[...,0]*.9)&(sat_<.55)&(O_[...,2]<.35)
for ax in (0,1):
    for s_ in (-1,1): hm=hm&np.roll(hm,s_,ax) # Raender (Muster, Naehte) nicht anfassen
print('EXPORT Hautglanz: Pixel',int(hm.sum()),'Rauheit vorher',round(float(O_[hm,1].mean()),3),'Metall vorher',round(float(O_[hm,2].mean()),3))
O_[hm,1]=HAUT_RAU; O_[hm,2]=0.0; om.pixels.foreach_set(O_.ravel()); om.update()
bh=[n for n in bpy.data.materials['Haut_Ult'].node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; bh.inputs['Roughness'].default_value=HAUT_RAU
ao=bpy.data.objects['Skelett']
print('EXPORT aktive Aktion',ao.animation_data.action.name if ao.animation_data.action else None); ao.animation_data.action=None
for pb in ao.pose.bones: pb.matrix_basis.identity()
for t in ao.animation_data.nla_tracks: t.mute=False
for o in bpy.data.objects: o.hide_set(False); o.hide_render=False; o.select_set(o.type in ('MESH','ARMATURE'))
for o in bpy.data.objects: print('EXPORT obj',o.name,o.type,len(o.data.vertices) if o.type=='MESH' else len(o.data.bones))
bpy.context.view_layer.objects.active=ao
bpy.ops.export_scene.gltf(filepath=ZIEL,use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True,export_image_format='AUTO',export_force_sampling=True,export_optimize_animation_size=True,export_optimize_animation_keep_anim_armature=True,export_tangents=False,export_vertex_color='ACTIVE')
print('EXPORT fertig',ZIEL)