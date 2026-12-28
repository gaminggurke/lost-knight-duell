# Kontrollbilder/Film. Aufruf: blender -b --python daemon_bild.py -- <work> <name> <anim:bild,...>
import bpy, sys, numpy as np
from mathutils import Vector
W,NAME,IT=sys.argv[-3]+'/',sys.argv[-2],[(q.split(':')[0],int(q.split(':')[1])) for q in sys.argv[-1].split(',')]
bpy.ops.wm.open_mainfile(filepath=W+'daemon_anim.blend'); sc=bpy.context.scene; ao=bpy.data.objects['Skelett']
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'; sh.show_backface_culling=True; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=.6; sc.render.film_transparent=False
sc.world=bpy.data.worlds.new('w2'); sc.world.color=(.35,.35,.4); sh.background_type='WORLD'
cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'; cam.ortho_scale=2.7; rs=900 if len(IT)<3 else 500; sc.render.resolution_x=sc.render.resolution_y=rs; rows=[]
for dv in [(-.45,-1,.10),(.5,1,.15)]:
    dv=Vector(dv).normalized(); cc.location=Vector((0,0,.95))+dv*6; cc.rotation_euler=(-dv).to_track_quat('-Z','Y').to_euler(); ro=[]
    for tn,fr in IT:
        for t in ao.animation_data.nla_tracks: t.mute=t.name!=tn
        sc.frame_set(fr); sc.render.filepath=W+'tmp.png'; bpy.ops.render.render(write_still=True); i=bpy.data.images.load(W+'tmp.png'); a=np.empty(rs*rs*4,np.float32); i.pixels.foreach_get(a); ro.append(a.reshape(rs,rs,4)); bpy.data.images.remove(i)
    rows.append(np.concatenate(ro,1))
a=np.concatenate(rows[::-1],0); i=bpy.data.images.new(NAME,a.shape[1],a.shape[0]); i.pixels.foreach_set(a.ravel()); i.filepath_raw=W+NAME+'.png'; i.file_format='PNG'; i.save()