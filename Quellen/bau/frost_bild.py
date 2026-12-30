# Kontrollbilder der Frostschuetzin nach dem Basis-Schritt (Cycles auf der Grafikkarte, OptiX, entrauscht).
# Aufruf: blender -b -Y --python frost_bild.py -- <work/frost> <work/daemon_basis.blend> <ausgabeordner_png>
# Prueft nebenbei, ob sich der Bogen sauber abtrennen laesst (Kugel um die linke Hand weg, dann Zusammenhang).
import bpy, sys, os, math, numpy as np
from mathutils import Vector, Matrix
arg=sys.argv[sys.argv.index('--')+1:]
W,DAEMON,AUS=arg[0],arg[1],arg[2]; os.makedirs(AUS,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(W,'frost_basis.blend'))
sc=bpy.context.scene; o=bpy.data.objects['Frost']; me=o.data
pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='OPTIX'; pr.get_devices()
for d in pr.devices: d.use=(d.type=='OPTIX')
print('GERAETE',[(d.name,d.type,d.use) for d in pr.devices])
sc.render.engine='CYCLES'; sc.cycles.device='GPU'; sc.cycles.samples=64; sc.cycles.use_adaptive_sampling=True
sc.cycles.use_denoising=True; sc.cycles.denoiser='OPENIMAGEDENOISE'; sc.cycles.max_bounces=6; sc.cycles.transparent_max_bounces=8
sc.render.use_persistent_data=True; sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'; sc.view_settings.exposure=0
sc.render.image_settings.file_format='PNG'; sc.render.resolution_percentage=100; sc.render.film_transparent=False
w=bpy.data.worlds.new('Hell'); sc.world=w
if w.node_tree is None: w.use_nodes=True
nt=w.node_tree; bg=next((n for n in nt.nodes if n.type=='BACKGROUND'),None) or nt.nodes.new('ShaderNodeBackground')
wo=next((n for n in nt.nodes if n.type=='OUTPUT_WORLD'),None) or nt.nodes.new('ShaderNodeOutputWorld'); nt.links.new(bg.outputs[0],wo.inputs[0])
bg.inputs[0].default_value=(.46,.46,.48,1); bg.inputs[1].default_value=1.0
def sonne(n,e,ang):
    l=bpy.data.lights.new(n,'SUN'); l.energy=e; l.angle=math.radians(ang); ob=bpy.data.objects.new(n,l); sc.collection.objects.link(ob); return ob
KEY,FILL,RIM=sonne('Key',1.7,28),sonne('Fill',.45,40),sonne('Rim',.9,20)
def richte(ob,L): ob.rotation_euler=(-Vector(L).normalized()).to_track_quat('-Z','Y').to_euler()
def licht(d):
    h=Vector((d.x,d.y,0)); h=h.normalized() if h.length>1e-3 else Vector((0,-1,0))
    rk=Matrix.Rotation(math.radians(38),3,'Z')@h; rf=Matrix.Rotation(math.radians(-70),3,'Z')@h
    richte(KEY,rk*math.cos(math.radians(42))+Vector((0,0,math.sin(math.radians(42)))))
    richte(FILL,rf*math.cos(math.radians(15))+Vector((0,0,math.sin(math.radians(15)))))
    richte(RIM,-h*math.cos(math.radians(35))+Vector((0,0,math.sin(math.radians(35)))))
cam=bpy.data.cameras.new('K'); cc=bpy.data.objects.new('K',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.clip_end=50
def kamera(ziel,d,ortho=None,linse=50,abstand=6,res=(1050,1400),rot=None):
    d=Vector(d).normalized(); cc.location=Vector(ziel)+d*abstand
    cc.rotation_euler=rot if rot else (-d).to_track_quat('-Z','Y').to_euler()
    if ortho: cam.type='ORTHO'; cam.ortho_scale=ortho
    else: cam.type='PERSP'; cam.lens=linse
    cam.clip_start=.05; sc.render.resolution_x,sc.render.resolution_y=res; licht(d)
def bild(n,spp=64):
    sc.cycles.samples=spp; sc.render.filepath=os.path.join(AUS,n+'.png'); bpy.ops.render.render(write_still=True); print('BILD',n)
def feld():
    a=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',a); return a.reshape(-1,3)
co=feld(); nv=len(co); print('NETZ V',nv,'F',len(me.polygons),'MIN',co.min(0).round(3),'MAX',co.max(0).round(3))
# ---- Bogenpruefung ----
E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
def komponenten(ok):
    e=E[ok[E[:,0]]&ok[E[:,1]]]; lab=np.arange(nv)
    while True:
        a0=lab[e[:,0]]; a1=lab[e[:,1]]; m=np.minimum(a0,a1); new=lab.copy(); np.minimum.at(new,a0,m); np.minimum.at(new,a1,m)
        while True:
            nn=new[new]
            if (nn==new).all(): break
            new=nn
        if (new==lab).all(): return lab
        lab=new
HL=np.array((0.406,-0.141,1.131)); HR=np.array((-0.474,-0.215,0.952))   # Handmitten, gemessen an den Vorschaubildern
for nm,h in (('links',HL),('rechts',HR)):
    m=np.linalg.norm(co-h,axis=1)<.07; print('HAND',nm,'Punkte in 7 cm',int(m.sum()),'Mitte',co[m].mean(0).round(3) if m.any() else None)
x,y,z=co.T
top=np.where(x>.3)[0][np.argmax(z[x>.3])]
bot=int(np.argmin(np.linalg.norm(co-np.array((0.357,-0.15,0.60)),axis=1)))  # rote Quaste am unteren Wurfarm
mk=np.abs(x)<.05; kopf=np.where(mk)[0][np.argmax(z[mk])]
print('BOGEN Spitze oben',co[top].round(3),'unten',co[bot].round(3),'Kopf',co[kopf].round(3))
bogen=np.zeros(nv,bool); kugel=np.zeros(nv,bool); RAD=None
for r in (.045,.06,.075,.09):
    kg=np.linalg.norm(co-HL,axis=1)<r; lab=komponenten(~kg); ct=np.bincount(lab,minlength=nv); res=[]
    gut=True; b=np.zeros(nv,bool)
    for s in (top,bot):
        c=lab[s]; g=lab==c; leck=bool(g[kopf]) or ct[c]>.15*nv
        res.append((int(ct[c]),co[g].min(0).round(3).tolist(),co[g].max(0).round(3).tolist(),'LECK' if leck else 'frei'))
        if leck: gut=False
        else: b|=g
    print('KUGEL r',r,'Punkte',int(kg.sum()),'oben/unten',res)
    if gut and RAD is None: RAD=r; bogen=b; kugel=kg
if RAD is None:  # beste Teilloesung: groesste Kugel, nur freie Teile
    kugel=np.linalg.norm(co-HL,axis=1)<.09; lab=komponenten(~kugel); ct=np.bincount(lab,minlength=nv)
    for s in (top,bot):
        c=lab[s]
        if not lab[kopf]==c and ct[c]<.15*nv: bogen|=lab==c
print('BOGEN ERGEBNIS Kugel',RAD,'Bogenpunkte',int(bogen.sum()),'Kugelpunkte',int(kugel.sum()))
if bogen.any(): g=co[bogen]; print('BOGEN Grenzen',g.min(0).round(3),g.max(0).round(3),'Laenge Spitze-Spitze',round(float(np.linalg.norm(co[top]-co[bot])),3))
np.savez(os.path.join(AUS,'bogen_test.npz'),bogen=bogen,kugel=kugel,HL=HL,RAD=RAD if RAD else -1)
# ---- Ansichten ----
VZ=0.91; VS=1.95
kamera((0,0,VZ),(0,-1,0),ortho=VS); bild('vorn')
kamera((0,0,VZ),(1,0,0),ortho=VS); bild('seite_links')
kamera((0,0,VZ),(-1,0,0),ortho=VS); bild('seite_rechts')
kamera((0,0,VZ),(0,1,0),ortho=VS); bild('hinten')
kamera((0.02,-0.05,0.93),(0.62,-0.78,0.10),linse=60,abstand=3.6); bild('schraeg')
kamera((-0.01,-0.10,1.46),(-0.28,-1,0.06),linse=85,abstand=1.75,res=(1100,1300)); bild('nah')
kamera((-0.013,-0.17,1.635),(-0.12,-1,0.02),linse=100,abstand=1.05,res=(1000,1100)); bild('gesicht')
kamera(tuple(HL),(0.35,-1,0.15),linse=100,abstand=0.95,res=(1000,1000)); bild('hand_links')
kamera(tuple(HR),(-0.6,-1,0.1),linse=100,abstand=0.95,res=(1000,1000)); bild('hand_rechts')
# Pruefbilder (nur fuer mich)
kamera((0,-0.12,0.55),(0.15,-1,0.25),linse=70,abstand=2.0,res=(800,800)); bild('p_knie',32)
kamera((0,0.08,1.0),(-0.4,1,0.1),linse=60,abstand=2.4,res=(800,900)); bild('p_ruecken',32)
kamera((-0.33,-0.12,1.05),(-1,-0.2,-0.35),linse=70,abstand=1.9,res=(800,900)); bild('p_aermel_rechts',32)
kamera((0.33,-0.12,1.05),(1,-0.2,-0.35),linse=70,abstand=1.9,res=(800,900)); bild('p_aermel_links',32)
kamera((0,0,0.9),(0,0,-1),ortho=1.5,res=(900,900),rot=(math.pi,0,0)); bild('p_unten',32)
kamera((0,-0.05,1.70),(0,-0.3,1),ortho=0.55,res=(900,900)); bild('p_oben',32)
# ---- Bogen in Signalfarbe ----
def mat(n,f,st):
    m=bpy.data.materials.new(n)
    if m.node_tree is None: m.use_nodes=True
    nt=m.node_tree; p=next((x for x in nt.nodes if x.type=='BSDF_PRINCIPLED'),None) or nt.nodes.new('ShaderNodeBsdfPrincipled')
    ou=next((x for x in nt.nodes if x.type=='OUTPUT_MATERIAL'),None) or nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(p.outputs[0],ou.inputs[0])
    p.inputs['Base Color'].default_value=f; p.inputs['Emission Color'].default_value=f; p.inputs['Emission Strength'].default_value=st; p.inputs['Roughness'].default_value=.5; return m
me.materials.append(mat('Signal_Gruen',(0.02,1.0,0.08,1),.6)); me.materials.append(mat('Signal_Orange',(1.0,0.30,0.0,1),.6))
nl=len(me.loops); lv=np.empty(nl,np.int64); me.loops.foreach_get('vertex_index',lv); ls=np.empty(len(me.polygons),np.int64); me.polygons.foreach_get('loop_start',ls)
pv=lv[ls[:,None]+np.arange(3)]; mi=np.zeros(len(me.polygons),np.int32); mi[bogen[pv].all(1)]=1; mi[kugel[pv].any(1)]=2
alt=np.zeros(len(me.polygons),np.int32); me.polygons.foreach_get('material_index',alt); me.polygons.foreach_set('material_index',mi); me.update()
kamera((0,0,VZ),(0,-1,0),ortho=VS); bild('signal_vorn')
kamera((0,0,VZ),(1,0,0),ortho=VS); bild('signal_seite')
me.polygons.foreach_set('material_index',alt); me.update()
# ---- Groessenvergleich mit der Daemonin ----
with bpy.data.libraries.load(DAEMON,link=False) as (src,dst): dst.objects=['Daemonin']
dm=dst.objects[0]; sc.collection.objects.link(dm)
dc=np.array([dm.matrix_world@v.co for v in dm.data.vertices]); print('DAEMONIN MIN',dc.min(0).round(3),'MAX',dc.max(0).round(3))
off=co[:,0].min()-dc[:,0].max()-0.30; dm.location.x+=off
lx0=dc[:,0].min()+off; lx1=co[:,0].max(); mitte=(lx0+lx1)/2
def kasten(n,lage,groesse,farbe,st=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=lage); b=bpy.context.active_object; b.name=n; b.scale=groesse
    b.data.materials.append(mat(n,farbe,st)); return b
sx=co[:,0].min()-0.15
for i in range(8): kasten('Mass%d'%i,(sx,0.45,0.125+0.25*i),(0.03,0.03,0.25),(0.02,0.02,0.02,1) if i%2==0 else (0.95,0.95,0.95,1))
kasten('Linie175',(mitte,0.6,1.75),(lx1-lx0+0.5,0.01,0.005),(0.9,0.05,0.05,1),2.0)
def text(t,lage,gr=.07):
    cu=bpy.data.curves.new('T','FONT'); cu.body=t; cu.size=gr; cu.align_x='CENTER'; ob=bpy.data.objects.new('T',cu); sc.collection.objects.link(ob)
    ob.location=lage; ob.rotation_euler=(math.pi/2,0,0); ob.data.materials.append(mat('Schrift',(0.03,0.03,0.03,1),0)); return ob
text('Frostschützin',(0.0,-0.8,-0.10)); text('Dämonin',(dc[:,0].mean()+off,-0.8,-0.10)); text('1,75 m',(lx1+0.12,-0.8,1.73),.05); text('Streifen je 25 cm',(sx,-0.8,2.04),.045)
breite=(lx1-lx0)+0.7
kamera((mitte,0,0.96),(0,-1,0),ortho=breite,res=(1700,int(1700*2.35/breite))); bild('vergleich')
print('VERGLEICH breite',round(breite,3),'versatz',round(off,3))