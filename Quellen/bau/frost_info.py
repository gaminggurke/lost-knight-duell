# Frostschuetzin, Analyse vor dem Basis-Schritt: Netz, Material, Inseln, Ausrichtung, kleine Vorschaubilder.
# Aufruf: blender -b -Y --python frost_info.py -- <w2-01_sf.glb> <ausgabeordner>
import bpy, sys, os, math, numpy as np
from mathutils import Matrix, Vector
arg=sys.argv[sys.argv.index('--')+1:]
QUELLE,AUS=arg[0],arg[1]; os.makedirs(AUS,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=QUELLE)
sc=bpy.context.scene
for x in sc.objects: print('OBJ',x.name,x.type,x.parent.name if x.parent else None,[round(v,4) for v in x.matrix_world.to_euler()],[round(v,4) for v in x.matrix_world.to_scale()])
o=[x for x in sc.objects if x.type=='MESH'][0]
me=o.data
print('ROH V',len(me.vertices),'F',len(me.polygons),'MAT',[m.name for m in me.materials],'UV',[u.name for u in me.uv_layers],'Attr',[a.name for a in me.attributes])
for i in bpy.data.images: print('BILD',i.name,tuple(i.size),i.depth,i.channels,i.alpha_mode)
for m in me.materials:
    print('MATERIAL',m.name,'blend',getattr(m,'surface_render_method',None),getattr(m,'blend_method',None))
    for n in m.node_tree.nodes:
        print('  NODE',n.type,n.name,getattr(n,'image',None) and n.image.name)
        for l in n.outputs:
            for k in l.links: print('     ',n.name,l.name,'->',k.to_node.name,k.to_socket.name)
    p=[n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED']
    if p:
        for s in ('Alpha','Metallic','Roughness','Transmission Weight','Emission Strength'):
            if s in p[0].inputs: print('   ',s,p[0].inputs[s].default_value, p[0].inputs[s].is_linked)
mw=o.matrix_world.copy()
me.transform(mw); o.matrix_world=Matrix()
for x in list(sc.objects):
    if x is not o: bpy.data.objects.remove(x)
o.parent=None
bpy.context.view_layer.objects.active=o; o.select_set(True)
a=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',a); a=a.reshape(-1,3)
lo,hi=a.min(0),a.max(0); print('ROH MIN',lo.round(4),'MAX',hi.round(4),'GROESSE',(hi-lo).round(4))
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=1e-6)
bpy.ops.object.mode_set(mode='OBJECT')
print('NACH MERGE V',len(me.vertices),'F',len(me.polygons))
# Inseln
nv=len(me.vertices); E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
lab=np.arange(nv)
while True:
    a0=lab[E[:,0]]; a1=lab[E[:,1]]; m=np.minimum(a0,a1); new=lab.copy()
    np.minimum.at(new,a0,m); np.minimum.at(new,a1,m)
    while True:
        nn=new[new]
        if (nn==new).all(): break
        new=nn
    if (new==lab).all(): break
    lab=new
co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
u,inv,cnt=np.unique(lab,return_inverse=True,return_counts=True)
order=np.argsort(-cnt)
print('INSELN',len(u))
H=hi[2]-lo[2]
for k in order[:80]:
    s=co[inv==k]; print('  INSEL',cnt[k],'min',s.min(0).round(3),'max',s.max(0).round(3))
# Vorschau: Workbench
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'
sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'
sc.world=bpy.data.worlds.new('w'); sc.world.color=(.6,.6,.62)
cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'
R=800; sc.render.resolution_x=sc.render.resolution_y=R
mid=(lo+hi)/2; ext=max(hi-lo)*1.05
def bild(n,d,ziel,S):
    d=Vector(d).normalized(); cc.location=Vector(ziel)+d*10*ext; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    cam.ortho_scale=S; cam.clip_end=40*ext; sc.render.filepath=os.path.join(AUS,'info_'+n+'.png'); bpy.ops.render.render(write_still=True)
    print('KAMERA',n,'ziel',[round(v,4) for v in ziel],'S',round(S,4),'R',R)
for n,d in (('mY',(0,-1,0)),('pX',(1,0,0)),('pY',(0,1,0)),('mX',(-1,0,0)),('oben',(0,0,1))):
    bild(n,d,mid,ext)
# Kopf gross (oberstes Fuenftel)
kz=hi[2]-0.12*H; ziel=(mid[0],mid[1],kz)
for n,d in (('kopf_mY',(0,-1,0)),('kopf_pX',(1,0,0)),('kopf_pY',(0,1,0)),('kopf_mX',(-1,0,0))):
    bild(n,d,ziel,0.3*H)
# GPU-Geraete fuer Cycles
try:
    pr=bpy.context.preferences.addons['cycles'].preferences
    for t in ('OPTIX','CUDA','HIP','ONEAPI','METAL'):
        try:
            pr.compute_device_type=t; pr.get_devices()
            print('GERAETE',t,[(d.name,d.type) for d in pr.devices])
        except Exception as e: print('GERAETE',t,'nein',e)
except Exception as e: print('CYCLES?',e)