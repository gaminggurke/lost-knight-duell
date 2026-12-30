# Kontrollbild fuer frost_rig.blend / spaetere Stufen: CPU-Bilder (vorn, seitlich, hinten) aller Netze im Ruhezustand mit Knochen. Nur CPU.
# Aufruf: blender -b -Y --python frost_rig_bild.py -- <datei.blend> <ausgabe.ppm> [knochen 0/1]
import bpy, sys, os, numpy as np
A=sys.argv[sys.argv.index('--')+1:]; BL,OUT=A[0],A[1]; MIT_K=(A[2]!='0') if len(A)>2 else True
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import zeichnen, ppm, bild_lesen
bpy.ops.wm.open_mainfile(filepath=BL)
dg=bpy.context.evaluated_depsgraph_get()
COS=[]; FS=[]; UVS=[]; TEXS=[]; off=0
img=[i for i in bpy.data.images if i.name.startswith('Frost_Farbe')][0]; TEX=bild_lesen(img)
for ob in bpy.data.objects:
    if ob.type!='MESH' or ob.hide_render: continue
    oe=ob.evaluated_get(dg); me=oe.to_mesh(); me.calc_loop_triangles()
    M=np.array(ob.matrix_world); n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)@M[:3,:3].T+M[:3,3]
    nt=len(me.loop_triangles); F=np.empty(nt*3,np.int64); me.loop_triangles.foreach_get('vertices',F); F=F.reshape(-1,3)
    Lp=np.empty(nt*3,np.int64); me.loop_triangles.foreach_get('loops',Lp); Lp=Lp.reshape(-1,3)
    if me.uv_layers.active:
        uv=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',uv); uv=uv.reshape(-1,2)[Lp]
    else: uv=np.zeros((nt,3,2))
    # eigene Textur je Objekt (Aermel, Bogen ...): erste Bildtextur des ersten Materials
    t_=TEX
    if me.materials and me.materials[0] and me.materials[0].use_nodes:
        im_=[q.image for q in me.materials[0].node_tree.nodes if q.type=='TEX_IMAGE' and q.image]
        if im_ and not im_[0].name.startswith('Frost_'): t_=bild_lesen(im_[0])
        elif not im_:
            b_=[q for q in me.materials[0].node_tree.nodes if q.type=='BSDF_PRINCIPLED']; c_=b_[0].inputs['Base Color'].default_value[:3] if b_ else (.8,.8,.8)
            t_=np.ones((2,2,4),np.float32); t_[...,:3]=c_
    COS.append(co); FS.append(F); UVS.append(uv); TEXS.append(t_); oe.to_mesh_clear()
def bild(blick,mitte,groesse,res,oben=(0,0,1)):
    im=None; zb=None
    # je Objekt zeichnen und per Tiefe mischen (zeichnen hat einen eigenen z-Puffer; hier grob ueber Abstand zur Kamera je Pixel)
    d=np.array(blick,float); d/=np.linalg.norm(d); out=np.full((res[1],res[0],3),.82); dep=np.full((res[1],res[0]),-1e9)
    for co,F,uv,t_ in zip(COS,FS,UVS,TEXS):
        g=np.array((.123,.456,.789)); im=zeichnen(co,F,blick,oben=oben,mitte=mitte,groesse=groesse,res=res,tex=t_,UVt=uv,grund=tuple(g))
        dd=zeichnen(np.c_[co],F,blick,oben=oben,mitte=mitte,groesse=groesse,res=res,vfarbe=np.repeat(((co-np.array(mitte))@d)[:,None],3,1)*0+np.c_[(co-np.array(mitte))@d,np.zeros((len(co),2))],grund=(-1e9,0,0),flach=True)
        m=(np.abs(im-g).sum(2)>1e-6)&(dd[...,0]>dep)
        out[m]=im[m]; dep[m]=dd[...,0][m]
    return out
VW=[((0,-1,0),(0,-.05,.9),1.95,(820,1600)),((-1,0,0),(0,-.05,.9),1.95,(820,1600)),((1,0,0),(0,-.05,.9),1.95,(820,1600)),((0,1,0),(0,-.05,.9),1.95,(820,1600))]
ppm(OUT,np.concatenate([bild(*v) for v in VW],1)); print('FERTIG')
