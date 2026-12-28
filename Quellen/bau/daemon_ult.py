# Daemonenkoenigin, Ult: Koerper aus MakeHuman (CC0) an ihr Skelett angepasst, dunkelviolettes Top und kurze Hose.
# Vorlage: minigame/Quellen/bau/ult_kleid.py (Ritterin). Aufruf: blender -b --python daemon_ult.py -- <work> [bild <ordner>]
# Schreibt work/daemon_ult.blend mit den Objekten UltKoerper (Haut_Ult, Stoff_Top, Stoff_Hose, Knopf) und UltRest (Kopf, Haare, Handschuhe, Stiefel, Schwert).
import bpy, bmesh, json, math, sys, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import os
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'; T=os.path.dirname(os.path.abspath(__file__))+'/'; M=T+'mh/'
BRUST,PO=0.8,.5 # Form des Grundkoerpers (rund und natuerlich; Entwurf des Nutzers)
HALS,DUNKEL=1.42,.30
MIT_KLEIDUNG=False # Endfassung: Haut unter Top/Hose bleibt (Top und Hose werden im Spiel per ult_aus ausgeblendet). True: Haut unter dem Stoff faellt weg
bpy.ops.wm.open_mainfile(filepath=WORK+'daemon_anim.blend'); sc=bpy.context.scene
o=bpy.data.objects['Daemonin']; ao=bpy.data.objects['Skelett']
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
co=fx(co); nip=[co[8454].copy(),co[1782].copy()] # Warzen der Grundhaut (MakeHuman-Basis, feste Punktnummern)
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
tief=lambda i:any(NA[dom[i]]==n+s and np.linalg.norm(co[i]-J[a+s])>g_ and (co[i]-J[a+s])@(J[b+s]-J[a+s])>0 for s in 'RL' for n,a,b,g_ in(('forearm','el','wr',.05),))
F=[f for f in F if not all(dom[i] in weg or tief(i) for i in f)]
ids=sorted({v for f in F for v in f}); ix={v:i for i,v in enumerate(ids)}
me=bpy.data.meshes.new('Koerper'); me.from_pydata([tuple(co[i]) for i in ids],[],[[ix[v] for v in f] for f in F]); k=bpy.data.objects.new('Koerper',me); sc.collection.objects.link(k)
vg=[k.vertex_groups.new(name=n) for n in NA]
for a,i in enumerate(ids):
    for j in np.nonzero(W[i]>.003)[0]: vg[j].add([a],float(W[i,j]),'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=k; k.select_set(True)
m=k.modifiers.new('s','SUBSURF'); m.levels=2; bpy.ops.object.modifier_apply(modifier='s')
P=np.array([v.co[:] for v in me.vertices]); print('ULT Koerper',len(P),{a:b.round(3).tolist() for a,b in J.items()})
# ---- Masse des Koerpers
hz=(J['hipR'][2]+J['hipL'][2])/2; sz=(J['shR'][2]+J['shL'][2])/2
mitte=P[(abs(P[:,0])<.012)&(P[:,2]<hz+.05)&(P[:,2]>hz-.3)]; schritt=mitte[:,2].min()
vorn=P[(P[:,1]<0)&(P[:,2]>sz-.30)&(P[:,2]<sz-.04)&(abs(P[:,0])<.14)]; bz=vorn[vorn[:,1].argmin()][2]
# Brust und Po rund und glatt: nur die Warzenstellen lokal glaetten, dann die ganze Brust leicht (Taubin, erhaelt Volumen)
nb=[[] for _ in me.vertices]
for e in me.edges: a,b=e.vertices; nb[a].append(b); nb[b].append(a)
def taubin(re,w_,runden):
    for _ in range(runden):
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(w_*.5)[:,None]
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(w_*-.53)[:,None]
for sg in (-1,1):
    def ss_(a,b,x):
        t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
    w_=ss_(.035,.060,P[:,0]*sg)*(1-ss_(.155,.175,P[:,0]*sg))*ss_(1.080,1.105,P[:,2])*(1-ss_(1.250,1.275,P[:,2]))*(1-ss_(-.075,-.045,P[:,1]))
    re=np.nonzero(w_>0)[0]; ww=w_[re]
    # erst glaetten (nimmt die Warze ganz weg), dann Taubin fuer die runde Form
    for _ in range(70):
        q=np.array([P[nb[i]].mean(0) for i in re]); P[re]+=(q-P[re])*(ww*.5)[:,None]
    taubin(re,ww,25)
# Po: rund und glatt
for sg in (-1,1):
    cc=[i for i in range(len(P)) if .02<P[i,0]*sg<.14 and P[i,1]>0 and hz-.14<P[i,2]<hz+.06]; pc=P[max(cc,key=lambda i:P[i,1])].copy()
    d=np.sqrt((P[:,0]-pc[0])**2+(P[:,1]-pc[1])**2+(P[:,2]-pc[2])**2); re=np.nonzero(d<.15)[0]; w_=np.clip((.15-d[re])/.065,0,1); w_=w_*w_*(3-2*w_)
    taubin(re,w_,25)
for v,p in zip(me.vertices,P): v.co=p
me.update()
print('ULT Huefte',round(hz,3),'Schulter',round(sz,3),'Schritt',round(schritt,3),'Brust',round(bz,3))
ZU=bz-.145; ZO=bz+.062; ZB=hz+.125; ZH=schritt-.105; XS=.092
def ss(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)
arm=lambda w: w.get('upperarmR',0)+w.get('upperarmL',0)
def f_top(p,w):
    x=abs(p.x); hoch=ZO+.030*ss(.03,.10,x)-.02*ss(.10,.17,x)-(.012 if p.y>0 else 0)
    traeger=.0105-abs(x-XS); return min(.185-.040*ss(bz+.005,ZO+.03,p.z)+.090*ss(bz+.025,bz-.055,p.z)-x,max(min(hoch-p.z,.05),min(traeger*1.0,.05) if p.z>ZO-.02 else -1) if p.z>ZU+.05 else p.z-ZU)
def f_hose(p,w): return min(ZB-.012*(p.y<0)-p.z,p.z-(ZH-.012*ss(.0,.18,abs(p.x))*-1))
from mathutils.geometry import convex_hull_2d
gk=[g_.name for g_ in k.vertex_groups]; ARM=np.array([sum(e.weight for e in v.groups if gk[e.group][:-1] in('upperarm','forearm'))>.3 for v in me.vertices]); NW=180; WI=np.arange(NW)*2*math.pi/NW; UU=np.stack([np.cos(WI),np.sin(WI)],1)
def spannung(z0_,z1_,sig,haengt=None):
    Z=np.arange(z0_,z1_,.005); R=np.zeros((len(Z),NW)); C=np.zeros(len(Z))
    for a,z in enumerate(Z):
        q=P[(abs(P[:,2]-z)<.005)&~ARM][:,:2]; C[a]=(q[:,1].min()+q[:,1].max())/2
    C=np.convolve(np.r_[[C[0]]*6,C,[C[-1]]*6],np.ones(13)/13,'valid')
    for a,z in enumerate(Z):
        q=P[(abs(P[:,2]-z)<.005)&~ARM][:,:2]-[0,C[a]]; h_=q[convex_hull_2d([tuple(x) for x in q])]; e=np.roll(h_,-1,0)-h_; n=np.stack([e[:,1],-e[:,0]],1); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9); d=(n*h_).sum(1); n[d<0]*=-1; d=abs(d); c=UU@n.T; R[a]=np.where(c>1e-3,d/np.maximum(c,1e-3),9).min(1)
    if haengt is not None:
        b=int(np.argmin(abs(Z-haengt))); 
        for a in range(b): R[a]=np.maximum(R[a],.35*R[b]+.65*R[a])
    g_=np.exp(-.5*(np.arange(-12,13)*.005/sig)**2); g_/=g_.sum(); R=np.stack([np.convolve(np.r_[[R[0,i]]*12,R[:,i],[R[-1,i]]*12],g_,'valid') for i in range(NW)],1)
    g_=np.exp(-.5*(np.arange(-20,21)*2*math.pi/NW*.12/sig)**2); g_/=g_.sum(); R=np.stack([np.convolve(np.r_[r[-20:],r,r[:20]],g_,'valid') for r in R])
    def f(p):
        c=np.interp(p.z,Z,C); w=math.atan2(p.y-c,p.x)%(2*math.pi)/(2*math.pi)*NW; i=int(w)%NW; t=w-int(w); a=min(max((p.z-Z[0])/.005,0),len(Z)-1.001); j=int(a); s=a-j; r=(R[j,i]*(1-t)+R[j,(i+1)%NW]*t)*(1-s)+(R[j+1,i]*(1-t)+R[j+1,(i+1)%NW]*t)*s; w*=2*math.pi/NW; return lambda d:Vector((math.cos(w)*(r+d),c+math.sin(w)*(r+d),p.z))
    return f
SPANN={'Top':(spannung(ZU-.01,ZO+.03,.020,bz),lambda z:1-ss(ZO-.03,ZO+.015,z)),'Hose':(spannung(schritt,ZB+.01,.014),lambda z:ss(schritt-.004,schritt+.026,z))}
def stoff(name,feld,d0,extra):
    bm=bmesh.new(); bm.from_mesh(me); dl=bm.verts.layers.deform.verify(); gn=[g.name for g in k.vertex_groups]
    wf=lambda v:{gn[i]:q for i,q in v[dl].items()}
    aw={v:sum(q for n,q in wf(v).items() if n[:-1] in('upperarm','forearm','shin','hand')) for v in bm.verts}
    for _ in range(12): aw={v:.5*a+.5*sum(aw[e.other_vert(v)] for e in v.link_edges)/len(v.link_edges) for v,a in aw.items()}
    val={v:min(feld(v.co,None),(.34-aw[v])*.09) for v in bm.verts}
    for e in list(bm.edges):
        a,b=e.verts; fa,fb=val[a],val[b]
        if fa*fb<0:
            t=fa/(fa-fb)
            if .04<t<.96: ne,nv=bmesh.utils.edge_split(e,a,t); val[nv]=0.0
            else: val[a if t<=.04 else b]=0.0
    for f in list(bm.faces):
        n=[v for v in f.verts if val[v]==0.0]
        if len(n)==2 and len(f.verts)>3 and not any(n[0] in e.verts and n[1] in e.verts for e in f.edges): bmesh.utils.face_split(f,n[0],n[1])
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if sum(val[v] for v in f.verts)<=1e-9],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    rn={v:[e.other_vert(v) for e in v.link_edges if e.is_boundary] for v in bm.verts if v.is_boundary}
    for _ in range(14):
        nk={v:(sum((q.co for q in n_),Vector())/len(n_)) for v,n_ in rn.items() if len(n_)==2}
        for v,c in nk.items(): v.co=v.co.lerp(c,.5)
    bm.normal_update(); alt={v:v.co.copy() for v in bm.verts}; nn={v:v.normal.copy() for v in bm.verts}
    for v in bm.verts: v.co+=nn[v]*extra(alt[v],d0)
    # Stoff spannt sich: glaetten, aber nie in den Koerper
    for _ in range(90 if name=='Top' else 70):
        neu={v:sum((e.other_vert(v).co for e in v.link_edges),Vector())/len(v.link_edges) for v in bm.verts if not v.is_boundary}
        for v,c in neu.items():
            q=v.co.lerp(c,.5); dd=(q-alt[v]).dot(nn[v]); mi=extra(alt[v],d0)*.8
            v.co=q+nn[v]*max(0,mi-dd)
    fs,fw=SPANN[name]
    for v in bm.verts:
        w_=fw(v.co.z)
        if w_>0: v.co=v.co.lerp(fs(alt[v])(extra(alt[v],d0)),w_)
        # nirgends darf Haut durch den Stoff kommen
        v.co+=nn[v]*max(0,extra(alt[v],d0)-(v.co-alt[v]).dot(nn[v]))*(ss(.118,.140,abs(alt[v].x)) if name=='Top' else 0)
    if name=='Top':
        for _ in range(14):
            neu={v:sum((e.other_vert(v).co for e in v.link_edges),Vector())/len(v.link_edges) for v in bm.verts if not v.is_boundary}
            for v,c in neu.items(): v.co=v.co.lerp(c,.5)
    rand=[e for e in bm.edges if e.is_boundary]; r=bmesh.ops.extrude_edge_only(bm,edges=rand); nv=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)]
    for v in nv:
        c=min((e.other_vert(v) for e in v.link_edges if e.other_vert(v) in alt),key=lambda q:(q.co-v.co).length); v.co=alt[c]-nn[c]*.001
    for f in bm.faces: f.smooth=True
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.normal_update()
    # Stoff muss nach aussen zeigen, sonst blendet das Spiel die Vorderseite aus
    if sum(f.normal.dot(nn[v])*f.calc_area() for f in bm.faces for v in f.verts if v in nn)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces); print('ULT umgedreht',name)
    m2=bpy.data.meshes.new(name); bm.to_mesh(m2); bm.free(); q=bpy.data.objects.new(name,m2); sc.collection.objects.link(q)
    for g_ in k.vertex_groups: q.vertex_groups.new(name=g_.name)
    return q
def d_top(p,d): return d+.0015*(p.z<ZU+.012)+.004*ss(ZU+.06,ZU,p.z)
def d_hose(p,d):
    bund=p.z>ZB-.040; return d+(.0060 if bund else 0)+.005*ss(ZH+.13,ZH,p.z)+(.0035 if p.z<ZH+.018 else 0)
top=stoff('Top',f_top,.004,d_top); hose=stoff('Hose',f_hose,.006,d_hose)
# Haut unter dem Stoff bleibt jetzt stehen (Ult ohne Kleidung)
# ---- An das Skelett der Ritterin anpassen
RB={b.name:np.array(b.head_local) for b in ao.data.bones}
hipM=(J['hipR']+J['hipL'])/2; shM=(J['shR']+J['shL'])/2
rh=(RB['thighR']+RB['thighL'])/2; rs=(RB['upperarmR']+RB['upperarmL'])/2; rc=(RB['spine']+RB['chest'])/2
yaw=lambda a,b: math.atan2(b[1]-a[1],b[0]-a[0]); y0=yaw(RB['thighR'],RB['thighL']); y1=yaw(RB['upperarmR'],RB['upperarmL'])
mz=(hipM[2]+shM[2])/2+.02; KZ=[hipM[2],mz,shM[2],H['neck01'][2],H['head'][2]]; RZ=[rh[2],rc[2]+.02,rs[2],RB['neck'][2]+.005,RB['head'][2]]
ymh=lambda z:(lambda q:(q[:,1].min()+q[:,1].max())/2)(P[(abs(P[:,2]-z)<.015)&(abs(P[:,0])<.05)])
CY=[hipM[1],ymh(mz),shM[1],H['neck01'][1],H['head'][1]]; CX=[rh[0],rc[0],rs[0],RB['neck'][0],RB['head'][0]]; CR=[rh[1],rc[1],rs[1],RB['neck'][1],RB['head'][1]]; YA=[y0,(y0+y1)/2,y1,y1*.7,0]
br=np.linalg.norm(RB['upperarmL']-RB['upperarmR'])/np.linalg.norm(J['shL']-J['shR']); bh=np.linalg.norm(RB['thighL']-RB['thighR'])/np.linalg.norm(J['hipL']-J['hipR']); print('ULT Breite',round(br,3),round(bh,3),'z',np.round(KZ,3),np.round(RZ,3),'y',np.round(CY,3),np.round(CR,3))
def kurve(z,K,V):
    # weiche, monotone kubische Interpolation (PCHIP): keine Knicke/Ringe quer ueber den Koerper
    K=np.asarray(K,float); V=np.asarray(V,float); n=len(K); h=np.diff(K); d=np.diff(V)/h
    m=np.zeros(n); m[0]=d[0]; m[-1]=d[-1]
    for i in range(1,n-1):
        if d[i-1]*d[i]>0:
            w1=2*h[i]+h[i-1]; w2=h[i]+2*h[i-1]; m[i]=(w1+w2)/(w1/d[i-1]+w2/d[i])
    if z<=K[0]: return float(V[0])
    if z>=K[-1]: return float(V[-1])
    j=int(np.searchsorted(K,z)-1); t=(z-K[j])/h[j]; t2=t*t; t3=t2*t
    return float((2*t3-3*t2+1)*V[j]+(t3-2*t2+t)*h[j]*m[j]+(-2*t3+3*t2)*V[j+1]+(t3-t2)*h[j]*m[j+1])
def ex(z,K,V):
    return kurve(z,K,V)
def rumpf(p):
    z=p[2]; zr=RZ[0]+(z-KZ[0]) if z<KZ[0] else (RZ[-1]+z-KZ[-1] if z>KZ[-1] else ex(z,KZ,RZ)); a=ex(z,KZ,YA); s=ex(zr,[.90,.96,1.02,1.08,1.14,1.18,1.23,1.29,1.35,1.42,1.47],[1.08,1.09,1.12,1.02,.89,.83,.87,.92,.91,.93,.90]); x=p[0]*s; y=(p[1]-ex(z,KZ,CY))*ex(zr,[1.0,1.10,1.18,1.26],[1.0,.95,.86,1.0])
    return np.array([ex(z,KZ,CX)+x*math.cos(a)-y*math.sin(a),ex(z,KZ,CR)+x*math.sin(a)+y*math.cos(a),zr])
def glied(a,b,ra,rb,yw,quer=1.0):
    d=Vector(b-a); r=Vector(rb-ra); Y=np.array(Matrix.Rotation(yw,3,'Z')); d1=Vector(Y@np.array(d)); R=np.array(d1.rotation_difference(r).to_matrix())@Y; u=np.array(d.normalized()); l=r.length/d.length
    def f(p): q=p-a; t=q@u; return ra+R@((q-u*t)*(quer(t/d.length) if callable(quer) else quer)+u*t*l)
    return f
TF={n:rumpf for n in('hips','spine','chest','neck','head','clavR','clavL')}
for s in 'RL':
    ein_=(rs-RB['upperarm'+s]); ein_=ein_/np.linalg.norm(ein_)*.020; TF['upperarm'+s]=glied(J['sh'+s],J['el'+s],RB['upperarm'+s]+ein_,RB['forearm'+s],y1,.84); TF['forearm'+s]=TF['hand'+s]=glied(J['el'+s],J['wr'+s],RB['forearm'+s],RB['hand'+s],y1,.8)
    TF['thigh'+s]=glied(J['hip'+s],J['kn'+s],RB['thigh'+s],RB['shin'+s],y0,lambda t:1.13-.13*ss(.35,1.0,t)); TF['shin'+s]=TF['foot'+s]=glied(J['kn'+s],J['an'+s],RB['shin'+s],RB['foot'+s],y0,.9)
for q in (k,top,hose):
    gn=[g_.name for g_ in q.vertex_groups]
    for v in q.data.vertices:
        p=np.array(v.co); s=np.zeros(3); w=0
        for e in v.groups: s+=e.weight*TF[gn[e.group]](p); w+=e.weight
        v.co=s/max(w,1e-6)
    mo=q.modifiers.new('a','ARMATURE'); mo.object=ao; q.parent=ao
    for p_ in q.data.polygons: p_.use_smooth=True
if MIT_KLEIDUNG: # Haut, ueber der Stoff liegt, faellt weg (nur ein schmaler Rand am Saum bleibt). So sticht sie nirgends durch.
    from mathutils.kdtree import KDTree
    tuch=[]
    for q in (top,hose):
        b2=bmesh.new(); b2.from_mesh(q.data); rd=[v.co.copy() for v in b2.verts if v.is_boundary]; kd=KDTree(len(rd))
        for i,c in enumerate(rd): kd.insert(c,i)
        kd.balance(); tuch.append((BVHTree.FromBMesh(b2),kd)); b2.free()
    bm=bmesh.new(); bm.from_mesh(me); bm.normal_update(); dl=bm.verts.layers.deform.verify(); gi={g_.name:g_.index for g_ in k.vertex_groups}
    armg={gi[n] for n in gi if n[:-1] in ('upperarm','forearm','hand')}; weg=set()
    for v in bm.verts:
        if sum(w for g,w in v[dl].items() if g in armg)>.3: continue
        n=v.normal
        for bv,kd in tuch:
            hit=bv.ray_cast(v.co-n*.03,n,.06)
            if hit[0] is not None and abs(hit[1].dot(n))>.3 and kd.find(v.co)[2]>.018: weg.add(v); break
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(v in weg for v in f.verts)],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    bm.to_mesh(me); bm.free(); me.update(); print('ULT Haut unter Stoff weg',len(weg))
# ---- Von ihr bleiben Kopf, Haare, Hoerner, Handschuhe, Stiefel, Schwert (dunkle Stellen an Unterarm und Schienbein)
gn={g_.index:g_.name for g_ in o.vertex_groups}
im=[i for i in bpy.data.images if i.name.startswith('Color')][0]; bw,bh=im.size; px=np.empty(bw*bh*4,np.float32); im.pixels.foreach_get(px); px=px.reshape(bh,bw,4); ul=o.data.uv_layers[0].data
hell=np.zeros(len(o.data.vertices)); zahl=np.zeros(len(o.data.vertices))
for p_ in o.data.polygons:
    for li in range(p_.loop_start,p_.loop_start+p_.loop_total):
        uv=ul[li].uv; q=px[int(uv.y%1*bh)%bh,int(uv.x%1*bw)%bw,:3]; vi=o.data.loops[li].vertex_index; hell[vi]+=q@[.2126,.7152,.0722]; zahl[vi]+=1
hell/=np.maximum(zahl,1)
# Stiefel: vom Knoechel aufwaerts, solange es dunkel bleibt (Abschnitte entlang des Schienbeins)
DOM=[gn[max(v.groups,key=lambda q:q.weight).group] if v.groups else '-' for v in o.data.vertices]; STIEFEL={}
for s in 'RL':
    a,b=np.array(ao.data.bones['shin'+s].head_local),np.array(ao.data.bones['foot'+s].head_local); idx=[i for i,n in enumerate(DOM) if n=='shin'+s]
    t=np.array([(np.array(o.data.vertices[i].co)-a)@(b-a)/((b-a)@(b-a)) for i in idx]); hl=hell[idx]; oben=1.0
    for x in np.arange(1.0,-.2,-.05):
        m_=(t>=x)&(t<x+.05)
        if m_.sum()>20 and np.median(hl[m_])>DUNKEL: break
        oben=x
    STIEFEL[s]=(a,b,oben); print('ULT Stiefel',s,'ab',round(oben,2))
halt=[]
for i,v in enumerate(o.data.vertices):
    n=gn[max(v.groups,key=lambda q:q.weight).group] if v.groups else '-'; p=np.array(v.co)
    if n=='neck': h_=p[2]>HALS
    elif n.startswith('shin'): a,b,ob=STIEFEL[n[-1]]; h_=(p-a)@(b-a)/((b-a)@(b-a))>=ob-.02
    elif n.startswith('forearm'): h_=True
    else: h_=n.startswith(('haar','head','hand','foot'))
    halt.append(h_)
bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[v for v,h_ in zip(bm.verts,halt) if not h_],context='VERTS')
da=set(); weg=[]
for v in bm.verts:
    if v in da: continue
    st=[v]; da.add(v); gr=[]
    while st:
        a=st.pop(); gr.append(a)
        for e in a.link_edges:
            b=e.other_vert(a)
            if b not in da: da.add(b); st.append(b)
    if len(gr)<60: weg+=gr
bmesh.ops.delete(bm,geom=weg,context='VERTS'); r_=o.data.copy(); r_.name='Daemonin_Rest'; bm.to_mesh(r_); rest=o.copy(); rest.data=r_; rest.name='Rest'; sc.collection.objects.link(rest); print('ULT Rest',len(r_.vertices))
# ---- Farben
lin=lambda c:tuple((x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4) for x in c)+(1,)
def mat(n,c,r,sss=0):
    m_=bpy.data.materials.new(n); m_.use_nodes=True; b_=m_.node_tree.nodes['Principled BSDF']; b_.inputs['Base Color'].default_value=lin(c); b_.inputs['Roughness'].default_value=r; m_.diffuse_color=lin(c); return m_
fa=[]; alle_=[]
for p_ in o.data.polygons:
    c=p_.center
    if 1.50<c.z<1.66 and c.y<-.03 and abs(c.x)<.07:
        u=ul[p_.loop_start].uv; q=px[int(u.y%1*bh)%bh,int(u.x%1*bw)%bw,:3]; alle_.append(q)
        if q[0]>.75 and .12<q[0]-q[2]<.40 and q[1]-q[2]<.16: fa.append(q)
fa=fa if len(fa)>30 else sorted(alle_,key=lambda q:-q.sum())[:max(10,len(alle_)//4)]
HAUT=tuple(float(x) for x in np.median(fa,0)); print('ULT Haut',len(fa),HAUT)
k.data.materials.append(mat('Haut_Ult',HAUT,.55)); top.data.materials.append(mat('Stoff_Top',(.20,.10,.27),.62)); hose.data.materials.append(mat('Stoff_Hose',(.17,.085,.23),.62))
# goldener Knopf am Bund
hv=[v.co.copy() for v in hose.data.vertices]; zz=float(rumpf(np.array([0,-.1,ZB-.034]))[2]); fr=[c for c in hv if abs(c.z-zz)<.008]; ri=Vector((math.sin(y0),-math.cos(y0),0)); mt_=Vector((rh[0],rh[1],zz)); kp=max(fr,key=lambda c:(c-mt_).dot(ri)-3*abs((c-mt_).cross(ri).z))
bpy.ops.mesh.primitive_cylinder_add(radius=.0085,depth=.005,vertices=24,location=kp+ri*.002,rotation=ri.to_track_quat('Z','Y').to_euler()); kn_=bpy.context.object; kn_.name='Knopf'; g_=mat('Knopf',(.54,.42,.18),.3); g_.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value=1; kn_.data.materials.append(g_)
kn_.vertex_groups.new(name='hips').add(range(len(kn_.data.vertices)),1,'REPLACE'); mo=kn_.modifiers.new('a','ARMATURE'); mo.object=ao
# ---- Alles zusammen ausgeben
for n_ in ('Top','Hose','Knopf'): bpy.data.objects[n_].data.transform(bpy.data.objects[n_].matrix_basis); bpy.data.objects[n_].matrix_basis=Matrix()
bpy.ops.object.select_all(action='DESELECT')
for n_ in ('Koerper','Top','Hose','Knopf'): bpy.data.objects[n_].select_set(True)
bpy.context.view_layer.objects.active=k; bpy.ops.object.join(); k.name='UltKoerper'; rest.name='UltRest'
for q in bpy.data.objects:
    if q.type=='MESH':
        for c in list(q.data.color_attributes): q.data.color_attributes.remove(c)
# ---- Hautschattierung als Vertexfarben (nur Haut_Ult): Tiefe in Falten/Rundungen, waermere Gelenke; am Rand zu UltRest (Hals, Arme, Stiefel) weiss, damit keine Kante entsteht
k=bpy.data.objects['UltKoerper']; me=k.data; hi=[i for i,m_ in enumerate(me.materials) if m_.name=='Haut_Ult'][0]
VC=np.array([v.co[:] for v in me.vertices]); VN=np.array([v.normal[:] for v in me.vertices]); NV=len(VC)
hpol=[p_.vertices[:] for p_ in me.polygons if p_.material_index==hi]; ist=np.zeros(NV,bool)
for p_ in hpol: ist[list(p_)]=True
bvh=BVHTree.FromPolygons([tuple(c) for c in VC],hpol)
gi_=np.arange(200)+.5; th=np.arccos(1-2*gi_/200); ph=math.pi*(1+5**.5)*gi_; DIRS=np.stack([np.sin(th)*np.cos(ph),np.sin(th)*np.sin(ph),np.cos(th)],1)
rng=np.random.default_rng(3); occ=np.zeros(NV); RW=.11
for i in np.nonzero(ist)[0]:
    n_=VN[i]; ds=DIRS[rng.choice(200,40,replace=False)]; cs=ds@n_; ds=ds[cs>.15]; cs=cs[cs>.15]; o_=Vector(VC[i]+n_*.0025); a_=0.0
    for d_,c_ in zip(ds,cs):
        h_=bvh.ray_cast(o_,Vector(d_),RW)
        if h_[0] is not None: a_+=c_*(1-h_[3]/RW)**.7
    occ[i]=a_/max(cs.sum(),1e-6)
# Nachbarn, Rand (offene Kanten der Haut) und weiches Glaetten
nb2=[[] for _ in range(NV)]; kz={}
for p_ in hpol:
    for a_,b_ in zip(p_,p_[1:]+p_[:1]):
        nb2[a_].append(b_); nb2[b_].append(a_); e_=(min(a_,b_),max(a_,b_)); kz[e_]=kz.get(e_,0)+1
rand=np.zeros(NV,bool)
for (a_,b_),z_ in kz.items():
    if z_==1: rand[a_]=rand[b_]=True
def glaett(x,runden):
    for _ in range(runden): x=np.array([(x[i]+np.mean(x[nb2[i]]))*.5 if nb2[i] else x[i] for i in range(NV)])
    return x
occ=glaett(occ,6)
from mathutils.kdtree import KDTree
rp=np.nonzero(rand)[0]; kd_=KDTree(max(len(rp),1))
for j,i in enumerate(rp): kd_.insert(Vector(VC[i]),j)
kd_.balance(); rd=np.array([kd_.find(Vector(c))[2] if len(rp) else 1.0 for c in VC])
def ssv(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
BK={b.name:np.array(b.head_local) for b in ao.data.bones}
rosig=np.zeros(NV)
for s_ in 'RL':
    for bn,r_,st in (('shin'+s_,.075,1.0),('forearm'+s_,.055,.8),('upperarm'+s_,.075,.55)):
        if bn in BK: rosig=np.maximum(rosig,st*ssv(r_,0,np.linalg.norm(VC-BK[bn],axis=1)))
rosig=np.maximum(rosig,.35*ssv(.0,-.06,VC[:,2]-BK['hips'][2]+.13)*ssv(.02,.10,VC[:,1]))  # Gesaess unten leicht waermer
tief=np.clip((occ-.05)/.55,0,1)**1.1
warm=np.array([1.0,.90,.83]); rose=np.array([1.0,.78,.72]); schatten=np.array([.60,.42,.39])
col=np.ones((NV,3))*warm
col*=1-(1-rose)[None,:]*(rosig*.6)[:,None]
col*=1-(1-schatten)[None,:]*(tief*.75)[:,None]
w_rand=ssv(.0,.07,rd)[:,None]; col=1-(1-col)*w_rand
col[~ist]=1.0
ca=me.color_attributes.new(name='Farbe',type='FLOAT_COLOR',domain='POINT')
ca.data.foreach_set('color',np.c_[col,np.ones(NV)].ravel().astype(np.float32)); me.color_attributes.active_color=ca; me.update()
print('ULT Schattierung occ mittel',round(float(occ[ist].mean()),3),'max',round(float(occ.max()),3),'Rand',int(rand.sum()))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_ult.blend')
print('ULT gespeichert')
# ---- Kontrollbilder: links normal, rechts in der Ult (Ruhehaltung)
if len(A_)>2 and A_[1]=='bild':
    Z=A_[2]+'/'; sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'; sh.show_cavity=True; sh.show_backface_culling=True
    sc.world=bpy.data.worlds.new('w'); sc.world.color=(.42,.42,.48); sc.view_settings.view_transform='Standard'; sc.render.resolution_x=700; sc.render.resolution_y=1000; sc.render.image_settings.file_format='JPEG'
    cam=bpy.data.cameras.new('c'); cam.lens=50; cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc
    for t in ao.animation_data.nla_tracks: t.mute=True
    ULT={'UltKoerper','UltRest','UmhangR','UmhangL','HandL'}
    for nr,(art,w_,ab,zh) in enumerate([('n',0,4.2,.95),('u',0,4.2,.95),('u',90,4.2,.95),('u',180,4.2,.95),('u',25,1.5,1.25),('u',200,1.5,1.25),('u',60,1.3,.55),('n',25,1.5,1.25)]):
        for q in bpy.data.objects:
            if q.type=='MESH': q.hide_render=(q.name in ULT)!=(art=='u') and q.name not in('UmhangR','UmhangL','HandL') or q.name=='FaustL'
        r=math.radians(w_); d=Vector((math.sin(r),-math.cos(r),.06)); cc.location=Vector((0,-.1,zh))+d*ab; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=Z+'u%d.jpg'%nr; bpy.ops.render.render(write_still=True)
