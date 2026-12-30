# Flammenschuetzin, Ult: Koerper aus MakeHuman (CC0) an ihr Skelett angepasst, rotes Top und kurze Hose (Vorlage daemon_ult.py, gleiche Form und Detailstufe).
# Aufruf: blender -b -Y --python flamme_ult.py -- <work/flamme>
# Schreibt work/flamme/flamme_ult.blend mit den Objekten UltKoerper (nur Haut_Ult, OHNE_STOFF) und UltRest (Kopf, Haare, linke Faust, Armringe, Fuesse mit Geta).
import bpy, bmesh, json, math, sys, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import os
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'; T=os.path.dirname(os.path.abspath(__file__))+'/'; M=T+'mh/'
BRUST,PO=0.8,.5 # Form des Grundkoerpers (rund und natuerlich; Entwurf des Nutzers)
HALS,DUNKEL=1.42,.30
MIT_KLEIDUNG=False # Haut unter Top/Hose bleibt vollstaendig. True: Haut unter dem Stoff faellt weg
OHNE_STOFF=True # Endfassung (wie die Schwertkaempferinnen): Top, Hose und Knopf werden gebaut und danach ganz aus UltKoerper entfernt
bpy.ops.wm.open_mainfile(filepath=WORK+'flamme_anim.blend'); sc=bpy.context.scene
o=bpy.data.objects['Flamme']; ao=bpy.data.objects['Skelett']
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
dom=W.argmax(1); weg={NA.index(n) for n in ('head','handR','handL','footR','footL')}
tief=lambda i: False # Unterarme bleiben (ihre Arme sind frei, nur die Haende kommen von ihr)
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
    ein_=(rs-RB['upperarm'+s]); ein_=ein_/np.linalg.norm(ein_)*.020; TF['upperarm'+s]=glied(J['sh'+s],J['el'+s],RB['upperarm'+s]+ein_,RB['forearm'+s],y1,.84); TF['forearm'+s]=TF['hand'+s]=glied(J['el'+s],J['wr'+s],RB['forearm'+s],RB['hand'+s],y1,.92)
    TF['thigh'+s]=glied(J['hip'+s],J['kn'+s],RB['thigh'+s],RB['shin'+s],y0,lambda t:1.13-.13*ss(.35,1.0,t)); TF['shin'+s]=TF['foot'+s]=glied(J['kn'+s],J['an'+s],RB['shin'+s],RB['foot'+s],y0,.9)
for q in (k,top,hose):
    gn=[g_.name for g_ in q.vertex_groups]
    for v in q.data.vertices:
        p=np.array(v.co); s=np.zeros(3); w=0
        for e in v.groups: s+=e.weight*TF[gn[e.group]](p); w+=e.weight
        v.co=s/max(w,1e-6)
    mo=q.modifiers.new('a','ARMATURE'); mo.object=ao; q.parent=ao
    for p_ in q.data.polygons: p_.use_smooth=True
# Stoff liegt ueberall mindestens 3 mm ueber der Haut (sonst sticht die Brust durch das Top); der eingeschlagene Saum (offener Rand) bleibt
VK=[v.co.copy() for v in k.data.vertices]; bvk=BVHTree.FromPolygons(VK,[p_.vertices[:] for p_ in k.data.polygons])
for q in (top,hose):
    bmq=bmesh.new(); bmq.from_mesh(q.data); bmq.verts.ensure_lookup_table(); rand_={v for v in bmq.verts if v.is_boundary}; bewegt=0
    for runde in range(4):
        for v in bmq.verts:
            if v in rand_: continue
            loc,nor,_,dist=bvk.find_nearest(v.co)
            if loc is None: continue
            if (v.co-loc).dot(nor)<.003: v.co=loc+nor*.003; bewegt+=1
        if runde<3:
            neu_={v:sum((e.other_vert(v).co for e in v.link_edges),Vector())/len(v.link_edges) for v in bmq.verts if v not in rand_}
            for v,c in neu_.items(): v.co=v.co.lerp(c,.35)
    bmq.to_mesh(q.data); bmq.free(); q.data.update(); print('ULT Stoff ueber Haut',q.name,bewegt)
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
# ---- Von ihr bleiben Kopf, Haare (mit Haarschmuck), linke Faust (mit Bogen), Armringe (rote Kordel am Oberarm) und die Fuesse mit den Geta.
# HandR/ZugR (rechte Hand), Bogen, Sehne und Pfeil sind eigene Objekte und bleiben ohnehin sichtbar; Aermel (AermelR/L) gehen mit dem Koerper (huelle).
sys.path.insert(0,T); from flamme_masse import K as KL
im=[i for i in bpy.data.images if i.name.startswith('Color')][0]; bw,bh=im.size; px=np.empty(bw*bh*4,np.float32); im.pixels.foreach_get(px); px=px.reshape(bh,bw,4); ul=o.data.uv_layers[0].data
RIG=np.load(WORK+'rig.npz'); VL=RIG['vl']; COLR=RIG['colr']; assert len(VL)==len(o.data.vertices),(len(VL),len(o.data.vertices))
VP=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',VP); VP=VP.reshape(-1,3)
rot_=(COLR[:,0]>.30)&(COLR[:,0]>COLR[:,1]*1.6)&(COLR[:,0]>COLR[:,2]*1.5)
RINGE={'R':(np.array([-.185,-.054,1.253]),.044),'L':(np.array([.179,.08,1.25]),.046)}
halt=np.isin(VL,[KL['kopf'],KL['haare'],KL['handL']])
haut_=(COLR[:,0]>.55)&(COLR[:,1]>.35)&(COLR[:,2]>.25)&(COLR[:,0]>=COLR[:,1])&(COLR[:,1]>=COLR[:,2])&(COLR[:,0]-COLR[:,2]>.08)&((COLR[:,0]-COLR[:,2])/np.maximum(COLR[:,0],1e-3)<.5)
# Kragenreste des Kimonos: unter dem Kinn alles Nicht-Hautfarbene vom Kopf, dazu Rot, Weiss und Haut, die das Haar-Etikett am Hals erwischt hat (graue Glanzlichter im Haar bleiben)
nk_=ao.data.bones['neck'].head_local; rxy=np.linalg.norm(VP[:,:2]-np.array([nk_.x,nk_.y]),axis=1); hell=COLR.max(1)
skin2=haut_&(COLR[:,2]/np.maximum(COLR[:,0],1e-3)<.84)&(COLR[:,1]/np.maximum(COLR[:,0],1e-3)<.89)
kragen=(VL==KL['kopf'])&(VP[:,2]<1.50)&~haut_&(hell>=.30)
kragen|=(VL==KL['kopf'])&(VP[:,2]<1.57)&(rxy<.07)&~skin2&(hell>=.30)
kragen|=(VL==KL['haare'])&(VP[:,2]<1.53)&(rxy<.13)&rot_
kragen|=(VL==KL['haare'])&(VP[:,2]<1.51)&(rxy<.10)&((hell>=.70)|haut_)
halt&=~kragen; print('ULT Kragenreste weg',int(kragen.sum()))
E_=np.empty(len(o.data.edges)*2,np.int64); o.data.edges.foreach_get('vertices',E_); E_=E_.reshape(-1,2)
def groesste(m):
    idx=np.nonzero(m)[0]; lab=np.full(len(m),-1,np.int64); lab[idx]=idx; ee=E_[m[E_[:,0]]&m[E_[:,1]]]
    while True:
        a=np.minimum(lab[ee[:,0]],lab[ee[:,1]]); neu=lab.copy(); np.minimum.at(neu,ee[:,0],a); np.minimum.at(neu,ee[:,1],a); neu[idx]=neu[neu[idx]]
        if (neu==lab).all(): break
        lab=neu
    u,n=np.unique(lab[idx],return_counts=True); return m&(lab==u[n.argmax()])
for s_,(c_,r_) in RINGE.items():
    d_=np.linalg.norm(VP-c_,axis=1); m_=groesste((VL==KL['arm'+s_])&rot_&(d_<r_+.05)&(VP[:,2]>1.17)); halt|=m_; print('ULT Armring',s_,int(m_.sum()))
FUSS_Z=.165; m_=np.isin(VL,[KL['beinR'],KL['beinL']])&(VP[:,2]<FUSS_Z+.03); halt|=m_; print('ULT Fuesse',int(m_.sum()))
bm=bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table(); lay=bm.verts.layers.int.new('etikett')
for v,l_ in zip(bm.verts,VL): v[lay]=int(l_)
bmesh.ops.delete(bm,geom=[v for v,h_ in zip(bm.verts,halt) if not h_],context='VERTS')
# glatter Sockenrand: Flaechen der Beine an der Ebene z=FUSS_Z teilen, alles darueber weg (Gewichte und UV werden beim Teilen gemischt)
bein={KL['beinR'],KL['beinL']}
ff=[f_ for f_ in bm.faces if all(v[lay] in bein for v in f_.verts)]
ge=set(ff)
for f_ in ff: ge.update(f_.edges); ge.update(f_.verts)
bmesh.ops.bisect_plane(bm,geom=list(ge),plane_co=(0,0,FUSS_Z),plane_no=(0,0,1),clear_outer=True)
lose=[v for v in bm.verts if v[lay] in bein and v.co.z>FUSS_Z+1e-5]; bmesh.ops.delete(bm,geom=lose,context='VERTS'); print('ULT Sockenrand glatt, lose weg',len(lose))
# (Etikett bleibt bis nach dem Entfernen kleiner Teile stehen: ET_REST unten)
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
bmesh.ops.delete(bm,geom=weg,context='VERTS'); ET_REST=np.array([v[lay] for v in bm.verts]); bm.verts.layers.int.remove(lay); r_=o.data.copy(); r_.name='Flamme_Rest'; bm.to_mesh(r_); rest=o.copy(); rest.data=r_; rest.name='Rest'; sc.collection.objects.link(rest); print('ULT Rest',len(r_.vertices))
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
k.data.materials.append(mat('Haut_Ult',HAUT,.55)); top.data.materials.append(mat('Stoff_Top',(.62,.08,.07),.62)); hose.data.materials.append(mat('Stoff_Hose',(.46,.05,.05),.62))
# goldener Knopf am Bund
hv=[v.co.copy() for v in hose.data.vertices]; zz=float(rumpf(np.array([0,-.1,ZB-.034]))[2]); fr=[c for c in hv if abs(c.z-zz)<.008]; ri=Vector((math.sin(y0),-math.cos(y0),0)); mt_=Vector((rh[0],rh[1],zz)); kp=max(fr,key=lambda c:(c-mt_).dot(ri)-3*abs((c-mt_).cross(ri).z))
bpy.ops.mesh.primitive_cylinder_add(radius=.0085,depth=.005,vertices=24,location=kp+ri*.002,rotation=ri.to_track_quat('Z','Y').to_euler()); kn_=bpy.context.object; kn_.name='Knopf'; g_=mat('Knopf',(.54,.42,.18),.3); g_.node_tree.nodes['Principled BSDF'].inputs['Metallic'].default_value=1; kn_.data.materials.append(g_)
kn_.vertex_groups.new(name='hips').add(range(len(kn_.data.vertices)),1,'REPLACE'); mo=kn_.modifiers.new('a','ARMATURE'); mo.object=ao
# ---- Alles zusammen ausgeben
for n_ in ('Top','Hose','Knopf'): bpy.data.objects[n_].data.transform(bpy.data.objects[n_].matrix_basis); bpy.data.objects[n_].matrix_basis=Matrix()
bpy.ops.object.select_all(action='DESELECT')
for n_ in ('Koerper','Top','Hose','Knopf'): bpy.data.objects[n_].select_set(True)
bpy.context.view_layer.objects.active=k; bpy.ops.object.join(); k.name='UltKoerper'; rest.name='UltRest'
# ---- Endfassung wie bei den Schwertkaempferinnen: der Ult-Koerper ist nur Haut, Top, Hose und Knopf kommen ganz heraus.
# Die Haut darunter ist vollstaendig (MIT_KLEIDUNG=False); die Hautschattierung unten rechnet ohnehin nur mit der Haut.
if OHNE_STOFF:
    me_=k.data; hm_=bpy.data.materials['Haut_Ult']; hi_=[i for i,m_ in enumerate(me_.materials) if m_.name=='Haut_Ult'][0]
    bm=bmesh.new(); bm.from_mesh(me_); wf=[f_ for f_ in bm.faces if f_.material_index!=hi_]; nwf=len(wf)
    bmesh.ops.delete(bm,geom=wf,context='FACES'); lose_=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=lose_,context='VERTS')
    for f_ in bm.faces: f_.material_index=0
    bm.to_mesh(me_); bm.free(); me_.materials.clear(); me_.materials.append(hm_)
    for n_ in ('Stoff_Top','Stoff_Hose','Knopf'):
        if n_ in bpy.data.materials: bpy.data.materials.remove(bpy.data.materials[n_])
    me_.update(); print('ULT ohne Stoff: Flaechen weg',nwf,'lose Punkte',len(lose_),'Punkte',len(me_.vertices),'Materialien',[m_.name for m_ in me_.materials])
# ---- UltRest: helle Kragensplitter am Hals entfernen. Weisse/rosa Reste des Kimonokragens (keine Haut, kein dunkles Haar) unterhalb z 1,50 nahe am Hals,
# die in den Ult- und Spannposen stark gedehnt werden (gemischte Gewichte, im Bild als Fetzen), fallen weg; dazu lose Punkte/Kanten (gehen ohnehin nicht ins glb).
rme=rest.data; NR_=len(rme.vertices)
im_=[i for i in bpy.data.images if i.name.startswith('Color')][0]; bw_,bh_=im_.size; px_=np.empty(bw_*bh_*4,np.float32); im_.pixels.foreach_get(px_); px_=px_.reshape(bh_,bw_,4)
LV_=np.empty(len(rme.loops),np.int64); rme.loops.foreach_get('vertex_index',LV_); UV_=np.empty(len(rme.loops)*2); rme.uv_layers[0].data.foreach_get('uv',UV_); UV_=UV_.reshape(-1,2)
TX_=px_[(UV_[:,1]%1*bh_).astype(np.int64)%bh_,(UV_[:,0]%1*bw_).astype(np.int64)%bw_,:3]
PS_=np.empty(len(rme.polygons),np.int64); rme.polygons.foreach_get('loop_start',PS_); PT_=np.empty(len(rme.polygons),np.int64); rme.polygons.foreach_get('loop_total',PT_)
LP_=np.repeat(np.arange(len(PS_)),PT_); FC_=np.zeros((len(PS_),3)); np.add.at(FC_,LP_,TX_); FC_/=PT_[:,None]
RP_=np.empty(NR_*3); rme.vertices.foreach_get('co',RP_); RP_=RP_.reshape(-1,3); CE_=np.zeros((len(PS_),3)); np.add.at(CE_,LP_,RP_[LV_]); CE_/=PT_[:,None]
nk3=np.array(ao.data.bones['neck'].head_local); rr3=np.hypot(CE_[:,0]-nk3[0],CE_[:,1]-nk3[1])
haut3=(FC_[:,0]>.55)&(FC_[:,0]-FC_[:,2]>.10)&(FC_[:,2]/np.maximum(FC_[:,0],1e-3)<.84)&(FC_[:,1]/np.maximum(FC_[:,0],1e-3)<.89)
kand=(CE_[:,2]<1.50)&(rr3<.17)&~haut3&(FC_.min(1)>=.50)
E_r=np.empty(len(rme.edges)*2,np.int64); rme.edges.foreach_get('vertices',E_r); E_r=E_r.reshape(-1,2); l0_=np.linalg.norm(RP_[E_r[:,0]]-RP_[E_r[:,1]],axis=1)
ad_=ao.animation_data_create(); alt_=ad_.action; stumm=[(t,t.mute) for t in ad_.nla_tracks]
for t in ad_.nla_tracks: t.mute=True
dehn=np.zeros(NR_)
for an_,fr_ in (('ult',268),('ult',480),('ult_bogen',300),('spannen_mitte',72),('fly',0)):
    if an_ not in bpy.data.actions: continue
    ad_.action=bpy.data.actions[an_]; sc.frame_set(fr_); dg_=bpy.context.evaluated_depsgraph_get(); ev_=rest.evaluated_get(dg_); m_=ev_.to_mesh()
    PP_=np.empty(NR_*3); m_.vertices.foreach_get('co',PP_); PP_=PP_.reshape(-1,3); ev_.to_mesh_clear()
    s_=np.linalg.norm(PP_[E_r[:,0]]-PP_[E_r[:,1]],axis=1)/np.maximum(l0_,1e-6); np.maximum.at(dehn,E_r[:,0],s_); np.maximum.at(dehn,E_r[:,1],s_)
ad_.action=alt_
for t,mu in stumm: t.mute=mu
sc.frame_set(0)
FD=np.zeros(len(PS_)); np.maximum.at(FD,LP_,dehn[LV_]); weg_f=kand&(FD>1.8)
bm=bmesh.new(); bm.from_mesh(rme); bm.faces.ensure_lookup_table(); lay2=bm.verts.layers.int.new('etikett')
for v,l_ in zip(bm.verts,ET_REST): v[lay2]=int(l_)
bmesh.ops.delete(bm,geom=[bm.faces[i] for i in np.nonzero(weg_f)[0]],context='FACES_ONLY')
lk=[e for e in bm.edges if not e.link_faces]; bmesh.ops.delete(bm,geom=lk,context='EDGES')
lv=[v for v in bm.verts if not v.link_faces]; bmesh.ops.delete(bm,geom=lv,context='VERTS')
ET_REST=np.array([v[lay2] for v in bm.verts]); bm.verts.layers.int.remove(lay2); bm.to_mesh(rme); bm.free(); rme.update()
print('ULT Kragensplitter weg: Flaechen',int(weg_f.sum()),'von Kandidaten',int(kand.sum()),'lose Kanten',len(lk),'lose Punkte',len(lv),'UltRest Punkte',len(rme.vertices))
# ---- Linke Faust (nur UltRest): die weisse Manschette (Rest des Kimono-Aermels ueber dem Handgelenk) bekommt Hautfarbe.
# Alle Ecken der Flaechen, die sie beruehren, zeigen auf einen Hauttexel der Hand (wie die Deckel in flamme_rig.py); im Kimono bleibt alles.
rme=rest.data; ulr=rme.uv_layers[0].data; NR=len(rme.vertices)
RP=np.empty(NR*3); rme.vertices.foreach_get('co',RP); RP=RP.reshape(-1,3)
LV=np.empty(len(rme.loops),np.int64); rme.loops.foreach_get('vertex_index',LV)
UVr=np.empty(len(rme.loops)*2); ulr.foreach_get('uv',UVr); UVr=UVr.reshape(-1,2)
TXr=px[(UVr[:,1]%1*bh).astype(np.int64)%bh,(UVr[:,0]%1*bw).astype(np.int64)%bw,:3]
VCr=np.zeros((NR,3)); np.add.at(VCr,LV,TXr); VCr/=np.maximum(np.bincount(LV,minlength=NR),1)[:,None]
haut_r=(VCr[:,0]>.55)&(VCr[:,0]-VCr[:,2]>.10)&(VCr[:,2]/np.maximum(VCr[:,0],1e-3)<.84)&(VCr[:,1]/np.maximum(VCr[:,0],1e-3)<.89)
wl_=np.array(ao.data.bones['handL'].head_local); el_=np.array(ao.data.bones['forearmL'].head_local); axl=(el_-wl_)/np.linalg.norm(el_-wl_)
tl_=(RP-wl_)@axl; dl_=np.linalg.norm(RP-wl_,axis=1)
mansch=(dl_<.14)&(tl_>-.005)&~haut_r; hand_h=(dl_<.14)&(tl_<-.005)&(tl_>-.05)&haut_r
PSr=np.empty(len(rme.polygons),np.int64); rme.polygons.foreach_get('loop_start',PSr); PTr=np.empty(len(rme.polygons),np.int64); rme.polygons.foreach_get('loop_total',PTr)
LPr=np.empty(len(rme.loops),np.int64); LPr[np.repeat(PSr,PTr)+(np.arange(PTr.sum())-np.repeat(np.cumsum(PTr)-PTr,PTr))]=np.repeat(np.arange(len(PSr)),PTr)
if mansch.any() and hand_h.any():
    med_=np.median(VCr[hand_h],0); cand=np.nonzero(hand_h[LV])[0]; best=cand[np.argmin(np.linalg.norm(TXr[cand]-med_,axis=1))]
    pm=np.zeros(len(PSr),bool); np.logical_or.at(pm,LPr,mansch[LV]); sl=pm[LPr]; UVr[sl]=UVr[best]; TXr[sl]=TXr[best]
    ulr.foreach_set('uv',UVr.ravel()); rme.update()
    VCr=np.zeros((NR,3)); np.add.at(VCr,LV,TXr); VCr/=np.maximum(np.bincount(LV,minlength=NR),1)[:,None]
    print('ULT Manschette links in Hautfarbe: Punkte',int(mansch.sum()),'Flaechen',int(pm.sum()),'Texel',[round(float(x),3) for x in TXr[best]])
haut_r=(VCr[:,0]>.55)&(VCr[:,0]-VCr[:,2]>.10)&(VCr[:,2]/np.maximum(VCr[:,0],1e-3)<.84)&(VCr[:,1]/np.maximum(VCr[:,0],1e-3)<.89)
# ---- Hals (nur UltRest): Kragenschatten an der unteren Halskante. Flaechen ihres Kopfes (Etikett kopf) bis 2,5 cm ueber der Abrisskante, deren Texel
# nicht hautfarben sind (dunkelrote und graue Reste des Kimonokragens in der Textur), zeigen auf einen Hauttexel ihres Halses (wie die Manschette); Haare bleiben.
from mathutils.kdtree import KDTree
bmr_=bmesh.new(); bmr_.from_mesh(rme); nk2=np.array(ao.data.bones['neck'].head_local)
nahtv=np.array([v.index for v in bmr_.verts if v.is_boundary and 1.38<v.co.z<1.56 and np.hypot(v.co.x-nk2[0],v.co.y-nk2[1])<.11]); bmr_.free()
if len(nahtv):
    kdn_=KDTree(len(nahtv))
    for j,i in enumerate(nahtv): kdn_.insert(Vector(RP[i]),j)
    kdn_.balance(); dn_=np.array([kdn_.find(Vector(c))[2] for c in RP])
    rr_=np.hypot(RP[:,0]-nk2[0],RP[:,1]-nk2[1]); kopf_=ET_REST==KL['kopf']
    tx_haut=(TXr[:,0]>.55)&(TXr[:,0]-TXr[:,2]>.10)&(TXr[:,2]/np.maximum(TXr[:,0],1e-3)<.84)&(TXr[:,1]/np.maximum(TXr[:,0],1e-3)<.89)
    zone_=kopf_&(dn_<.025)&(RP[:,2]<1.56)&(rr_<.11)
    fz=np.zeros(len(PSr),bool); np.logical_or.at(fz,LPr,zone_[LV]); fk=np.ones(len(PSr),bool); np.logical_and.at(fk,LPr,kopf_[LV]); fb=np.zeros(len(PSr),bool); np.logical_or.at(fb,LPr,~tx_haut)
    schlecht=fz&fk&fb
    quelle=np.nonzero(kopf_[LV]&tx_haut&(dn_[LV]>.015)&(dn_[LV]<.045)&(RP[LV,2]<1.58)&(rr_[LV]<.11))[0]
    if schlecht.any() and len(quelle):
        medh=np.median(TXr[quelle],0); besth=quelle[np.argmin(np.linalg.norm(TXr[quelle]-medh,axis=1))]
        slh=schlecht[LPr]; UVr[slh]=UVr[besth]; TXr[slh]=TXr[besth]; ulr.foreach_set('uv',UVr.ravel()); rme.update()
        VCr=np.zeros((NR,3)); np.add.at(VCr,LV,TXr); VCr/=np.maximum(np.bincount(LV,minlength=NR),1)[:,None]
        haut_r=(VCr[:,0]>.55)&(VCr[:,0]-VCr[:,2]>.10)&(VCr[:,2]/np.maximum(VCr[:,0],1e-3)<.84)&(VCr[:,1]/np.maximum(VCr[:,0],1e-3)<.89)
        print('ULT Hals Kragenschatten in Hautfarbe: Flaechen',int(schlecht.sum()),'Quelle',len(quelle),'Texel',[round(float(x),3) for x in TXr[besth]])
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
# ---- Hals: an der Naht zu ihrem Hals (untere offene Kante von UltRest) die Farbe des MakeHuman-Halses an ihre Texturfarbe angleichen,
# nach unten weich auslaufend (7 cm; im Spiel ist die Albedo Haut_Ult * Farbe, farbe_an = 1). Nur abdunkeln/umtoenen (bis 35 %), Farbe bleibt <= 1.
bmr=bmesh.new(); bmr.from_mesh(rme); bmr.verts.ensure_lookup_table(); nkv=np.array(ao.data.bones['neck'].head_local)
naht=np.array([v.index for v in bmr.verts if v.is_boundary and 1.38<v.co.z<1.56 and np.hypot(v.co.x-nkv[0],v.co.y-nkv[1])<.11]); bmr.free()
if len(naht):
    hs_=np.nonzero(haut_r)[0]; kdh=KDTree(len(hs_))
    for j,i in enumerate(hs_): kdh.insert(Vector(RP[i]),j)
    kdh.balance()
    lin_=lambda c:np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
    nf=[]
    for i in naht:
        fz=[hs_[j] for _,j,d in kdh.find_range(Vector(RP[i]),.015)]
        nf.append(lin_(np.median(VCr[fz],0)) if len(fz)>=3 else np.full(3,np.nan))
    nf=np.array(nf); ok_=~np.isnan(nf[:,0]); naht=naht[ok_]; nf=nf[ok_]
    kdn=KDTree(len(naht))
    for j,i in enumerate(naht): kdn.insert(Vector(RP[i]),j)
    kdn.balance(); HL=lin_(np.array(HAUT))
    zone=np.nonzero(ist&(VC[:,2]>1.30)&(np.hypot(VC[:,0]-nkv[0],VC[:,1]-nkv[1])<.13))[0]
    kdm=KDTree(len(zone))
    for j,i in enumerate(zone): kdm.insert(Vector(VC[i]),j)
    kdm.balance(); kdm_idx=zone
    def abw(c_):
        a=[]
        for j,i in enumerate(naht):
            m=kdm_idx[kdm.find(Vector(RP[i]))[1]]; a.append(np.abs(HL*c_[m]-nf[j]).mean())
        return float(np.mean(a))
    vorher=abw(col)
    for i in zone:
        tr=kdn.find_n(Vector(VC[i]),4); d0=tr[0][2]
        if d0>.08: continue
        w_=np.array([1/(d+.004) for _,_,d in tr]); ziel=(np.array([nf[j] for _,j,_ in tr])*w_[:,None]).sum(0)/w_.sum()
        ratio=np.clip(ziel/np.maximum(HL*col[i],1e-4),.35,1.0/np.maximum(col[i],1e-4))
        col[i]=np.minimum(col[i]*(1+(ratio-1)*float(ssv(.07,.0,d0))),1.0)
    print('ULT Hals angeglichen: Naht',len(naht),'Zone',len(zone),'Abweichung Albedo an der Naht vorher',round(vorher,4),'nachher',round(abw(col),4),'Haut_Ult',HL.round(3),'Hals median',np.median(nf,0).round(3))
col[~ist]=1.0
ca=me.color_attributes.new(name='Farbe',type='FLOAT_COLOR',domain='POINT')
ca.data.foreach_set('color',np.c_[col,np.ones(NV)].ravel().astype(np.float32)); me.color_attributes.active_color=ca; me.update()
print('ULT Schattierung occ mittel',round(float(occ[ist].mean()),3),'max',round(float(occ.max()),3),'Rand',int(rand.sum()))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'flamme_ult.blend',compress=True)
print('ULT gespeichert')
