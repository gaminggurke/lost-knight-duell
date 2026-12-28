import bpy,sys,math,bmesh
from mathutils import Vector
A=sys.argv[sys.argv.index('--')+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+'/daemon_ult.blend'); sc=bpy.context.scene
k=bpy.data.objects['UltKoerper']; me=k.data; mn=[m.name for m in me.materials]; weg={i for i,n in enumerate(mn) if n in ('Stoff_Top','Stoff_Hose','Knopf')}
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index in weg],context='FACES'); bm.to_mesh(me); bm.free(); me.update()
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type=A[2] if len(A)>2 else 'TEXTURE'; sh.light='STUDIO'; sh.show_backface_culling=True
sc.world=bpy.data.worlds.new('w'); sc.world.color=(.1,.8,.1); sc.view_settings.view_transform='Standard'; sc.render.resolution_x=600; sc.render.resolution_y=600; sc.render.image_settings.file_format='JPEG'
cam=bpy.data.cameras.new('c'); cam.lens=50; cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc
for t in bpy.data.objects['Skelett'].animation_data.nla_tracks: t.mute=True
for q in bpy.data.objects:
    if q.type=='MESH': q.hide_render=q.name not in ('UltKoerper','UltRest')
for nr,(w_,ab,zh) in enumerate([(0,.75,1.2),(40,.75,1.2),(80,.75,1.2),(-50,.75,1.2),(0,.9,.85),(150,.9,1.0)]):
    r=math.radians(w_); d=Vector((math.sin(r),-math.cos(r),.0)); cc.location=Vector((0,-.1,zh))+d*ab; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=A[1]+'/n%d.jpg'%nr; bpy.ops.render.render(write_still=True)