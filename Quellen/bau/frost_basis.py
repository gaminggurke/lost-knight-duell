# Schritt 1 Frostschuetzin: drehen, skalieren (Scheitel 1,75 m), Fuesse auf z=0, bereinigen, lose Teile abtrennen, reduzieren.
# Aufruf: blender -b -Y --python frost_basis.py -- <w2-01_sf.glb> <arbeitsordner> [drehung_grad] [kopf_x] [band]
#  drehung_grad: Drehung um Z, damit sie nach -Y schaut (Modell schaut nach +X, also -90)
#  kopf_x, band: seitliche Lage der Kopfmitte und halbe Breite des Suchstreifens fuer den Scheitel, in Anteilen der Rohhoehe
#  (gemessen an den Vorschaubildern von frost_info.py: Kopfmitte -0.007, Hoerner liegen ausserhalb von +-0.025)
import bpy, sys, os, math, numpy as np, bmesh
from mathutils import Matrix, Vector, kdtree
arg=sys.argv[sys.argv.index('--')+1:]
QUELLE,WORK=arg[0],arg[1]; os.makedirs(WORK,exist_ok=True)
DREH=float(arg[2]) if len(arg)>2 else -90.0
KX=float(arg[3]) if len(arg)>3 else -0.007
BAND=float(arg[4]) if len(arg)>4 else 0.025
SCHEITEL=1.75   # Schaedeldach wie Ritterin und Daemonin; Ahoge, Hoerner und Bogen ragen darueber
DREIECKE=330000
NAH=0.008       # Inseln naeher als 8 mm am Koerper gelten als angewachsen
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
print('ROH V',len(me.vertices),'F',len(me.polygons),'MAT',[m.name for m in me.materials])
me.transform(Matrix.Rotation(math.radians(DREH),4,'Z')@mw); o.matrix_world=Matrix(); o.rotation_mode='XYZ'
def feld(m=None):
    m=m or o.data; a=np.empty(len(m.vertices)*3); m.vertices.foreach_get('co',a); return a.reshape(-1,3)
a=feld(); lo,hi=a.min(0),a.max(0); H=hi[2]-lo[2]; print('ROH MIN',lo.round(4),'MAX',hi.round(4))
# Scheitel: Hoehenkarte von oben im Streifen um die Kopfmitte, morphologisch geoeffnet (entfernt duenne Teile wie die Ahoge-Locke)
c=0.0025*H; k=4
m=(np.abs(a[:,0]-KX*H)<BAND*H)&(a[:,2]>hi[2]-0.15*H)
p=a[m]; ix=((p[:,0]-p[:,0].min())/c).astype(int); iy=((p[:,1]-p[:,1].min())/c).astype(int)
hm=np.full((ix.max()+1,iy.max()+1),-np.inf); np.maximum.at(hm,(ix,iy),p[:,2])
from numpy.lib.stride_tricks import sliding_window_view as swv
def filt(h,f): q=np.pad(h,k,constant_values=-np.inf); return f(swv(q,(2*k+1,2*k+1)),axis=(2,3))
geo=filt(filt(hm,np.min),np.max)
roh_top=hm.max(); kopf=geo.max(); print('SCHEITEL roh',round(kopf,4),'hoechster Punkt im Streifen',round(roh_top,4),'gesamt',round(hi[2],4))
s=SCHEITEL/(kopf-lo[2])
me.transform(Matrix.Scale(s,4)@Matrix.Translation((0,0,-lo[2])))
print('SKALIERUNG',round(s,5),'GESAMTHOEHE',round(H*s,4))
o.name=me.name='Frost'
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=1e-6)
bpy.ops.mesh.dissolve_degenerate(threshold=1e-7)
bpy.ops.mesh.delete_loose()
bpy.ops.object.mode_set(mode='OBJECT')
me=o.data; print('SAUBER V',len(me.vertices),'F',len(me.polygons))
def inseln(me):
    nv=len(me.vertices); E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2); lab=np.arange(nv)
    while True:
        a0=lab[E[:,0]]; a1=lab[E[:,1]]; mm=np.minimum(a0,a1); new=lab.copy(); np.minimum.at(new,a0,mm); np.minimum.at(new,a1,mm)
        while True:
            nn=new[new]
            if (nn==new).all(): break
            new=nn
        if (new==lab).all(): return lab
        lab=new
co=feld(); lab=inseln(me); u,inv,cnt=np.unique(lab,return_inverse=True,return_counts=True); print('INSELN',len(u))
haupt=np.argmax(cnt); koerper={haupt}; rest=set(range(len(u)))-koerper
kd=kdtree.KDTree(len(co))
for i,v in enumerate(co): kd.insert(v,i)
kd.balance()
# Nachbarschaft der Inseln: welche Inseln liegen naeher als NAH beieinander
nb={i:set() for i in range(len(u))}; dmin={}
for i in rest:
    for vi in np.where(inv==i)[0]:
        for (_,j,d) in kd.find_range(co[vi],NAH):
            if inv[j]!=i: nb[i].add(inv[j]); nb[inv[j]].add(i)
st=[haupt]
while st:
    i=st.pop()
    for j in nb[i]:
        if j not in koerper: koerper.add(j); st.append(j)
lose=sorted(set(range(len(u)))-koerper,key=lambda i:-cnt[i])
for i in sorted(koerper-{haupt},key=lambda i:-cnt[i])[:30]: g=co[inv==i]; print('  ANGEWACHSEN',cnt[i],g.min(0).round(3),g.max(0).round(3))
for i in lose[:60]: g=co[inv==i]; print('  LOSE',cnt[i],g.min(0).round(3),g.max(0).round(3))
print('LOSE INSELN',len(lose),'PUNKTE',int(sum(cnt[i] for i in lose)))
def reduzieren(ob,ratio):
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=ob; ob.select_set(True)
    m=ob.modifiers.new('d','DECIMATE'); m.ratio=min(1,ratio); bpy.ops.object.modifier_apply(modifier='d')
    try: bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except Exception as e: print('Normalen',e)
    bpy.ops.object.shade_smooth()
lo_ob=None
if lose:
    sel=np.isin(inv,lose); me.vertices.foreach_set('select',sel)
    ev=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',ev); me.edges.foreach_set('select',sel[ev.reshape(-1,2)[:,0]])
    pv=np.empty(len(me.polygons),np.int64); me.polygons.foreach_get('loop_start',pv); lv=np.empty(len(me.loops),np.int64); me.loops.foreach_get('vertex_index',lv)
    me.polygons.foreach_set('select',sel[lv[pv]]); me.update()
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    lo_ob=[x for x in sc.objects if x.type=='MESH' and x is not o][0]; lo_ob.name=lo_ob.data.name='Lose'
ratio=DREIECKE/len(o.data.polygons)
reduzieren(o,ratio)
if lo_ob: reduzieren(lo_ob,ratio)
me=o.data; bm=bmesh.new(); bm.from_mesh(me)
offen=sum(1 for e in bm.edges if len(e.link_faces)==1); mehr=sum(1 for e in bm.edges if len(e.link_faces)>2); bm.free()
co=feld(me); print('FERTIG Frost V',len(me.vertices),'F',len(me.polygons),'offene Kanten',offen,'mehrfach',mehr,'Inseln',len(np.unique(inseln(me))))
print('MIN',co.min(0).round(4),'MAX',co.max(0).round(4))
if lo_ob: print('FERTIG Lose V',len(lo_ob.data.vertices),'F',len(lo_ob.data.polygons))
# Kennwerte fuer die naechsten Schritte: Fuesse und Becken
f=co[co[:,2]<.03]; print('FUESSE Mitte',f.mean(0).round(3),'min',f.min(0).round(3),'max',f.max(0).round(3))
bk=co[(co[:,2]>.92)&(co[:,2]<1.0)&(np.abs(co[:,0])<.2)]; print('BECKEN-SCHICHT Mitte',bk.mean(0).round(3),'min',bk.min(0).round(3),'max',bk.max(0).round(3))
bpy.ops.file.pack_all()
ziel=os.path.join(WORK,'frost_basis.blend')
bpy.ops.wm.save_as_mainfile(filepath=ziel+'.neu.blend',compress=True)
os.replace(ziel+'.neu.blend',ziel); print('GESPEICHERT',ziel)