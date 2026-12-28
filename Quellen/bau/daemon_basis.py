# Schritt 1: Daemonenkoenigin drehen, skalieren, bereinigen, reduzieren.
# Aufruf: blender -b --python daemon_basis.py -- <w3-20_sf.glb> <arbeitsordner> [drehung_grad]
import bpy, sys, os, math, numpy as np
from mathutils import Matrix, Vector
arg=sys.argv[sys.argv.index('--')+1:]
QUELLE,WORK=arg[0],arg[1]
DREH=float(arg[2]) if len(arg)>2 else -90.0
SCHEITEL=1.75  # Kopfhoehe wie die Ritterin, die Hoerner ragen darueber hinaus
DREIECKE=330000
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=QUELLE)
sc=bpy.context.scene
o=[x for x in sc.objects if x.type=='MESH'][0]
mw=o.matrix_world.copy()
for x in list(sc.objects):
    if x is not o: bpy.data.objects.remove(x)
o.parent=None
bpy.context.view_layer.objects.active=o; o.select_set(True)
me=o.data
print('ROH V',len(me.vertices),'F',len(me.polygons),'MAT',[m.name for m in me.materials],'UV',[u.name for u in me.uv_layers])
for i in bpy.data.images: print('BILD',i.name,tuple(i.size))
me.transform(Matrix.Rotation(math.radians(DREH),4,'Z')@mw); o.matrix_world=Matrix(); o.rotation_mode='XYZ'
def feld():
    a=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',a); return a.reshape(-1,3)
a=feld(); lo,hi=a.min(0),a.max(0); print('ROH MIN',lo,'MAX',hi)
mitte=abs(a[:,0])<.03*(hi[2]-lo[2])  # nur Kopfmitte, ohne Hoerner
s=SCHEITEL/(a[mitte][:,2].max()-lo[2])
me.transform(Matrix.Scale(s,4)@Matrix.Translation((0,0,-lo[2])))
o.name=me.name='Daemonin'
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=1e-6)
bpy.ops.mesh.dissolve_degenerate(threshold=1e-7)
bpy.ops.mesh.delete_loose()
bpy.ops.object.mode_set(mode='OBJECT')
print('SAUBER V',len(me.vertices),'F',len(me.polygons))
m=o.modifiers.new('d','DECIMATE'); m.ratio=min(1,DREIECKE/len(me.polygons)); bpy.ops.object.modifier_apply(modifier='d')
me=o.data
# Restpruefung: offene und mehrfach belegte Kanten, lose Inseln
import bmesh
bm=bmesh.new(); bm.from_mesh(me)
offen=sum(1 for e in bm.edges if len(e.link_faces)==1); mehr=sum(1 for e in bm.edges if len(e.link_faces)>2)
bm.verts.ensure_lookup_table(); seen=np.zeros(len(bm.verts),bool); ins=[]
for v in bm.verts:
    if seen[v.index]: continue
    st=[v]; seen[v.index]=True; g=[]
    while st:
        w=st.pop(); g.append(w.co[:])
        for e in w.link_edges:
            n=e.other_vert(w)
            if not seen[n.index]: seen[n.index]=True; st.append(n)
    ins.append(np.array(g))
bm.free(); ins.sort(key=len,reverse=True)
print('FERTIG V',len(me.vertices),'F',len(me.polygons),'offene Kanten',offen,'mehrfach',mehr,'Inseln',len(ins))
for g in ins[:25]: print('  Insel',len(g),g.min(0).round(3),g.max(0).round(3))
a=feld(); print('MIN',a.min(0).round(3),'MAX',a.max(0).round(3))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK,'daemon_basis.blend'),compress=True)
# Kontrollbilder
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'
sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'
sc.world=bpy.data.worlds.new('w'); sc.world.color=(.35,.35,.4)
cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; cam.type='ORTHO'
sc.render.resolution_x=sc.render.resolution_y=1000
def bild(n,d):
    d=Vector(d).normalized(); co.location=Vector((0,0,.9))+d*5; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    cam.ortho_scale=1.95; cam.clip_end=20; sc.render.filepath=os.path.join(WORK,'basis_'+n+'.png'); bpy.ops.render.render(write_still=True)
bild('vorn',(0,-1,0)); bild('links',(1,0,0)); bild('hinten',(0,1,0)); bild('schraeg',(-1,-1,.3))