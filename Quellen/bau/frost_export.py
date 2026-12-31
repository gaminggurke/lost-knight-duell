# Export fuers Spiel (Kette: frost_basis -> frost_umbau -> frost_teile -> frost_rig -> frost_aermel -> frost_bogen -> frost_anim -> frost_ult -> frost_wippe -> frost_unterleib -> frost_unterrock -> frost_anzug ->
# hier; Kopie von flamme_export.py). Aufruf: blender -b -Y --python frost_export.py -- <work/frost> <ziel.glb> [maske.png]
# (Ziel zuerst in /tmp/opencode, danach mit mv -f nach work/frost/frost.glb)
import bpy,sys
import numpy as np
A_=sys.argv[sys.argv.index('--')+1:]; W,ZIEL=A_[:2]
bpy.ops.wm.open_mainfile(filepath=W+'/frost_anzug.blend')  # frost_anzug.py: Strumpf-/V-Kanten geometrisch geschnitten (auf frost_unterrock.blend: Leggings unter dem Rock, Rock-Innenseite); darin auch Ult-Koerper (frost_ult.py, Punkt 2 aus frost_unterleib.py) und Brustknochen brustL/brustR (frost_wippe.py)
# Hautglanz wie bei Daemonin und Flamme (dezent, auf allen Hautflaechen gleich): im ORM-Bild auf der Haut Rauheit 0,38 und kein Metall,
# die Ult-Haut (Haut_Ult) ebenso 0,38, damit zwischen Kopf/Schultern/Beinen und dem Ult-Koerper kein Glanzunterschied entsteht.
# Ihre Haut ist sehr hell (Gesicht ~0,92/0,79/0,77, r/g ~1,16): die Hautgrenzen der Flamme (r > 1,15 g) sind hier zu knapp, daher 1,07.
HAUT_RAU=.38
mt=bpy.data.objects['Frost'].data.materials[0]
om=[n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith('Frost_ORM')][0]
cm=[n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith('Frost_Farbe')][0]
def _px(i): w,h=i.size; a=np.empty(w*h*4,np.float32); i.pixels.foreach_get(a); return a.reshape(h,w,4)
C_=_px(cm)[...,:3]; O_=_px(om); sat_=(C_.max(-1)-C_.min(-1))/np.maximum(C_.max(-1),1e-4)
alt_=(C_[...,0]>.25)&(C_[...,0]>C_[...,1]*1.15)&(C_[...,1]>C_[...,2]*.9)&(C_[...,2]<C_[...,0]*.9)&(sat_<.55)&(O_[...,2]<.35)
hm=(C_[...,0]>.40)&(C_[...,0]>C_[...,1]*1.07)&(C_[...,1]>C_[...,2]*.93)&(C_[...,2]<C_[...,0]*.93)&(sat_<.45)&(O_[...,2]<.35)
for ax in (0,1):
    for s_ in (-1,1): hm=hm&np.roll(hm,s_,ax) # Raender (Muster, Naehte) nicht anfassen
print('EXPORT Hautmaske: Pixel',int(hm.sum()),'(Grenzen der Flamme ergaeben',int(alt_.sum()),') von',hm.size,'| Rauheit vorher',round(float(O_[hm,1].mean()),3),'Metall vorher',round(float(O_[hm,2].mean()),3))
if len(A_)>2:
    v_=(np.clip(C_,0,1)*.55*255).astype(np.uint8); v_[hm]=[255,60,60]; v_=v_[::-1][::4,::4]  # Kontrollbild (PPM, ohne PIL in Blender)
    with open(A_[2],'wb') as f_: f_.write(b'P6 %d %d 255\n'%(v_.shape[1],v_.shape[0])); f_.write(np.ascontiguousarray(v_).tobytes())
    print('EXPORT Maske',A_[2])
O_[hm,1]=HAUT_RAU; O_[hm,2]=0.0; om.pixels.foreach_set(O_.ravel()); om.update()
bh=[n for n in bpy.data.materials['Haut_Ult'].node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; bh.inputs['Roughness'].default_value=HAUT_RAU
# Vertexfarben nur am Ult-Koerper (wie bei der Flamme; ult.gd legt sie mit farbe_an auf die Haut)
for o in bpy.data.objects:
    if o.type=='MESH' and o.name!='UltKoerper' and len(o.data.color_attributes):
        print('EXPORT Vertexfarben entfernt',o.name,[c.name for c in o.data.color_attributes])
        for c in list(o.data.color_attributes): o.data.color_attributes.remove(c)
uk=bpy.data.objects['UltKoerper']; uk.data.color_attributes.active_color=uk.data.color_attributes['Farbe']
ao=bpy.data.objects['Skelett']
print('EXPORT aktive Aktion',ao.animation_data.action.name if ao.animation_data.action else None); ao.animation_data.action=None
for pb in ao.pose.bones: pb.matrix_basis.identity()
for t in ao.animation_data.nla_tracks: t.mute=False
for o in bpy.data.objects: o.hide_set(False); o.hide_render=False; o.select_set(o.type in ('MESH','ARMATURE'))
for o in bpy.data.objects: print('EXPORT obj',o.name,o.type,len(o.data.vertices) if o.type=='MESH' else len(o.data.bones))
bpy.context.view_layer.objects.active=ao
bpy.ops.export_scene.gltf(filepath=ZIEL,use_selection=True,export_animation_mode='NLA_TRACKS',export_yup=True,export_image_format='AUTO',export_force_sampling=True,export_optimize_animation_size=True,export_optimize_animation_keep_anim_armature=True,export_tangents=False,export_vertex_color='ACTIVE')
print('EXPORT fertig',ZIEL)
