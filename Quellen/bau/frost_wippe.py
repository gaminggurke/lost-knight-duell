# Frostschuetzin: zwei Brustknochen brustL/brustR fuer die Wipp-Physik (Spiel/wippe.gd), Kopie von flamme_wippe.py.
# Kette: frost_anim.py -> frost_ult.py -> hier -> frost_unterleib.py -> frost_export.py. Aufruf: blender -b -Y --python frost_wippe.py -- <work/frost> [bild <ordner>]
# Liest work/frost/frost_ult.blend, schreibt work/frost/frost_wippe.blend. Form, Ruhepose und alle anderen Gewichte bleiben gleich;
# in der Brustregion geht ein weicher Anteil der Rumpfgewichte (chest/spine/hips/clav) an brustL/brustR ueber.
import bpy, sys, math, numpy as np
from mathutils import Vector, Euler, Matrix
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'frost_ult.blend')
ao=bpy.data.objects['Skelett']; RB={b.name:np.array(b.head_local) for b in ao.data.bones}
RUMPF=('chest','spine','hips','clavL','clavR')
# Blickrichtung des Oberkoerpers: senkrecht zur Schulterlinie (sie steht leicht schraeg), waagerecht
s_=RB['upperarmL']-RB['upperarmR']; s_[2]=0; s_/=np.linalg.norm(s_); F=np.array([s_[1],-s_[0],0.0])
if F[1]>0: F=-F
UC=float(RB['chest']@s_)
def ss(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def daten(o):
    me=o.data; gn=[g.name for g in o.vertex_groups]; P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    tor=np.array([sum(e.weight for e in v.groups if gn[e.group] in RUMPF) for v in me.vertices]); return P,tor
def spitzen(o,nur_mat=None):
    P,tor=daten(o); m0=(tor>.5)&(P[:,2]>1.15)&(P[:,2]<1.42)
    if nur_mat is not None:
        ok=np.zeros(len(P),bool)
        for p_ in o.data.polygons:
            if p_.material_index==nur_mat: ok[list(p_.vertices)]=True
        m0&=ok
    u=P@s_-UC; r={}
    for sg,nm in ((-1,'brustR'),(1,'brustL')):
        m=m0&(sg*u>.03)&(sg*u<.20); i=np.nonzero(m)[0]; r[nm]=P[i[np.argmax(P[i]@F)]]
    return r
uk=bpy.data.objects['UltKoerper']; dm=bpy.data.objects['Frost']
hi=[i for i,m_ in enumerate(uk.data.materials) if m_.name=='Haut_Ult'][0]
T_ULT=spitzen(uk,hi)
# Drehpunkt an der Brustwand hinter der Ult-Brust (dort setzt die Brust an), gemeinsam fuer beide Koerper.
# Ihr Oberkoerper ist in der Ruhelage um ~12 Grad gedreht (linke Schulter hinten); F folgt der Schulterlinie, die Ult-Brust ebenso.
KOPF={nm:T_ULT[nm]-F*.09+np.array([0,0,.005]) for nm in T_ULT}
# Bekleidet: der Anzug liegt eng an (die Ult-Brust ist auf ihn gezogen); die Spitze ist der Punkt, an dem die Ult-Brustachse
# den Anzug durchstoesst (Haare davor zaehlen nicht)
from mathutils.bvhtree import BVHTree
assert all(abs(x-y)<1e-6 for q in (dm,uk,ao) for r_,c_ in zip(q.matrix_world,Matrix.Identity(4)) for x,y in zip(r_,c_)),'Objekte nicht in Grundstellung'
_,tor_kl=daten(dm); VKL=[v.co.copy() for v in dm.data.vertices]; PKL=[p_.vertices[:] for p_ in dm.data.polygons]; bvk=BVHTree.FromPolygons(VKL,PKL); T_KL={}
for nm in KOPF:
    a_=Vector(T_ULT[nm]-KOPF[nm]).normalized(); o_=Vector(KOPF[nm]); t_=None
    for _ in range(8):
        h_=bvk.ray_cast(o_,a_,.3)
        if h_[0] is None: break
        if float(np.mean(tor_kl[list(PKL[h_[2]])]))>.5: t_=np.array(h_[0]); break
        o_=h_[0]+a_*1e-4
    assert t_ is not None,('kein Anzug vor der Brust',nm)
    T_KL[nm]=t_
for nm in KOPF: print('WIPPE',nm,'Kopf',KOPF[nm].round(3),'Spitze ult',T_ULT[nm].round(3),'bekleidet',T_KL[nm].round(3))
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=ao; ao.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for nm in KOPF:
    if nm in ao.data.edit_bones: ao.data.edit_bones.remove(ao.data.edit_bones[nm])
    eb=ao.data.edit_bones.new(nm); eb.head=Vector(KOPF[nm]); eb.tail=Vector(T_KL[nm]); eb.roll=0.0; eb.parent=ao.data.edit_bones['chest']; eb.use_connect=False; eb.use_deform=True
bpy.ops.object.mode_set(mode='OBJECT')
# Weiches Feld: voll auf dem vorstehenden Teil, faellt zur Brustwand (h->0) und zum Rand (r->aussen) auf 0
# grosse, hoch sitzende Brust; der Anzug folgt ihr eng, also fuer beide dasselbe Feld
FELD={'ult':(T_ULT,.046,.104),'kl':(T_KL,.046,.104)}
def feld(P,art):
    T,ri,ra=FELD[art]; W={}
    for nm in KOPF:
        k_=KOPF[nm]; a=T[nm]-k_; H=np.linalg.norm(a); a/=H; q=P-k_; h=q@a; r=np.linalg.norm(q-np.outer(h,a),axis=1)
        W[nm]=ss(.08*H,.62*H,h)*ss(ra,ri,r)
    return W
def gewichte(o,art):
    P,tor=daten(o); W=feld(P,art); me=o.data; gn=[g.name for g in o.vertex_groups]
    for nm,w in W.items():
        vg=o.vertex_groups.get(nm) or o.vertex_groups.new(name=nm); gn=[g.name for g in o.vertex_groups]
        for i in np.nonzero((w>1e-4)&(tor>1e-4))[0]:
            v=me.vertices[i]; t=sum(e.weight for e in v.groups if gn[e.group] in RUMPF); summe=sum(e.weight for e in v.groups if gn[e.group]!=nm)
            if t<=0: continue
            wb=float(w[i])*t # nur der Rumpfanteil wandert, Arme/Haare bleiben unberuehrt
            for e in v.groups:
                if gn[e.group] in RUMPF: e.weight=e.weight*(1-float(w[i]))
            vg.add([int(i)],wb,'REPLACE')
    for nm in W:
        gi=o.vertex_groups[nm].index; print('WIPPE',o.name,nm,'>0.05:',sum(1 for v in me.vertices if any(e.group==gi and e.weight>.05 for e in v.groups)))
for n_,art in (('Frost','kl'),('UltKoerper','ult'),('UltRest','ult')): gewichte(bpy.data.objects[n_],art)
bpy.ops.wm.save_as_mainfile(filepath=WORK+'frost_wippe.blend',compress=True); print('WIPPE gespeichert')
# ---- Kontrollbilder: Ruhe und ausgelenkt (runter/hoch/seitlich), bekleidet und Ult
if len(A_)>2 and A_[1]=='bild':
    Z=A_[2]+'/'; sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'; sh.show_cavity=True
    sc.render.resolution_x=500; sc.render.resolution_y=500; sc.render.image_settings.file_format='JPEG'
    for t in ao.animation_data.nla_tracks: t.mute=True
    ao.animation_data.action=None
    for pb in ao.pose.bones: pb.matrix_basis.identity()
    cam=bpy.data.cameras.new('c'); cam.lens=50; cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc
    ULT={'UltKoerper','UltRest'}
    for art in ('n','u'):
        for q in bpy.data.objects:
            if q.type=='MESH': q.hide_render=((q.name in ULT)!=(art=='u')) or q.name in ('Pfeil','ZugR')
        for pose,(rx,rz) in (('ruhe',(0,0)),('runter',(-22,0)),('hoch',(18,0)),('seit',(0,12))):
            for nm in KOPF: ao.pose.bones[nm].rotation_mode='XYZ'; ao.pose.bones[nm].rotation_euler=(0,0,0)
            bpy.context.view_layer.update()
            for nm in KOPF:
                pb=ao.pose.bones[nm]; M=pb.bone.matrix_local.to_3x3().inverted() @ Euler((math.radians(rx),0,math.radians(rz))).to_matrix() @ pb.bone.matrix_local.to_3x3()
                pb.rotation_euler=M.to_euler('XYZ')
            bpy.context.view_layer.update()
            for w_ in (0,80):
                r=math.radians(w_); d=Vector((math.sin(r),-math.cos(r),0)); cc.location=Vector((0.0,-0.15,1.22))+d*0.85; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
                sc.render.filepath=Z+'w_%s_%s_%d.jpg'%(art,pose,w_); bpy.ops.render.render(write_still=True)
