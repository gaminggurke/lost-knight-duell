# Frostschuetzin, Ult: Koerper aus MakeHuman (CC0) an ihr Skelett angepasst, nur Haut (zweiter Skin wie bei den Schwertkaempferinnen: kein Top, keine Hose, kein Knopf).
# Vorlage flamme_ult.py (Endfassung OHNE_STOFF); der Stoffbau entfaellt hier ganz. Aufruf: blender -b -Y --python frost_ult.py -- <work/frost> [messen]
# Schreibt work/frost/frost_ult.blend mit UltKoerper (nur Haut_Ult, Vertexfarbe Farbe = Hautschattierung wie haut_schatten.py) und
# UltRest (Kopf ohne Rollkragen, Haare, linke Faust mit Handschuh, Schuhe). Brustwarzen/Scham/Pofalte kommen spaeter (frost_unterleib.py, nach frost_wippe.py).
import bpy, bmesh, json, math, sys, os, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0].rstrip('/')+'/'; MESSEN='messen' in A_; T=os.path.dirname(os.path.abspath(__file__))+'/'; M=T+'mh/'
sys.path.insert(0,T)
BRUST,PO=1.0,.75   # Form des Grundkoerpers; Groesse und Lage von Brust, Po und Hueften kommen danach von ihrer Anzugflaeche
bpy.ops.wm.open_mainfile(filepath=WORK+'frost_anim.blend'); sc=bpy.context.scene
o=bpy.data.objects['Frost']; ao=bpy.data.objects['Skelett']
co=[];F=[];g=''
for l in open(M+'base.obj'):
    p=l.split()
    if not p: continue
    if p[0]=='v': co.append([float(x) for x in p[1:4]])
    elif p[0]=='g': g=p[1]
    elif p[0]=='f' and g=='body': F.append([int(q.split('/')[0])-1 for q in p[1:]])
co=np.array(co)
def ziel(n,w):
    for l in open(M+n+'.target'):
        if l[0]=='#' or not l.strip(): continue
        i,x,y,z=l.split(); co[int(i)]+=w*np.array([float(x),float(y),float(z)])
ziel('caucasian-female-young',1); ziel('universal-female-young-maxmuscle-averageweight',.1); ziel('brust',BRUST); ziel('po',PO)
sk=json.load(open(M+'default.mhskel')); WR=json.load(open(M+'default_weights.mhw'))['weights']
conv=lambda a: np.stack([a[...,0],-a[...,2],a[...,1]],-1)*.1
J0={k:conv(co[v].mean(0)) for k,v in sk['joints'].items()}; co=conv(co)
used=sorted({v for f in F for v in f}); z0=co[used][:,2].min(); sca=1.72/(co[used][:,2].max()-z0)
fx=lambda a:(a-[0,0,z0])*sca
co=fx(co)
H={b:fx(J0[d['head']]) for b,d in sk['bones'].items()}
def zuo(b):
    s=b[-1] if b[-2:] in('.L','.R') else ''; r=b[:-2] if s else b
    for p,n in (('root','hips'),('pelvis','hips'),('spine05','spine'),('spine04','spine'),('spine','chest'),('breast','chest'),('neck','neck')):
        if r.startswith(p): return n
    for p,n in (('clavicle','clav'),('shoulder','clav'),('upperarm','upperarm'),('lowerarm','forearm'),('wrist','hand'),('metacarpal','hand'),('finger','hand'),('upperleg','thigh'),('lowerleg','shin'),('foot','foot'),('toe','foot')):
        if r.startswith(p): return n+s
    return 'head'
NA=['hips','spine','chest','neck','head']+[p+s for s in 'RL' for p in('clav','upperarm','forearm','hand','thigh','shin','foot')]
W=np.zeros((len(co),len(NA)))
for b,l in WR.items():
    if b in sk['bones']:
        for i,w in l: W[i,NA.index(zuo(b))]+=w
W/=np.maximum(W.sum(1,keepdims=True),1e-6)
J={}
for s in 'RL': J.update({'sh'+s:H['upperarm01.'+s],'el'+s:H['lowerarm01.'+s],'wr'+s:H['wrist.'+s],'hip'+s:H['upperleg01.'+s],'kn'+s:H['lowerleg01.'+s],'an'+s:H['foot.'+s]})
dom=W.argmax(1); weg={NA.index(n) for n in ('head','handR','handL','footR','footL')}
F=[f for f in F if not all(dom[i] in weg for i in f)]
ids=sorted({v for f in F for v in f}); ix={v:i for i,v in enumerate(ids)}
me=bpy.data.meshes.new('Koerper'); me.from_pydata([tuple(co[i]) for i in ids],[],[[ix[v] for v in f] for f in F]); k=bpy.data.objects.new('Koerper',me); sc.collection.objects.link(k)
vg=[k.vertex_groups.new(name=n) for n in NA]
for a,i in enumerate(ids):
    for j in np.nonzero(W[i]>.003)[0]: vg[j].add([a],float(W[i,j]),'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=k; k.select_set(True)
m=k.modifiers.new('s','SUBSURF'); m.levels=2; bpy.ops.object.modifier_apply(modifier='s')
P=np.array([v.co[:] for v in me.vertices]); print('ULT Koerper',len(P))
hz=(J['hipR'][2]+J['hipL'][2])/2; sz=(J['shR'][2]+J['shL'][2])/2
nb=[[] for _ in me.vertices]
for e in me.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
def taubin(re,w_,runden):
    for _ in range(runden):
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(w_*.5)[:,None]
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(w_*-.53)[:,None]
def ss_(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
for sg in (-1,1):
    # Brust rund und glatt (die Warzen der Grundhaut verschwinden; kleine neue setzt frost_unterleib.py)
    w_=ss_(.035,.060,P[:,0]*sg)*(1-ss_(.155,.175,P[:,0]*sg))*ss_(1.080,1.105,P[:,2])*(1-ss_(1.250,1.275,P[:,2]))*(1-ss_(-.075,-.045,P[:,1]))
    re=np.nonzero(w_>0)[0]; ww=w_[re]
    for _ in range(70):
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(ww*.5)[:,None]
    taubin(re,ww,25)
for sg in (-1,1):
    cc=[i for i in range(len(P)) if .02<P[i,0]*sg<.14 and P[i,1]>0 and hz-.14<P[i,2]<hz+.06]; pc=P[max(cc,key=lambda i:P[i,1])].copy()
    d=np.linalg.norm(P-pc,axis=1); re=np.nonzero(d<.15)[0]; w_=np.clip((.15-d[re])/.065,0,1); w_=w_*w_*(3-2*w_)
    taubin(re,w_,25)
for v,p in zip(me.vertices,P): v.co=p
me.update()
def ss(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)
# ---- An das Skelett der Frostschuetzin anpassen
RB={b.name:np.array(b.head_local) for b in ao.data.bones}
hipM=(J['hipR']+J['hipL'])/2; shM=(J['shR']+J['shL'])/2
rh=(RB['thighR']+RB['thighL'])/2; rs=(RB['upperarmR']+RB['upperarmL'])/2; rc=(RB['spine']+RB['chest'])/2
# Verdrehung der Ruhelage am Netz gemessen (wie frost_anim.py): Becken 15, Brust 12 Grad (linke Seite hinten); die Gelenkpunkte allein ergaeben 21/4 Grad
y0=math.radians(15.0); y1=math.radians(12.0)
mz=(hipM[2]+shM[2])/2+.02; KZ=[hipM[2],mz,shM[2],H['neck01'][2],H['head'][2]]; RZ=[rh[2],rc[2]+.02,rs[2],RB['neck'][2]+.005,RB['head'][2]]
ymh=lambda z:(lambda q:(q[:,1].min()+q[:,1].max())/2)(P[(abs(P[:,2]-z)<.015)&(abs(P[:,0])<.05)])
CY=[hipM[1],ymh(mz),shM[1],H['neck01'][1],H['head'][1]]; CX=[rh[0],rc[0],rs[0],RB['neck'][0],RB['head'][0]]; CR=[rh[1],rc[1],rs[1],RB['neck'][1],RB['head'][1]]; YA=[y0,(y0+y1)/2,y1,y1*.7,0]
def kurve(z,K,V):
    K=np.asarray(K,float); V=np.asarray(V,float); n=len(K); h=np.diff(K); d=np.diff(V)/h
    m=np.zeros(n); m[0]=d[0]; m[-1]=d[-1]
    for i in range(1,n-1):
        if d[i-1]*d[i]>0:
            w1=2*h[i]+h[i-1]; w2=h[i]+2*h[i-1]; m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    if z<=K[0]: return float(V[0])
    if z>=K[-1]: return float(V[-1])
    j=int(np.searchsorted(K,z)-1); t=(z-K[j])/h[j]; t2=t*t; t3=t2*t
    return float((2*t3-3*t2+1)*V[j]+(t3-2*t2+t)*h[j]*m[j]+(-2*t3+3*t2)*V[j+1]+(t3-t2)*h[j]*m[j+1])
ex=kurve
# Grundprofil aus der Messung (frost_ult.py messen): Hueften ~1,2-fach, Taille schmaler und weiter vorn (ihr Ruecken liegt an der Taille ~9 cm vor dem des
# MH-Koerpers), danach zieht der Block "Auf ihre Form ziehen" jeden Punkt auf ihre Anzugflaeche
_SZ=[.85,.95,1.04,1.10,1.16,1.22,1.30,1.47]; _SV=[1.18,1.19,1.18,1.13,1.0,.93,.95,.95]
_TZ=[1.04,1.12,1.19,1.26,1.32]; _TV=[1.0,.95,.88,.95,1.0]
_VZ=[1.04,1.10,1.16,1.22,1.28,1.36]; _VV=[0,-.005,-.035,-.05,-.03,0]
KN=np.round(np.arange(.84,1.50,.03),3)  # gemeinsame Stuetzstellen; Stufe 2 korrigiert sie aus den gemessenen Abstaenden
SZ=list(KN); SV=list(np.interp(KN,_SZ,_SV)); TZ=list(KN); TV=list(np.interp(KN,_TZ,_TV)); VZ=list(KN); VV=list(np.interp(KN,_VZ,_VV))
QB=[1.0,1.0,1.0]
def rumpf(p):
    z=p[2]; zr=RZ[0]+(z-KZ[0]) if z<KZ[0] else (RZ[-1]+z-KZ[-1] if z>KZ[-1] else ex(z,KZ,RZ)); a=ex(z,KZ,YA); s=ex(zr,SZ,SV); x=p[0]*s; y=(p[1]-ex(z,KZ,CY))*ex(zr,TZ,TV)+ex(zr,VZ,VV)
    return np.array([ex(z,KZ,CX)+x*math.cos(a)-y*math.sin(a),ex(z,KZ,CR)+x*math.sin(a)+y*math.cos(a),zr])
def glied(a,b,ra,rb,yw,quer=1.0):
    d=Vector(b-a); r=Vector(rb-ra); Y=np.array(Matrix.Rotation(yw,3,'Z')); d1=Vector(Y@np.array(d)); R=np.array(d1.rotation_difference(r).to_matrix())@Y; u=np.array(d.normalized()); l=r.length/d.length
    def f(p): q=p-a; t=q@u; return ra+R@((q-u*t)*(quer(t/d.length) if callable(quer) else quer)+u*t*l)
    return f
TF={n:rumpf for n in('hips','spine','chest','neck','head','clavR','clavL')}
for s in 'RL':
    ein_=(rs-RB['upperarm'+s]); ein_=ein_/np.linalg.norm(ein_)*.020; TF['upperarm'+s]=glied(J['sh'+s],J['el'+s],RB['upperarm'+s]+ein_,RB['forearm'+s],y1,.84); TF['forearm'+s]=TF['hand'+s]=glied(J['el'+s],J['wr'+s],RB['forearm'+s],RB['hand'+s],y1,.92)
    TF['thigh'+s]=glied(J['hip'+s],J['kn'+s],RB['thigh'+s],RB['shin'+s],y0,lambda t:float(np.interp(t,[0,.5,1],QB))); TF['shin'+s]=TF['foot'+s]=glied(J['kn'+s],J['an'+s],RB['shin'+s],RB['foot'+s],y0,.9)
gn=[g_.name for g_ in k.vertex_groups]; P_MH=np.array([v.co[:] for v in me.vertices]); GW_=[[(gn[e.group],e.weight) for e in v.groups] for v in me.vertices]
def abbilden():
    out=np.empty_like(P_MH)
    for i,p in enumerate(P_MH):
        s_=np.zeros(3); w=0
        for g_,we in GW_[i]: s_+=we*TF[g_](p); w+=we
        out[i]=s_/max(w,1e-6)
    me.vertices.foreach_set('co',out.ravel()); me.update()
abbilden()
mo=k.modifiers.new('a','ARMATURE'); mo.object=ao; k.parent=ao
for p_ in me.polygons: p_.use_smooth=True
me.update()
# ---- Auf ihre Form ziehen: Anzug und Struempfe liegen eng an, ihre Oberflaeche ist also ihre Koerperform (Brust, Taille, Hueften, Po, Schenkel).
# Ziel sind nur zuverlaessige Flaechen: Rumpf, Beine, Schultern; keine Deckel (Flaechen mit einem einzigen UV), kein Silberschmuck, keine Haare oder Tuecher.
# Je Punkt des MH-Koerpers der Abstand entlang seiner Normale (Strahl nach aussen und innen); unbekannte Stellen (Achseln, Deckel, Pofalte, Schritt) werden
# aus den Nachbarn gefuellt, danach geglaettet (Naehte und Falten des Anzugs werden nicht abgeformt). Hals, Arme und Knoechel bleiben MH.
import colorsys
from frost_masse import K as KL
RIG=np.load(WORK+'rig.npz'); VL=RIG['vl']; COLR=RIG['colr']; assert len(VL)==len(o.data.vertices)
om=o.data; VP=np.empty(len(om.vertices)*3); om.vertices.foreach_get('co',VP); VP=VP.reshape(-1,3)
om.calc_loop_triangles(); NT_=len(om.loop_triangles); TRI=np.empty(NT_*3,np.int64); om.loop_triangles.foreach_get('vertices',TRI); TRI=TRI.reshape(-1,3)
TPOL=np.empty(NT_,np.int64); om.loop_triangles.foreach_get('polygon_index',TPOL)
ps_=np.empty(len(om.polygons),np.int64); om.polygons.foreach_get('loop_start',ps_); pt_=np.empty(len(om.polygons),np.int64); om.polygons.foreach_get('loop_total',pt_)
UVo=np.empty(len(om.loops)*2); om.uv_layers[0].data.foreach_get('uv',UVo); UVo=UVo.reshape(-1,2)
deckel=np.array([np.ptp(UVo[a:a+b],0).max()<1e-9 for a,b in zip(ps_,pt_)])
HSV=np.array([colorsys.rgb_to_hsv(*c) for c in COLR]); schmuck_v=(HSV[:,1]<.15)&(HSV[:,2]>.5)&(HSV[:,0]>.45)&(HSV[:,0]<.75)
lab_t=VL[TRI]; zc=VP[TRI][:,:,2].mean(1)
nkb=np.array(ao.data.bones['neck'].head_local); rxy_t=np.hypot(VP[TRI][:,:,0].mean(1)-nkb[0],VP[TRI][:,:,1].mean(1)-nkb[1])
dunkel_v=COLR.max(1)<.42  # dunkles Armband (Rueschen) an den Oberarmen
gut_t=~deckel[TPOL]&~schmuck_v[TRI].any(1)
gut_t&=~(np.isin(lab_t,[KL['armR'],KL['armL']]).any(1)&dunkel_v[TRI].any(1))
gut_t&=~(np.isin(lab_t,[KL['beinR'],KL['beinL']]).any(1)&(zc>.78)&(zc<.98))  # Strumpfrand mit Schmuckband
gut_t&=~((zc>1.39)&(rxy_t<.13))  # Rollkragen und Hals
# Saum des Anzugs (Stufe zwischen Stoff und Haut, auch die Beinausschnitte): 2 Ringe um die Farbgrenze nicht abformen
haut_v=((HSV[:,0]<.14)|(HSV[:,0]>.92))&(HSV[:,1]>.06)&(HSV[:,2]>.5); anz_v=(HSV[:,0]*360>=190)&(HSV[:,0]*360<=260)&(HSV[:,1]>=.25)
Eo=np.empty(len(om.edges)*2,np.int64); om.edges.foreach_get('vertices',Eo); Eo=Eo.reshape(-1,2)
grenz=np.zeros(len(VP),bool); x_=(haut_v[Eo[:,0]]&anz_v[Eo[:,1]])|(anz_v[Eo[:,0]]&haut_v[Eo[:,1]]); grenz[Eo[x_].ravel()]=True
for _ in range(3): g2=grenz.copy(); g2[Eo[:,0]]|=grenz[Eo[:,1]]; g2[Eo[:,1]]|=grenz[Eo[:,0]]; grenz=g2
gut_t&=~grenz[TRI].any(1); print('ULT FORM Saumband Punkte',int(grenz.sum()))
# Ansatzstellen von Haaren, Tuechern, Kragen, alten Aermeln und Deckeln (Stufen im Netz): 3 Ringe darum nicht abformen
fremd=~np.isin(VL,[KL['rumpf'],KL['beinR'],KL['beinL'],KL['armR'],KL['armL']])|(RIG['alt']<0)
for _ in range(3): g2=fremd.copy(); g2[Eo[:,0]]|=fremd[Eo[:,1]]; g2[Eo[:,1]]|=fremd[Eo[:,0]]; fremd=g2
gut_t&=~fremd[TRI].any(1)
def tri_maske(labs,zmin=-1): return np.isin(lab_t,labs).all(1)&gut_t&(zc>zmin)
def bvh_aus(m): return BVHTree.FromPolygons([tuple(c) for c in VP],[tuple(t) for t in TRI[m]]),int(m.sum())
BV={'rumpf':bvh_aus(tri_maske([KL['rumpf'],KL['beinR'],KL['beinL'],KL['armR'],KL['armL']])&~(np.isin(lab_t,[KL['armR'],KL['armL']]).any(1)&(zc<1.28))),
    'R':bvh_aus(tri_maske([KL['beinR']])|(tri_maske([KL['rumpf']])&(zc<1.05))),'L':bvh_aus(tri_maske([KL['beinL']])|(tri_maske([KL['rumpf']])&(zc<1.05)))}
print('ULT FORM Zielflaechen',{a:b[1] for a,b in BV.items()},'Deckel',int(deckel.sum()))
def projektion():
    global nmittel,NV,PU,NU,NU_roh,gi_,WT,WLR,WA,E_,DEG,D,Dk,known,u_,f_,us_,rs2,eLs,eFs,BSP,falte,schritt,dekol,M0,eL0,eF0
    me.update(); NV=len(me.vertices); PU=np.empty(NV*3); me.vertices.foreach_get('co',PU); PU=PU.reshape(-1,3); NU=np.empty(NV*3); me.vertex_normals.foreach_get('vector',NU); NU=NU.reshape(-1,3)
    gi_={g_.name:g_.index for g_ in k.vertex_groups}
    NU_roh=NU.copy()
    def wsum(names):
        idx={gi_[n] for n in names if n in gi_}; return np.array([sum(e.weight for e in v.groups if e.group in idx) for v in me.vertices])
    WT=wsum(['hips','spine','chest','neck','clavR','clavL']); WLR={s:wsum(['thigh'+s,'shin'+s,'foot'+s]) for s in 'RL'}; WA=wsum(['upperarmR','upperarmL','forearmR','forearmL','handR','handL'])
    E_=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E_); E_=E_.reshape(-1,2); DEG=np.bincount(E_.ravel(),minlength=NV).astype(float)
    def nmittel(x):
        s=np.zeros_like(x); np.add.at(s,E_[:,0],x[E_[:,1]]); np.add.at(s,E_[:,1],x[E_[:,0]]); return s/np.maximum(DEG,1)[:,None] if x.ndim>1 else s/np.maximum(DEG,1)
    # weich gemittelte Normalen (wie daemon_unterleib.py): Strahlen und Verschiebung zeigen grossraeumig nach aussen,
    # im Dekollete also nach vorn statt aufeinander zu
    for _ in range(30): NU=nmittel(NU); NU/=np.maximum(np.linalg.norm(NU,axis=1,keepdims=True),1e-9)
    D=np.full(NV,np.nan); quelle=np.zeros(NV,int)
    for i in range(NV):
        z=PU[i,2]
        if z>1.47 or z<.15: continue
        if WA[i]>.5: continue
        if WT[i]>=max(WLR['R'][i],WLR['L'][i]): key='rumpf'
        else: key='R' if WLR['R'][i]>=WLR['L'][i] else 'L'
        bv=BV[key][0]; p=Vector(PU[i]); n=Vector(NU[i]); best=None
        for sg,mx in ((1,.09),(-1,.07)):
            h=bv.ray_cast(p+n*(sg*1e-4),n*sg,mx)
            if h[0] is not None and h[1].dot(n)>.3:
                d=sg*(h[3]+1e-4)
                if best is None or abs(d)<abs(best): best=d
        if best is not None: D[i]=best; quelle[i]=1
    # Pofalte und Schritt: MH-Form behalten (nur aus den Nachbarn gefuellt)
    tR,tL=RB['thighR'],RB['thighL']; M0=(tR[:2]+tL[:2])/2; eL0=np.array([math.cos(y0),math.sin(y0)]); eF0=np.array([math.sin(y0),-math.cos(y0)])
    u_=(PU[:,:2]-M0)@eL0; f_=(PU[:,:2]-M0)@eF0
    falte=(np.abs(u_)<.028)&(PU[:,2]>.78)&(PU[:,2]<1.06)&(f_<-.02)
    schritt=(np.abs(u_)<.035)&(PU[:,2]<.93)&(PU[:,2]>.72)
    # zwischen den Bruesten (der Anzug spannt dort quer): MH-Form
    rs2=(RB['upperarmR']+RB['upperarmL'])/2; eLs=np.array([math.cos(y1),math.sin(y1)]); us_=(PU[:,:2]-rs2[:2])@eLs
    dekol=(np.abs(us_)<.045)&(PU[:,2]>1.17)&(PU[:,2]<1.40)&((NU[:,:2]@np.array([math.sin(y1),-math.cos(y1)]))<.9)&(WT>.5)
    # Brustspitzen MH gegen Anzug (nur Ausgabe)
    eFs=np.array([math.sin(y1),-math.cos(y1)]); BSP={}
    for sg,nm in ((-1,'R'),(1,'L')):
        mb=(WT>.5)&(PU[:,2]>1.15)&(PU[:,2]<1.42)&(sg*us_>.03)&(sg*us_<.20); ib=np.nonzero(mb)[0]; BSP[nm]=PU[ib[np.argmax(PU[ib,:2]@eFs)]].copy()
        # ihre Brustspitze (Anzug) zum Vergleich
        mf=(VL==KL['rumpf'])&(VP[:,2]>1.15)&(VP[:,2]<1.42)&(sg*((VP[:,:2]-rs2[:2])@eLs)>.03)&(sg*((VP[:,:2]-rs2[:2])@eLs)<.20); jf=np.nonzero(mf)[0]; Sf=VP[jf[np.argmax(VP[jf,:2]@eFs)]]
        print('ULT BRUST',nm,'MH Spitze',BSP[nm].round(3).tolist(),'vorn',round(float((BSP[nm][:2]-rs2[:2])@eFs),3),'| Anzug',Sf.round(3).tolist(),'vorn',round(float((Sf[:2]-rs2[:2])@eFs),3))
    D[falte|schritt|dekol]=np.nan
    # Ausreisser (Strahl traf eine andere Flaeche): weit weg vom Median der Nachbarn -> unbekannt
    for _r in range(2):
        kn_=~np.isnan(D); Dz=np.where(kn_,D,0.0); s_n=np.zeros(NV); c_n=np.zeros(NV)
        for _ in range(3):
            s_n[:]=0; c_n[:]=0; np.add.at(s_n,E_[:,0],Dz[E_[:,1]]); np.add.at(s_n,E_[:,1],Dz[E_[:,0]]); np.add.at(c_n,E_[:,0],kn_[E_[:,1]]); np.add.at(c_n,E_[:,1],kn_[E_[:,0]])
            Dz=np.where(kn_,.5*Dz+.5*s_n/np.maximum(c_n,1),Dz)
        aus=kn_&(np.abs(D-Dz)>.012); D[aus]=np.nan; print('ULT FORM Ausreisser',int(aus.sum()))
    known=~np.isnan(D); print('ULT FORM Abstand gefunden',int(known.sum()),'von',NV,'mm 5/50/95',np.round(np.nanpercentile(D,[5,50,95])*1000,1).tolist(),'Falte',int(falte.sum()),'Schritt',int(schritt.sum()),'Dekollete',int(dekol.sum()))
    D0=np.where(known,D,0.0); Dk=D0.copy()
    for _ in range(400): Dk=np.where(known,D0,nmittel(Dk))
    for _ in range(40): Dk=.5*Dk+.5*nmittel(Dk)

def ssv(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
projektion()
# Stufe 2: Grobform je Hoehe aus den gemessenen Abstaenden (Mittel ueber Ruecken, Vorderseite, Seiten; ohne Brust, Pofalte, Schritt) in das Profil uebernehmen,
# neu abbilden und noch einmal messen. Danach sind die Restabstaende klein und die Uebergaenge zu Hals und Armen bleiben ohne Kanten.
def korrektur():
    bstat=np.zeros(NV,bool)
    for c_ in BSP.values(): bstat|=np.linalg.norm(PU-c_,axis=1)<.10
    ok=known&(WT>.6)&~bstat
    def ab(m,z):
        q=ok&m&(np.abs(PU[:,2]-z)<.02); return float(np.median(D[q])) if q.sum()>15 else 0.0
    nf=NU[:,:2]@eFs; nl=NU[:,:2]@eLs; dS=[]; dT=[]; dV=[]
    for i,z in enumerate(KN):
        a=ex(z,RZ,YA); eL_=np.array([math.cos(a),math.sin(a)]); eF_=np.array([math.sin(a),-math.cos(a)]); nf=NU[:,:2]@eF_; nl=NU[:,:2]@eL_
        Df=ab(nf>.6,z); Db=ab(nf<-.6,z); Dl=ab(nl>.7,z); Dr=ab(nl<-.7,z)
        c=np.array([ex(z,RZ,CX),ex(z,RZ,CR)]); q=(WT>.6)&(np.abs(PU[:,2]-z)<.01)
        if q.sum()<20: dS.append(1.0); dT.append(1.0); dV.append(0.0); continue
        uu=(PU[q,:2]-c)@eL_; vv=(PU[q,:2]-c)@(-eF_); hw=max((np.percentile(uu,98)-np.percentile(uu,2))/2,.05); dp=max(np.percentile(vv,98)-np.percentile(vv,2),.08)
        dS.append((hw+(Dl+Dr)/2)/hw); dT.append((dp+Df+Db)/dp); dV.append(-(Df-Db)/2)
    g=lambda x: np.convolve(np.r_[[x[0]]*2,x,[x[-1]]*2],np.ones(5)/5,'valid')
    return np.clip(g(np.array(dS)),.85,1.25),np.clip(g(np.array(dT)),.85,1.25),np.clip(g(np.array(dV)),-.05,.05)
# Brust anheben: ihre Brust sitzt ~4 cm hoeher, flacher und naeher zusammen als die MH-Brust. Entlang der Normalen allein laesst sich das nicht
# abformen (die Unterseite klappt ein), also vor der letzten Messung die Brust als Ganzes verschieben: Spitze MH -> Spitze Anzug
# (seitlich zu 70 %), weich auslaufend; die Breite des Auslaufs waechst mit der Strecke, damit nichts umklappt.
def brust_heben():
    me.update(); n_=len(me.vertices); Q=np.empty(n_*3); me.vertices.foreach_get('co',Q); Q=Q.reshape(-1,3)
    rs_=(RB['upperarmR']+RB['upperarmL'])/2; eL_=np.array([math.cos(y1),math.sin(y1)]); eF_=np.array([math.sin(y1),-math.cos(y1)])
    us=(Q[:,:2]-rs_[:2])@eL_; uv_=(VP[:,:2]-rs_[:2])@eL_; ws=ssv(.2,.5,WT); SCH=[]
    for sg,nm in ((-1,'R'),(1,'L')):
        mb=(WT>.5)&(Q[:,2]>1.15)&(Q[:,2]<1.42)&(sg*us>.03)&(sg*us<.20); ib=np.nonzero(mb)[0]; A=Q[ib[np.argmax(Q[ib,:2]@eF_)]].copy()
        mf=(VL==KL['rumpf'])&(VP[:,2]>1.15)&(VP[:,2]<1.42)&(sg*uv_>.03)&(sg*uv_<.20); jf=np.nonzero(mf)[0]; S=VP[jf[np.argmax(VP[jf,:2]@eF_)]]
        d=S-A; dl=float(d[:2]@eL_); dxy=d[:2]-dl*eL_+.7*dl*eL_; Dl=np.array([dxy[0],dxy[1],d[2]]); r1=.04+max(.12,2.4*float(np.linalg.norm(Dl)))
        SCH.append((A,Dl,r1)); print('ULT BRUST heben',nm,'um mm',np.round(Dl*1000).astype(int).tolist(),'Auslauf bis',round(r1,3))
    for A,Dl,r1 in SCH:
        w=(1-ssv(.04,r1,np.linalg.norm(Q-A,axis=1)))*ws; Q+=w[:,None]*Dl[None,:]
    me.vertices.foreach_set('co',Q.ravel()); me.update()
for stufe in range(2):
    kS,kT,kV=korrektur(); fade=np.clip((1.47-KN)/.08,0,1)
    SV=list(np.array(SV)*(1+(kS-1)*fade)); TV=list(np.array(TV)*(1+(kT-1)*fade)); VV=list(np.array(VV)+kV*fade)
    print('ULT FORM Stufe',stufe+2,'Breite',np.round(kS,2).tolist(),'Tiefe',np.round(kT,2).tolist(),'Mitte mm',np.round(kV*1000).astype(int).tolist())
    abbilden()
    if stufe==1: brust_heben()
    projektion()
print('ULT FORM Profil Breite',np.round(SV,3).tolist(),'Tiefe',np.round(TV,3).tolist(),'Mitte',np.round(VV,3).tolist())
wF=(1-ssv(1.34,1.48,PU[:,2]))*ssv(.17,.26,PU[:,2])*(1-ssv(.10,.60,WA))
for _ in range(12): wF=.5*wF+.5*nmittel(wF)
DV=NU*(np.clip(Dk,-.05,.09)*wF)[:,None]
# Sperre gegen Umklappen: Dreiecke, deren Normale sich durch die Verschiebung umdreht, bekommen samt 2 Ringen weniger Verschiebung (geglaettet)
me.calc_loop_triangles(); TK=np.empty(len(me.loop_triangles)*3,np.int64); me.loop_triangles.foreach_get('vertices',TK); TK=TK.reshape(-1,3)
def tnorm(X):
    n_=np.cross(X[TK[:,1]]-X[TK[:,0]],X[TK[:,2]]-X[TK[:,0]]); return n_/np.maximum(np.linalg.norm(n_,axis=1,keepdims=True),1e-12)
N0=tnorm(PU)
def gekippt(X): return (tnorm(X)*N0).sum(1)<.3
for rd_ in range(12):
    fl_=gekippt(PU+DV)
    if not fl_.any(): break
    mk=np.zeros(NV,bool); mk[TK[fl_].ravel()]=True
    for _ in range(2): m2=mk.copy(); m2[E_[:,0]]|=mk[E_[:,1]]; m2[E_[:,1]]|=mk[E_[:,0]]; mk=m2
    DV[mk]*=.7
    for _ in range(4): DV=np.where(mk[:,None],.5*DV+.5*nmittel(DV),DV)
    print('ULT FORM Umklappen Runde',rd_+1,'Dreiecke',int(fl_.sum()))
PU2=PU+DV
# Dekollete: keine Seite ueber die Mitte (die Innenseiten der Brueste liegen hoechstens aneinander)
bz_=(PU[:,2]>1.12)&(PU[:,2]<1.44)&(WT>.3)&(((PU[:,:2]-rs2[:2])@eFs)>.0); us2=(PU2[:,:2]-rs2[:2])@eLs; sg_=np.sign(us_)
zu=bz_&(sg_*us2<.002)&(np.abs(us_)<.08); kor=(.002*sg_-us2)*zu; PU2[:,0]+=kor*eLs[0]; PU2[:,1]+=kor*eLs[1]
print('ULT FORM Dekollete an der Mitte gehalten',int(zu.sum()))
# leicht glaetten, wo verschoben wurde (Taubin, erhaelt Volumen)
ww=np.clip(wF,0,1)
for _ in range(6):
    PU2+=(nmittel(PU2)-PU2)*(.5*ww)[:,None]; PU2+=(nmittel(PU2)-PU2)*(-.53*ww)[:,None]
# Brustspitzen glatt (kein Rest der MH-Warzen; kleine neue setzt frost_unterleib.py)
for c_ in BSP.values():
    cn=PU2[np.argmin(np.linalg.norm(PU-c_,axis=1))]; wb=(1-ssv(.025,.05,np.linalg.norm(PU2-cn,axis=1)))*(WT>.3)
    for _ in range(12): PU2+=(nmittel(PU2)-PU2)*(.5*wb)[:,None]; PU2+=(nmittel(PU2)-PU2)*(-.53*wb)[:,None]
print('ULT FORM gekippt am Ende',int(gekippt(PU2).sum()))
me.vertices.foreach_set('co',PU2.ravel()); me.update()
print('ULT FORM verschoben mm 5/50/95/max',np.round(np.percentile(np.abs(Dk*wF),[5,50,95,100])*1000,1).tolist())
if MESSEN:
    me2=me.copy(); me2.vertices.foreach_set('co',PU.ravel()); me2.update(); n0=np.empty(len(me2.polygons)*3); me2.polygons.foreach_get('normal',n0); n0=n0.reshape(-1,3)
    n1=np.empty(len(me.polygons)*3); me.polygons.foreach_get('normal',n1); n1=n1.reshape(-1,3); cfl=np.empty(len(me.polygons)*3); me.polygons.foreach_get('center',cfl); cfl=cfl.reshape(-1,3)
    fl=(n0*n1).sum(1)<.2; print('ULT FORM gekippte Flaechen',int(fl.sum()))
    for c_ in BSP.values():
        m_=fl&(np.linalg.norm(cfl-c_,axis=1)<.08); print('   nahe Brustspitze',c_.round(3).tolist(),int(m_.sum()),cfl[m_][:5].round(3).tolist())
    m_=fl&(cfl[:,2]>.3); print('   Lagen (z>0.3)',np.round(cfl[m_][::max(1,int(m_.sum())//12)],3).tolist())
    from frost_hilfe import zeichnen, ppm
    me.calc_loop_triangles(); nu=len(me.loop_triangles); TU=np.empty(nu*3,np.int64); me.loop_triangles.foreach_get('vertices',TU); TU=TU.reshape(-1,3)
    selF=np.isin(VL,[KL['rumpf'],KL['beinR'],KL['beinL'],KL['kopf']])[TRI].all(1)
    rows=[]
    for b_ in ((0,-1,0),(-1,0,0),(1,0,0),(0,1,0)):
        a1=zeichnen(VP,TRI[selF],b_,mitte=(0,-.1,1.0),groesse=1.3,res=(450,650),vfarbe=COLR)
        a2=zeichnen(PU2,TU,b_,mitte=(0,-.1,1.0),groesse=1.3,res=(450,650),vfarbe=np.tile([.9,.5,.4],(len(PU2),1)))
        rows.append(np.concatenate([a1,a2,(a1*.5+a2*.5)],0))
    ppm('/tmp/opencode/frost/m/ult_vergleich.ppm',np.concatenate(rows,1))
    bs_=list(BSP.values()); nah=[zeichnen(PU2,TU,b_,mitte=m_,groesse=g_,res=(500,500),vfarbe=np.tile([.9,.5,.4],(len(PU2),1))) for b_,m_,g_ in (((0,-1,0),(0,-.2,1.28),.42),((0,-.3,-1),(0,-.2,1.28),.42),((0,-1,0),tuple(bs_[0]),.12),((-.5,-.6,.6),tuple(bs_[0]),.12))]
    ppm('/tmp/opencode/frost/m/ult_nah.ppm',np.concatenate(nah,1)); print('ULT Messbild geschrieben')
    raise SystemExit
# ---- Von ihr bleiben Kopf (ohne Rollkragen), Haare, linke Faust (Handschuh, haelt den Bogen) und die Schuhe.
# HandR/ZugR (rechte Hand), Bogen, Sehne und Pfeil sind eigene Objekte und bleiben ohnehin sichtbar; Aermel (AermelR/L) gehen mit dem Koerper (huelle).
im=[i for i in bpy.data.images if i.name.startswith('Frost_Farbe')][0]; bw,bh=im.size; px=np.empty(bw*bh*4,np.float32); im.pixels.foreach_get(px); px=px.reshape(bh,bw,4); ul=om.uv_layers[0].data
nk_=ao.data.bones['neck'].head_local; rxy=np.linalg.norm(VP[:,:2]-np.array([nk_.x,nk_.y]),axis=1)
anzug=(HSV[:,0]*360>=195)&(HSV[:,0]*360<=255)&(HSV[:,1]>=.30)&(HSV[:,2]<=.65)
halt=np.isin(VL,[KL['kopf'],KL['haare'],KL['handL']])
# Halsachse (Kopf der Knochen neck -> head) fuer Rollkragen und Halsnaht
ha_=np.array(ao.data.bones['neck'].head_local); hb_=np.array(ao.data.bones['head'].head_local); hu_=(hb_-ha_)/np.linalg.norm(hb_-ha_)
he1=np.array([1.0,0,0])-hu_*hu_[0]; he1/=np.linalg.norm(he1); he2=np.cross(hu_,he1)
def zyl(X):
    q=X-ha_; hh=q@hu_; q2=q-np.outer(hh,hu_); return hh,np.linalg.norm(q2,axis=1),np.arctan2(q2@he2,q2@he1)
hV,rV,_=zyl(VP); haut_k=(COLR[:,0]>.55)&(COLR[:,0]-COLR[:,2]>.04)&(HSV[:,2]>.55)
# Rollkragen: blau, dazu sein oberer Rand (fast schwarz, kaum gesaettigt) und alles Nicht-Haut eng um den Hals unter dem Kinn
kragen=(VL==KL['kopf'])&((VP[:,2]<1.47)|((VP[:,2]<1.56)&anzug)|((hV<.125)&(rV<.075)&~haut_k)|((hV<.125)&(rV<.09)&(HSV[:,2]<.40)))
kragen|=(VL==KL['haare'])&(VP[:,2]<1.53)&(rxy<.12)&anzug
halt&=~kragen; print('ULT Rollkragen weg',int(kragen.sum()))
E2=np.empty(len(om.edges)*2,np.int64); om.edges.foreach_get('vertices',E2); E2=E2.reshape(-1,2)
FUSS_Z=.20; m_=np.isin(VL,[KL['beinR'],KL['beinL']])&(VP[:,2]<FUSS_Z+.03); halt|=m_; print('ULT Schuhe',int(m_.sum()))
bm=bmesh.new(); bm.from_mesh(om); bm.verts.ensure_lookup_table(); lay=bm.verts.layers.int.new('etikett')
for v,l_ in zip(bm.verts,VL): v[lay]=int(l_)
bmesh.ops.delete(bm,geom=[v for v,h_ in zip(bm.verts,halt) if not h_],context='VERTS')
bein={KL['beinR'],KL['beinL']}
ff=[f_ for f_ in bm.faces if all(v[lay] in bein for v in f_.verts)]; ge=set(ff)
for f_ in ff: ge.update(f_.edges); ge.update(f_.verts)
bmesh.ops.bisect_plane(bm,geom=list(ge),plane_co=(0,0,FUSS_Z),plane_no=(0,0,1),clear_outer=True)
lose=[v for v in bm.verts if v[lay] in bein and v.co.z>FUSS_Z+1e-5]; bmesh.ops.delete(bm,geom=lose,context='VERTS'); print('ULT Schuhrand glatt, lose weg',len(lose))
lk=[e for e in bm.edges if not e.link_faces]; bmesh.ops.delete(bm,geom=lk,context='EDGES'); lv=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=lv,context='VERTS')
# Teile nur ueber Flaechen verbunden zaehlen
da=set(); weg=[]
for v in bm.verts:
    if v in da: continue
    st=[v]; da.add(v); gr=[]
    while st:
        a=st.pop(); gr.append(a)
        for e in a.link_edges:
            b=e.other_vert(a)
            if b not in da: da.add(b); st.append(b)
    if len(gr)<100: weg+=gr
bmesh.ops.delete(bm,geom=weg,context='VERTS')
ET_REST=np.array([v[lay] for v in bm.verts]); bm.verts.layers.int.remove(lay); r_=om.copy(); r_.name='Frost_Rest'; bm.to_mesh(r_); bm.free()
rest=o.copy(); rest.data=r_; rest.name='UltRest'; sc.collection.objects.link(rest); print('ULT Rest',len(r_.vertices),'kleine Teile weg',len(weg))
# ---- Hals nach oben verlaengern: der MH-Hals endet (ohne MH-Kopf) mit zackigem Rand knapp ueber dem Halsansatz; zwischen ihm und ihrem Kinn
# saehe man sonst ins dunkle Haar hinter dem Hals. Den Hals sauber quer zur Halsachse abschneiden und als Rohr 10 cm in ihren Kopf hinein verlaengern
# (oben enger werdend, damit der obere Rand im Kopf und unter dem Haar verschwindet).
bmk=bmesh.new(); bmk.from_mesh(me); bmk.verts.ensure_lookup_table()
def zyl1(c):
    q=np.array(c)-ha_; hh=float(q@hu_); return hh,float(np.linalg.norm(q-hh*hu_))
hr_=[zyl1(v.co) for v in bmk.verts]
oben=[hr_[v.index][0] for v in bmk.verts if v.is_boundary and hr_[v.index][1]<.10 and hr_[v.index][0]>-.05]
H_CUT=float(np.percentile(oben,2))-.004; print('ULT HALS MH-Rand oben h min/median/max',round(min(oben),3),round(float(np.median(oben)),3),round(max(oben),3),'Schnitt bei h',round(H_CUT,3),'z',round(float((ha_+hu_*H_CUT)[2]),3))
ff=[f_ for f_ in bmk.faces if all(hr_[v.index][1]<.10 and hr_[v.index][0]>H_CUT-.04 for v in f_.verts)]; ge=set(ff)
for f_ in ff: ge.update(f_.edges); ge.update(f_.verts)
bmesh.ops.bisect_plane(bmk,geom=list(ge),plane_co=tuple(ha_+hu_*H_CUT),plane_no=tuple(hu_),clear_outer=True)
lose=[v for v in bmk.verts if zyl1(v.co)[1]<.10 and zyl1(v.co)[0]>H_CUT+1e-5]; bmesh.ops.delete(bmk,geom=lose,context='VERTS')
ring=[e for e in bmk.edges if e.is_boundary and all(abs(zyl1(v.co)[0]-H_CUT)<1e-4 and zyl1(v.co)[1]<.10 for v in e.verts)]
print('ULT HALS Schnittring Kanten',len(ring),'lose weg',len(lose))
neu_f=[]
for st_ in range(9):
    r_=bmesh.ops.extrude_edge_only(bmk,edges=ring); nv=[x for x in r_['geom'] if isinstance(x,bmesh.types.BMVert)]; ns=set(nv)
    for v in nv:
        q=np.array(v.co)-ha_; hh=float(q@hu_); q2=q-hh*hu_; v.co=Vector(ha_+(hh+.011)*hu_+q2*(.99 if st_<4 else .95))
    ring=[x for x in r_['geom'] if isinstance(x,bmesh.types.BMEdge) and all(w_ in ns for w_ in x.verts)]
    neu_f+=[x for x in r_['geom'] if isinstance(x,bmesh.types.BMFace)]
for f_ in neu_f: f_.smooth=True
bmk.normal_update(); alt_n=[f_ for f_ in bmk.faces if f_ not in set(neu_f)]
# Wicklung pruefen: die neuen Flaechen sollen nach aussen zeigen (weg von der Halsachse)
aussen=sum(1 for f_ in neu_f if (np.array(f_.normal)@(lambda q:q-(q@hu_)*hu_)(np.array(f_.calc_center_median())-ha_))>0)
if aussen<len(neu_f)/2: bmesh.ops.reverse_faces(bmk,faces=neu_f); print('ULT HALS Rohr umgedreht')
bmk.to_mesh(me); bmk.free(); me.update(); print('ULT HALS Rohr Flaechen',len(neu_f),'nach aussen',aussen,'Punkte jetzt',len(me.vertices))
# ---- Hautfarbe aus ihrem Gesicht
lin=lambda c:tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)+(1,)
fa=[]; alle_=[]
for p_ in om.polygons:
    c=p_.center
    if 1.53<c.z<1.68 and c.y<-.10 and abs(c.x+.013)<.07:
        u=ul[p_.loop_start].uv; q=px[int(u.y%1*bh)%bh,int(u.x%1*bw)%bw,:3]; alle_.append(q)
        if q[0]>.75 and .10<q[0]-q[2]<.40 and q[1]-q[2]<.16: fa.append(q)
fa=fa if len(fa)>30 else sorted(alle_,key=lambda q:-q.sum())[:max(10,len(alle_)//4)]
HAUT=tuple(float(x) for x in np.median(fa,0)); print('ULT Haut',len(fa),[round(x,3) for x in HAUT])
mh_=bpy.data.materials.new('Haut_Ult'); mh_.use_nodes=True; b_=mh_.node_tree.nodes['Principled BSDF']; b_.inputs['Base Color'].default_value=lin(HAUT); b_.inputs['Roughness'].default_value=.55; mh_.diffuse_color=lin(HAUT)
me.materials.clear(); me.materials.append(mh_)
for p_ in me.polygons: p_.material_index=0
k.name='UltKoerper'
for q in (k,rest):
    for c in list(q.data.color_attributes): q.data.color_attributes.remove(c)
# ---- Hautschattierung (haut_schatten.py): Tiefe in Falten und Rundungen, waermere Gelenke, am offenen Rand weiss
# Mit leicht gespreizten Beinen gerechnet: in der Ruhelage kreuzen sich die Unterschenkel, das gaebe dunkle Streifen an Knien und Waden,
# die in jeder anderen Pose zu sehen waeren. Die Knochenpunkte (rosige Knie) wandern mit.
import haut_schatten
class _Kn:
    def __init__(s,n,h): s.name=n; s.head_local=h
class _Ar: pass
gi2={g_.name:g_.index for g_ in k.vertex_groups}
def wsum2(names):
    idx={gi2[n] for n in names if n in gi2}; return np.array([sum(e.weight for e in v.groups if e.group in idx) for v in me.vertices])
WLR={s:wsum2(['thigh'+s,'shin'+s,'foot'+s]) for s in 'RL'}
VK0=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',VK0); VK0=VK0.reshape(-1,3)
kz_=(RB['shinR'][2]+RB['shinL'][2])/2; hz_=(RB['thighR'][2]+RB['thighL'][2])/2
spreiz=lambda z:.045*(1-ssv(kz_,hz_-.08,z)); eS=np.array([math.cos(y0),math.sin(y0),0.0])
seite=np.clip(WLR['L']-WLR['R'],-1,1); VKs=VK0+np.outer(seite*spreiz(VK0[:,2]),eS)
me.vertices.foreach_set('co',VKs.ravel()); me.update()
gest=_Ar(); gest.data=_Ar(); gest.data.bones=[]
for b in ao.data.bones:
    h_=np.array(b.head_local); sg_=(1 if b.name.endswith('L') else -1) if b.name[:-1] in ('thigh','shin','foot','toe') else 0
    gest.data.bones.append(_Kn(b.name,h_+sg_*spreiz(h_[2])*eS))
haut_schatten.anwenden(me,gest)
me.vertices.foreach_set('co',VK0.ravel()); me.update(); print('ULT Schattierung mit gespreizten Beinen, Knie je',round(float(spreiz(kz_))*100,1),'cm')
# ---- Hals: an der Naht zu ihrem Kopf (untere offene Kante von UltRest) die Farbe des MH-Halses an ihre Hautfarbe angleichen (wie flamme_ult.py)
rme=rest.data; NR=len(rme.vertices); RP=np.empty(NR*3); rme.vertices.foreach_get('co',RP); RP=RP.reshape(-1,3)
LV=np.empty(len(rme.loops),np.int64); rme.loops.foreach_get('vertex_index',LV); UVr=np.empty(len(rme.loops)*2); rme.uv_layers[0].data.foreach_get('uv',UVr); UVr=UVr.reshape(-1,2)
TXr=px[(UVr[:,1]%1*bh).astype(np.int64)%bh,(UVr[:,0]%1*bw).astype(np.int64)%bw,:3]
VCr=np.zeros((NR,3)); np.add.at(VCr,LV,TXr); VCr/=np.maximum(np.bincount(LV,minlength=NR),1)[:,None]
haut_r=(VCr[:,0]>.55)&(VCr[:,0]-VCr[:,2]>.08)&(VCr[:,2]/np.maximum(VCr[:,0],1e-3)<.88)&(VCr[:,1]/np.maximum(VCr[:,0],1e-3)<.92)
ca=me.color_attributes['Farbe']; col=np.empty(len(me.vertices)*4,np.float32); ca.data.foreach_get('color',col); col=col.reshape(-1,4)
VC=np.array([v.co[:] for v in me.vertices])
bmr=bmesh.new(); bmr.from_mesh(rme); bmr.verts.ensure_lookup_table(); nkv=np.array(ao.data.bones['neck'].head_local)
naht=np.array([v.index for v in bmr.verts if v.is_boundary and 1.40<v.co.z<1.60 and np.hypot(v.co.x-nkv[0],v.co.y-nkv[1])<.11]); bmr.free()
if len(naht) and haut_r.any():
    hs_=np.nonzero(haut_r)[0]; kdh=KDTree(len(hs_))
    for j,i in enumerate(hs_): kdh.insert(Vector(RP[i]),j)
    kdh.balance(); lin_=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    nf=[]
    for i in naht:
        fz=[hs_[j] for _,j,d in kdh.find_range(Vector(RP[i]),.02)]
        nf.append(lin_(np.median(VCr[fz],0)) if len(fz)>=3 else np.full(3,np.nan))
    nf=np.array(nf); ok_=~np.isnan(nf[:,0]); naht=naht[ok_]; nf=nf[ok_]
    if len(naht):
        kdn=KDTree(len(naht))
        for j,i in enumerate(naht): kdn.insert(Vector(RP[i]),j)
        kdn.balance(); HL=lin_(np.array(HAUT))
        zone=np.nonzero((VC[:,2]>1.33)&(np.hypot(VC[:,0]-nkv[0],VC[:,1]-nkv[1])<.13))[0]; n_ang=0
        for i in zone:
            tr=kdn.find_n(Vector(VC[i]),4); d0=tr[0][2]
            if d0>.08: continue
            w_=np.array([1/(d+.004) for _,_,d in tr]); ziel=(np.array([nf[j] for _,j,_ in tr])*w_[:,None]).sum(0)/w_.sum()
            ratio=np.clip(ziel/np.maximum(HL*col[i,:3],1e-4),.35,1.0/np.maximum(col[i,:3],1e-4))
            col[i,:3]=np.minimum(col[i,:3]*(1+(ratio-1)*float(ssv(.07,.0,d0))),1.0); n_ang+=1
        ca.data.foreach_set('color',col.ravel()); me.update(); print('ULT Hals angeglichen: Naht',len(naht),'Punkte',n_ang,'Hals median',np.median(nf,0).round(3).tolist(),'Haut_Ult',HL.round(3).tolist())
print('ULT Punkte UltKoerper',len(me.vertices),'UltRest',len(rme.vertices),'Materialien',[m_.name for m_ in me.materials])
bpy.ops.wm.save_as_mainfile(filepath=WORK+'frost_ult.blend',compress=True)
print('ULT gespeichert')
