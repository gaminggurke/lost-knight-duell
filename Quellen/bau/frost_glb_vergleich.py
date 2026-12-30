# Frostschuetzin: Posen der Quelle (work/frost/frost_unterleib.blend) gegen den glb-Rueckimport (frost_glb_import.py) vergleichen.
# Je Netz die Punktlagen nach der Verformung; glb-Punkte (an UV-Naehten verdoppelt) werden ueber die Ruhelage dem naechsten Quellpunkt zugeordnet.
# Aufruf: blender -b -Y --python frost_glb_vergleich.py -- <quelle.blend> <rueckimport.blend>
import bpy, sys, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; Q,G=A_[:2]
POSEN=['idle:60','walk:30','run:20','spannen_mitte:72','fly:30','dash_salto:30','death:150','hit:30','attack1:50','block:100','fluegel:120','ult:1','ult:300','ult:600','ult_bogen:500']
NETZE=['Frost','AermelL','AermelR','HandR','ZugR','Bogen','Sehne','Pfeil','UltKoerper','UltRest']
def welt(o,P): M=np.array(o.matrix_world); return (M[:3,:3]@P.T).T+M[:3,3]
def ruhe():
    out={}
    for nm in NETZE:
        o=bpy.data.objects[nm]; P=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',P); out[nm]=welt(o,P.reshape(-1,3))
    return out
def lage(posen,versatz=0,netze=NETZE):
    sc=bpy.context.scene; ar=bpy.data.objects['Skelett']; ad=ar.animation_data_create()
    for t in ad.nla_tracks: t.mute=True
    out={}
    for ps in posen:
        n,f=ps.split(':'); act=bpy.data.actions[n]; ad.action=act
        if hasattr(ad,'action_slot') and ad.action_slot is None and len(getattr(act,'slots',[])): ad.action_slot=act.slots[0]
        sc.frame_set(int(f)+versatz); dg=bpy.context.evaluated_depsgraph_get()
        for nm in netze:
            o=bpy.data.objects[nm]; e=o.evaluated_get(dg); me=e.to_mesh(); P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P)
            out[(ps,nm)]=welt(o,P.reshape(-1,3)); e.to_mesh_clear()
    return out
bpy.ops.wm.open_mainfile(filepath=Q); bpy.context.scene.render.fps=120
RQ=ruhe(); LQ=lage(POSEN)
ein_q={nm:max((len([e for e in v.groups if e.weight>1e-4]) for v in bpy.data.objects[nm].data.vertices),default=0) for nm in NETZE}
print('VGL Quelle geladen, Einfluesse je Punkt max',ein_q)
bpy.ops.wm.open_mainfile(filepath=G); bpy.context.scene.render.fps=120
RG=ruhe(); ZU={}; KAND={}
for nm in NETZE:
    kd=KDTree(len(RQ[nm]))
    for i,c in enumerate(RQ[nm]): kd.insert(Vector(c),i)
    kd.balance(); m=[kd.find(Vector(c)) for c in RG[nm]]; ZU[nm]=np.array([x[1] for x in m]); d=np.array([x[2] for x in m])
    # Punkte, die in der Ruhelage genau aufeinander liegen (Deckel, Naehte zwischen Teilen), sind nicht eindeutig: alle Kandidaten merken
    KAND[nm]={j:[x[1] for x in kd.find_range(Vector(RG[nm][j]),1e-6)] for j in range(len(RG[nm]))}
    KAND[nm]={j:c for j,c in KAND[nm].items() if len(c)>1}
    print('VGL',nm,'mehrdeutige Punkte (gleiche Ruhelage)',len(KAND[nm]))
    print('VGL Zuordnung',nm,'glb',len(RG[nm]),'Quelle',len(RQ[nm]),'Ruhelage max mm',round(float(d.max())*1000,3))
# Bildversatz beim Import pruefen (Zeit 0 -> Bild 0 oder 1)
best=None
for vs in (-1,0,1):
    L_=lage(['walk:30','ult:300'],vs,['UltKoerper']); e=np.mean([np.linalg.norm(L_[(p,'UltKoerper')]-LQ[(p,'UltKoerper')][ZU['UltKoerper']],axis=1).mean() for p in ('walk:30','ult:300')])
    print('VGL Versatz',vs,'UltKoerper mittel mm',round(float(e)*1000,3))
    if best is None or e<best[1]: best=(vs,e)
LG=lage(POSEN,best[0])
print('VGL Bildversatz glb',best[0])
ges={}
for nm in NETZE:
    mi=[]; mx=[]; p99=[]
    for ps in POSEN:
        d=np.linalg.norm(LG[(ps,nm)]-LQ[(ps,nm)][ZU[nm]],axis=1)
        for j,c in KAND[nm].items():
            if d[j]>1e-4: d[j]=min(np.linalg.norm(LQ[(ps,nm)][c]-LG[(ps,nm)][j],axis=1))
        mi.append(d.mean()); mx.append(d.max()); p99.append(np.percentile(d,99))
    j=int(np.argmax(mx)); ges[nm]=(max(mi),max(p99),max(mx),POSEN[j])
    print('VGL %-11s mittel max %.3f mm | 99%% max %.2f mm | groesster Punkt %.2f mm (%s)'%(nm,max(mi)*1000,max(p99)*1000,max(mx)*1000,POSEN[j]))
