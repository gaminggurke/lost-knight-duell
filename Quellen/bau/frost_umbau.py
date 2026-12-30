# Umbau Frostschuetzin: eigenes Design statt der Vorlage. Aufruf:
#   blender -b -Y --python frost_umbau.py -- <work/frost> <vorschauordner> [stufe]
# Liest work/frost/frost_basis.blend (+ frost_bogen_test.npz), schreibt work/frost/frost_umbau.blend.
# 1. Entfernen: Hoerner, Ahoge, Glocke mit Knoten, Blume mit Schmuck, rote Quasten, Bogen (Faust bleibt).
# 2. Loecher schliessen: Scheibennetz je Lochrand, glatt (harmonisch) plus Kruemmung der Umgebung, eigene Texel im freien Atlasbereich.
# 3. Umfaerben (Haare silberweiss, Augen eisblau, Anzug nachtblau bis eisblau, Gold -> Silber, Stoffe eisblau/weiss) und Frostmuster,
#    siehe frost_umbau_farbe.py (Bereiche Haare/Haut/Netzstoff/Tuecher, Wolkenmotive ersetzt durch Schneeflocken).
import bpy, bmesh, sys, os, math, time, numpy as np
from mathutils import Vector, kdtree
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import netz, bild_lesen, bild_schreiben, abtasten, hsv, raster, zeichnen, ppm
arg=sys.argv[sys.argv.index('--')+1:]; W,VS=arg[0],arg[1]; STUFE=arg[2] if len(arg)>2 else 'alles'
os.makedirs(VS,exist_ok=True); T0=time.time()
def log(*a): print('[%5.1f]'%(time.time()-T0),*a,flush=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(W,'frost_basis.blend'))
o=bpy.data.objects['Frost']; me=o.data; mat=me.materials[0]
TEX={n.image.name.split('_')[0]:n.image for n in mat.node_tree.nodes if n.type=='TEX_IMAGE'}
C0=bild_lesen(TEX['Color']); O0=bild_lesen(TEX['ORM']); N0=bild_lesen(TEX['NormalGL']); TH,TW=C0.shape[:2]
co,no,F,UVt,L,P=netz(o); nv=len(co); x,y,z=co.T
E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
# Punktfarben, eingerueckt abgetastet (nicht in den Atlasfugen)
uvi=.7*UVt+.3*UVt.mean(1,keepdims=True); vc=np.zeros((nv,3)); vo=np.zeros((nv,3)); n_=np.zeros(nv)
np.add.at(vc,F.ravel(),abtasten(C0,uvi)[...,:3].reshape(-1,3)); np.add.at(vo,F.ravel(),abtasten(O0,uvi)[...,:3].reshape(-1,3)); np.add.at(n_,F.ravel(),1)
vc/=n_[:,None]; vo/=n_[:,None]; H_,S_,V_=hsv(vc)
def wachsen(m,n=1,erlaubt=None):
    m=m.copy()
    for _ in range(n):
        a=m[E[:,0]]|m[E[:,1]]; m2=m.copy(); m2[E[a].ravel()]=True
        m=m2 if erlaubt is None else (m|(m2&erlaubt))
    return m
def schrumpfen(m,n=1): return ~wachsen(~m,n)
def komp(m):
    e=E[m[E[:,0]]&m[E[:,1]]]; lab=np.where(m,np.arange(nv),-1); l2=np.arange(nv)
    while True:
        a0=l2[e[:,0]]; a1=l2[e[:,1]]; mm=np.minimum(a0,a1); new=l2.copy(); np.minimum.at(new,a0,mm); np.minimum.at(new,a1,mm)
        while True:
            nn=new[new]
            if (nn==new).all(): break
            new=nn
        if (new==l2).all(): break
        l2=new
    return np.where(m,l2,-1)
def teile(m,mind=1):
    lab=komp(m); u,c=np.unique(lab[lab>=0],return_counts=True); return [(lab==k) for k,cc in sorted(zip(u,c),key=lambda t:-t[1]) if cc>=mind]
gold=(H_>=22)&(H_<=62)&(S_>=.30)&(V_>=.25)
rot=((H_<12)|(H_>340))&(S_>=.60)&(V_>=.25)
weiss=(S_<.22)&(V_>.62)
blau=(H_>=195)&(H_<=250)&(S_>=.25)
KOPF=np.array([-.013,-.08,1.63]); dk=np.linalg.norm(co-KOPF,axis=1)
gesicht=(y<-.13)&(np.abs(x+.013)<.08)&(z>1.54)&(z<1.74)
WEG={}
# --- Bogen ---
bt=np.load(os.path.join(W,'frost_bogen_test.npz')); bogen=bt['bogen'].astype(bool); HL=bt['HL']; RK=float(bt['RAD'])
dh=np.linalg.norm(co-HL,axis=1)
def liniendist(p,c,d): q=p-c; return np.linalg.norm(q-np.outer(q@d,d),axis=1)
def segdist(p,a,b):
    q=b-a; t=np.clip(((p-a)@q)/(q@q),0,1); return np.linalg.norm(p-a-t[:,None]*q,axis=1)
nah=teile(bogen&(dh<RK+.05),3); nah.sort(key=lambda m:-m.sum())
arme=sorted(nah[:2],key=lambda m:-co[m][:,2].mean()); ach=[]
for m in arme:
    s_=m&(dh>RK)&(dh<RK+.03); n_=no[s_]; ew,ev=np.linalg.eigh(n_.T@n_); d=ev[:,0]; c_=co[s_].mean(0)
    if (HL-c_)@d<0: d=-d
    q=co[s_]-c_; t1=np.cross(d,[1.,0,0]); t1/=np.linalg.norm(t1); t2=np.cross(d,t1); X_=q@t1; Y_=q@t2
    sol=np.linalg.lstsq(np.stack([X_,Y_,np.ones_like(X_)],1),X_*X_+Y_*Y_,rcond=None)[0]; cx,cy=sol[0]/2,sol[1]/2; rr=float(np.sqrt(sol[2]+cx*cx+cy*cy))
    ach.append((c_+cx*t1+cy*t2,d,rr))
griff=np.zeros(nv,bool); br_=vc[:,2]-vc[:,0]; handschuh=(V_<.30)&(np.abs(br_)<.035)
for (c_,d,rr),(tfrei,tkern,lfrei) in zip(ach,[(.045,.06,.032),(.04,.055,.028)]):
    t_=(co-c_)@d; L__=liniendist(co,c_,d)
    g_=(dh<RK+.002)&(t_>-.01)&(((t_<tfrei)&(L__<lfrei))|((t_<tkern)&(L__<rr+.002))|((t_<tfrei)&(L__<.05)&~handschuh))
    griff|=g_; log('GRIFF Achse',c_.round(4),d.round(3),'r',round(rr,4),'Punkte',int(g_.sum()))
griff&=~bogen
sehne=np.zeros(nv,bool)
stuecke=[m for m in nah[2:] if m.sum()>=3]
if len(stuecke)>=2:
    s1=co[stuecke[0]].mean(0); s2=co[stuecke[1]].mean(0); dd=(s2-s1)/np.linalg.norm(s2-s1)
    kand=bogen&(dh>RK)&(dh<RK+.35)&(liniendist(co,s1,dd)<.008)
    for _ in range(3):
        pc=co[kand].mean(0); _,_,vt=np.linalg.svd(co[kand]-pc,full_matrices=False); dd=vt[0]
        ld=liniendist(co,pc,dd); kand=bogen&(dh>RK)&(dh<RK+.35)&(ld<.005)
    rs=float(np.percentile(ld[kand],90)); sehne=(dh<RK+.002)&(ld<rs+.003)
    log('SEHNE Punkt',pc.round(3),'Richtung',dd.round(3),'Radius',round(rs,4),'Punkte',int(sehne.sum()),'Stuetzpunkte',int(kand.sum()))
WEG['bogen']=wachsen(bogen|griff|sehne,1)
# --- Hoerner ---
hf=((((H_>=285)|(H_<=28))&(S_>=.18)&(V_<=.85))|(V_<.14))&(dk<.2)&(z>1.60)&~gesicht&~blau
hn=teile(hf,150); WEG['hoerner']=wachsen(schrumpfen(wachsen(np.any(hn,0) if hn else hf&False,2),2),2); log('HOERNER Teile',[int(m.sum()) for m in hn])
# --- Ahoge: was duenn ueber der Kopfkalotte steht ---
haarfarbe=(H_>=190)&(H_<=255)&(S_>=.12)
ah=teile((z>1.757)&(np.abs(x+.013)<.06)&(y>-.22)&(y<.08),5)
ahm=np.any(ah,0) if ah else np.zeros(nv,bool)
WEG['ahoge']=wachsen(ahm,2,erlaubt=(z>1.738)&haarfarbe); log('AHOGE Teile',[(int(m.sum()),co[m].min(0).round(3).tolist(),co[m].max(0).round(3).tolist()) for m in ah])
# --- Blume mit Schmuck und Quaste (rechte Schlaefe) ---
bl=teile(weiss&(z>1.60)&(x<-.05)&(dk<.17)&~gesicht,25); log('BLUME Teile',[(int(m.sum()),co[m].mean(0).round(3).tolist()) for m in bl])
blm=np.zeros(nv,bool)
if bl:
    fc=co[bl[0]].mean(0); blm=bl[0]|((np.linalg.norm(co-fc,axis=1)<.05)&(gold|weiss|rot)&~blau)
    for m in teile(rot&(np.linalg.norm(co-fc,axis=1)<.14)&(z<fc[2]+.01),15): blm|=m
    for m in teile((gold|rot|weiss)&~blau&(np.linalg.norm(co-fc,axis=1)<.12)&(x<-.04),10):
        if (wachsen(m,3)&blm).any(): blm|=m
haar2=(H_>=195)&(H_<=255)&(S_>=.18)
if bl:
    reg_=(np.linalg.norm(co-fc,axis=1)<.12)&(x<-.06)&(z<fc[2]+.02)&~gesicht&~haar2
    for _ in range(5):
        neu_=np.zeros(nv,bool)
        for m in teile(reg_&~blm,4):
            if (wachsen(m,2)&blm).any(): neu_|=m
        if not neu_.any(): break
        blm|=neu_
    hh_=(np.linalg.norm(co-fc,axis=1)<.12)&(x<-.06)&~gesicht&~blm
    Hh=H_[hh_]; log('BLUME Kette Punkte',int(blm.sum()),'Rest-Farbtoene',np.histogram(Hh,bins=[0,30,60,120,180,200,215,230,245,260,290,330,361])[0].tolist())
WEG['blume']=wachsen(schrumpfen(wachsen(blm,2),2),2)
# --- Glocke mit Knoten am Kragen ---
gk=teile(gold&(x>-.08)&(x<.06)&(y<-.12)&(z>1.36)&(z<1.535),80); log('GLOCKE Teile',[(int(m.sum()),co[m].mean(0).round(3).tolist()) for m in gk])
gm=np.any(gk,0) if gk else np.zeros(nv,bool)
if gk:
    lo_=co[gm].min(0)-.005; hi_=co[gm].max(0)+.005; zc_=co[gm][:,2].mean()
    haut=(H_<=45)&(S_>=.10)&(S_<=.55)&(V_>.42)
    box=(co>=lo_).all(1)&(co<=hi_).all(1)&(z<zc_)&~haut
    for m in teile(box,3):
        if (wachsen(m,2)&gm).any(): gm|=m
    log('GLOCKE mit Rand',int(gm.sum()))
WEG['glocke']=wachsen(schrumpfen(wachsen(gm,3),3),2)
# --- rote Quasten an Schultern und Hueften (mit Perle/Schnur bis 1,2 cm darueber) ---
qm=np.zeros(nv,bool); ql=[]
for m in teile(rot&~WEG['bogen']&~WEG['blume']&~WEG['hoerner'],15):
    c=co[m].mean(0)
    if (c[2]>1.1 and c[2]<1.45 and abs(c[0])>.12) or (c[2]>.85 and c[2]<1.15 and .03<abs(c[0])<.26 and c[1]<-.04):
        top=co[m][:,2].max(); g=wachsen(m,3,erlaubt=(z<top+.012)&(gold|rot)); qm|=g; ql.append((int(m.sum()),int(g.sum()),c.round(3).tolist()))
log('QUASTEN',ql); WEG['quasten']=wachsen(schrumpfen(wachsen(qm,2),2),1)
weg=np.any(list(WEG.values()),0)
for k,m in WEG.items(): log('WEG',k,int(m.sum()))
np.save(os.path.join(VS,'weg.npy'),weg)
# Vorschau der Auswahl
def vor(name,ansichten,farbe=None,cc=None,FF=None,UV=None,tex=None):
    cc=co if cc is None else cc; FF=F if FF is None else FF; rows=[]
    for m_,g_,b_ in ansichten:
        r=[zeichnen(cc,FF,b_,mitte=m_,groesse=g_,res=(380,380),tex=tex,UVt=UV)] if tex is not None else []
        if farbe is not None: r.append(zeichnen(cc,FF,b_,mitte=m_,groesse=g_,res=(380,380),vfarbe=farbe))
        r.append(zeichnen(cc,FF,b_,mitte=m_,groesse=g_,res=(380,380),flach=True)); rows.append(np.concatenate(r,0))
    ppm(os.path.join(VS,name+'.ppm'),np.concatenate(rows,1))
ANS=[((-.21,-.09,1.27),.14,(-.3,-1,.1)),((.20,-.05,1.27),.14,(.3,-1,.1)),((.41,-.14,1.13),.16,(1,-.3,.1)),((.41,-.14,1.13),.16,(-.2,-.5,-1)),((-.01,-.08,1.66),.36,(0,-1,.15)),((-.01,-.08,1.66),.36,(-1,-.2,.2)),((-.01,-.08,1.66),.36,(1,-.2,.2)),((-.01,-.08,1.68),.36,(0,.3,1)),
     ((-.01,-.17,1.45),.2,(0,-1,.1)),((-.21,-.08,1.30),.24,(-.3,-1,.1)),((.21,-.06,1.30),.24,(.3,-1,.1)),((0,-.16,1.0),.34,(0,-1,0)),((.41,-.14,1.13),.24,(0,-1,.1)),((.41,-.14,1.13),.24,(.2,-.3,1))]
NAH=[((-.12,-.13,1.64),.13,(-1,-.6,.2)),((-.12,-.13,1.64),.13,(-.3,-1,.1)),((-.02,-.17,1.43),.15,(0,-1,.1)),((-.02,-.17,1.43),.15,(.2,-1,-.5)),
     ((.10,-.21,1.07),.12,(0,-1,0)),((-.09,-.27,1.06),.14,(0,-1,0)),((.43,-.14,1.16),.10,(.3,-.5,1)),((.43,-.14,1.16),.10,(0,-1,.3)),((.40,-.14,1.09),.10,(0,-.3,-1)),
     ((.07,-.07,1.70),.15,(1,.2,.5)),((-.10,-.08,1.70),.15,(-1,.2,.5)),((-.23,-.12,1.27),.12,(-.3,-1,0)),((.19,-.04,1.27),.12,(.5,-1,0))]
kf=vc.copy(); kf[weg]=(0,1,0); kf[griff]=(0,.3,1); kf[sehne]=(1,1,0)
if STUFE=='auswahl': vor('auswahl',NAH,farbe=kf)
log('AUSWAHL fertig')
if STUFE=='auswahl': raise SystemExit

# ================= 2. Loeschen und Loecher schliessen =================
from mathutils.geometry import delaunay_2d_cdt
assert (P==np.arange(len(P))).all()
log('Eigene Normalen im Netz',me.has_custom_normals)
bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table(); uvl=bm.loops.layers.uv.active
OL=bm.verts.layers.int.new('orig'); FL=bm.faces.layers.int.new('flick')
for v in bm.verts: v[OL]=v.index
for f in bm.faces: f[FL]=-1
bmesh.ops.delete(bm,geom=[bm.faces[i] for i in np.where(weg[F].any(1))[0]],context='FACES')
def arrays(bm):
    bm.verts.ensure_lookup_table(); bm.verts.index_update(); bm.faces.ensure_lookup_table(); vv=np.array([v.co[:] for v in bm.verts]); ff=np.array([[v.index for v in f.verts] for f in bm.faces]); return vv,ff
def inseln_bm(bm,mind):
    vv,ff=arrays(bm); n=len(vv); e=np.concatenate([ff[:,[0,1]],ff[:,[1,2]],ff[:,[2,0]]]); lab=np.arange(n)
    while True:
        a0=lab[e[:,0]]; a1=lab[e[:,1]]; mm=np.minimum(a0,a1); new=lab.copy(); np.minimum.at(new,a0,mm); np.minimum.at(new,a1,mm)
        while True:
            nn=new[new]
            if (nn==new).all(): break
            new=nn
        if (new==lab).all(): break
        lab=new
    u,inv,c=np.unique(lab,return_inverse=True,return_counts=True); klein=c[inv]<mind
    return [bm.verts[i] for i in np.where(klein)[0]], len(u)
for runde in range(30):
    kl,ni=inseln_bm(bm,400)
    bad=[v for v in bm.verts if sum(1 for e in v.link_edges if e.is_boundary)>2]
    ohr=[v for v in bm.verts if len(v.link_faces)==1 and any(e.is_boundary for e in v.link_edges)]
    lose=[v for v in bm.verts if not v.link_faces]
    if runde%3==0 or (not kl and not bad and not ohr): log('AUFRAEUMEN Runde',runde,'kleine Inseln-Punkte',len(kl),'Inseln',ni,'Problem-Punkte',len(bad),'Ohren',len(ohr))
    if lose: bmesh.ops.delete(bm,geom=lose,context='VERTS')
    if not kl and not bad and not ohr: break
    if kl: bmesh.ops.delete(bm,geom=kl,context='VERTS')
    wf={f for v in bad+ohr if v.is_valid for f in v.link_faces}
    if wf: bmesh.ops.delete(bm,geom=list(wf),context='FACES')
def loops_holen(bm):
    nxt={}
    for e in bm.edges:
        if e.is_boundary:
            f=e.link_faces[0]
            for l in f.loops:
                if l.edge==e: a=l.vert; b=l.link_loop_next.vert; break
            nxt[b]=a
    out=[]; seen=set()
    for v0 in list(nxt):
        if v0 in seen: continue
        Lp=[v0]; seen.add(v0); v=nxt[v0]
        while v is not v0 and v not in seen and v in nxt: Lp.append(v); seen.add(v); v=nxt[v]
        if v is v0: out.append(Lp)
        else: log('RAND offen',len(Lp))
    return out
LOOPS=loops_holen(bm); log('LOECHER',len(LOOPS),'Randpunkte',sum(len(l) for l in LOOPS))
def einfach(U):
    n=len(U); a=U; b=np.roll(U,-1,0)
    def ori(p,q,r): return (q[...,0]-p[...,0])*(r[...,1]-p[...,1])-(q[...,1]-p[...,1])*(r[...,0]-p[...,0])
    A1=a[:,None]; A2=b[:,None]; B1=a[None]; B2=b[None]
    X=(ori(A1,A2,B1)*ori(A1,A2,B2)<0)&(ori(B1,B2,A1)*ori(B1,B2,A2)<0)
    ii=np.arange(n); dd=np.abs(ii[:,None]-ii[None,:]); X&=(dd>1)&(dd<n-1)
    return not X.any()
def segabst(G,a,b):
    d=b-a; L2=(d*d).sum(1)+1e-30; out=np.full(len(G),np.inf)
    for k in range(0,len(G),1500):
        g=G[k:k+1500]; t=np.clip(((g[:,None,:]-a[None])*d[None]).sum(2)/L2[None],0,1)
        q=a[None]+t[...,None]*d[None]; out[k:k+1500]=np.sqrt(((g[:,None,:]-q)**2).sum(2)).min(1)
    return out
def innenpunkte(U,s):
    lo=U.min(0); hi=U.max(0); hs=s*math.sqrt(3)/2; G=[]
    for k,yy in enumerate(np.arange(lo[1]+hs/2,hi[1],hs)):
        xs=np.arange(lo[0]+(s/2 if k%2 else s/4),hi[0],s); G.append(np.stack([xs,np.full(len(xs),yy)],1))
    if not G: return np.zeros((0,2))
    G=np.concatenate(G)
    if not len(G): return G
    a=U; b=np.roll(U,-1,0); inn=np.zeros(len(G),bool); dy=b[:,1]-a[:,1]; dy=np.where(np.abs(dy)<1e-30,1e-30,dy)
    for k in range(0,len(G),1500):
        g=G[k:k+1500]; yi=g[:,1:2]; xi=g[:,0:1]
        cond=(a[None,:,1]>yi)!=(b[None,:,1]>yi); xint=a[None,:,0]+(yi-a[None,:,1])*(b[None,:,0]-a[None,:,0])/dy[None]
        inn[k:k+1500]=((cond&(xi<xint)).sum(1)%2)==1
    G=G[inn]
    if len(G): G=G[segabst(G,a,b)>.6*s]
    return G
def biharm(n,nI,tri,ring_e,fixw,c1=True):
    """Bilaplace=0 fuer nI innere Punkte. Indizes 0..n-1 Rand, n..n+nI-1 innen, ab n+nI Ring 1 (fest)."""
    k=fixw.shape[1]; nR=fixw.shape[0]-n; rows=n+nI; M_=rows+nR
    ep=np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]); ep=np.unique(np.sort(ep,1),axis=0)
    pr=[ep[:,0],ep[:,1]]; pc=[ep[:,1],ep[:,0]]
    if c1 and len(ring_e): pr.append(ring_e[:,0]); pc.append(ring_e[:,1])
    r_=np.concatenate(pr); c_=np.concatenate(pc); kp=r_<rows; key=np.unique(r_[kp]*M_+c_[kp]); r_=key//M_; c_=key%M_
    deg=np.bincount(r_,minlength=rows).astype(float); w_=1/np.maximum(deg[r_],1)
    Ar=np.concatenate([r_,np.arange(rows)]); Ac=np.concatenate([c_,np.arange(rows)]); Aw=np.concatenate([w_,-np.ones(rows)])
    o_=np.argsort(Ar,kind='stable'); Ar,Ac,Aw=Ar[o_],Ac[o_],Aw[o_]
    st=np.searchsorted(Ar,np.arange(rows)); en=np.searchsorted(Ar,np.arange(rows),'right')
    sel=(Ar>=n)&(Ac<rows); i1=Ar[sel]-n; j1=Ac[sel]; w1=Aw[sel]; cnt=en[j1]-st[j1]
    offs=np.repeat(st[j1],cnt)+np.arange(cnt.sum())-np.repeat(np.cumsum(cnt)-cnt,cnt)
    Mb=np.zeros((nI,M_)); np.add.at(Mb,(np.repeat(i1,cnt),Ac[offs]),np.repeat(w1,cnt)*Aw[offs])
    vals=np.zeros((M_,k)); vals[:n]=fixw[:n]; vals[rows:]=fixw[n:]; fix=np.r_[np.arange(n),np.arange(rows,M_)]
    return np.linalg.solve(Mb[:,n:rows],-Mb[:,fix]@vals[fix])
def ringkanten(Lp,nI):
    idx={v:i for i,v in enumerate(Lp)}; ring={}; re_=[]; n=len(Lp)
    for i,v in enumerate(Lp):
        for e in v.link_edges:
            w=e.other_vert(v)
            if w in idx: re_.append((i,idx[w])); continue
            if w not in ring: ring[w]=n+nI+len(ring)
            re_.append((i,ring[w]))
    return np.array(re_,dtype=np.int64).reshape(-1,2),(np.array([w.co[:] for w in ring]) if ring else np.zeros((0,3)))
def rahmen(nrm):
    t1=np.cross(nrm,[0,0,1.]) if abs(nrm[2])<.9 else np.cross(nrm,[1.,0,0]); t1/=np.linalg.norm(t1); return t1,np.cross(nrm,t1)
def ringpunkte(Lp,k=6):
    """Punkte der Umgebung (Ringe 1..k ausserhalb des Lochs), ohne Flickenflaechen"""
    seen=set(Lp); front=list(Lp); out=[]; tief=[]
    for r in range(k):
        nf=[]
        for w in front:
            for e in w.link_edges:
                u_=e.other_vert(w)
                if u_ in seen: continue
                seen.add(u_)
                if any(g[FL]<0 for g in u_.link_faces): nf.append(u_); out.append(u_.co[:]); tief.append(r+1)
        front=nf
    return np.array(out).reshape(-1,3),np.array(tief)
def quad_fit(uu,vv,hh,w0=None):
    A=np.stack([uu*uu,uu*vv,vv*vv,uu,vv,np.ones_like(uu)],1); w=np.ones(len(uu)) if w0 is None else w0.copy()
    for it in range(6):
        sw=np.sqrt(w); cq=np.linalg.lstsq(A*sw[:,None],hh*sw,rcond=None)[0]; r=hh-A@cq
        s_=1.4826*np.median(np.abs(r))+1e-5; w=(w0 if w0 is not None else 1)/(1+(r/(2*s_))**2)
    return cq,float(np.sqrt(np.average(r**2,weights=w)))
def qwert(cq,uu,vv): return np.stack([uu*uu,uu*vv,vv*vv,uu,vv,np.ones_like(uu)],1)@cq
def flicken_hoehe(Lp,nrm,c1=False):
    n=len(Lp); Pb=np.array([v.co[:] for v in Lp]); c=Pb.mean(0)
    seg=np.linalg.norm(np.roll(Pb,-1,0)-Pb,axis=1); s=float(np.clip(np.median(seg),.0008,.006))
    t1,t2=rahmen(nrm); U=np.stack([(Pb-c)@t1,(Pb-c)@t2],1)
    sa=.5*np.sum(U[:,0]*np.roll(U[:,1],-1)-np.roll(U[:,0],-1)*U[:,1])
    if sa<=0 or not einfach(U): return None
    G=innenpunkte(U,s) if n>3 else np.zeros((0,2)); UV2=np.concatenate([U,G]) if len(G) else U
    try: vo_,eo_,fo_,ov,oe,of=delaunay_2d_cdt([Vector((float(p[0]),float(p[1]))) for p in UV2],[(i,(i+1)%n) for i in range(n)],[list(range(n))],1,1e-12,True)
    except Exception as ex: log('CDT Fehler',ex); return None
    if len(vo_)!=len(UV2) or any(len(o_)!=1 for o_ in ov): return None
    fo_=[f_ for f_ in fo_]
    if any(len(f_)!=3 for f_ in fo_): return None
    perm=np.array([o_[0] for o_ in ov]); T=perm[np.array(fo_)]
    if len(T)!=n+2*len(G)-2: log('CDT Dreiecke',len(T),'erwartet',n+2*len(G)-2); return None
    a_=UV2[T[:,1]]-UV2[T[:,0]]; b_=UV2[T[:,2]]-UV2[T[:,0]]; cr=a_[:,0]*b_[:,1]-a_[:,1]*b_[:,0]; T[cr<0]=T[cr<0][:,[0,2,1]]
    nI=len(G); X=np.zeros((0,3)); info=''
    if nI:
        hb=(Pb-c)@nrm
        if c1:
            re_,R1=ringkanten(Lp,nI); fixw=np.concatenate([hb,(R1-c)@nrm])[:,None]; hI=biharm(n,nI,T,re_,fixw,True)[:,0]
        else:
            Pr,tf=ringpunkte(Lp,6); qp=np.concatenate([Pb,Pr]); uu=(qp-c)@t1; vv=(qp-c)@t2; hh=(qp-c)@nrm
            Rr=float(np.linalg.norm(U,axis=1).max()); ok=(np.abs(hh)<1.5*Rr+.005)
            cq,rq=quad_fit(uu[ok],vv[ok],hh[ok])
            lam=np.abs(np.linalg.eigvalsh(np.array([[2*cq[0],cq[1]],[cq[1],2*cq[2]]]))).max()
            if not np.isfinite(rq) or rq>.25*Rr or lam*Rr>1.5:
                hI=biharm(n,nI,T,np.zeros((0,2),np.int64),hb[:,None],False)[:,0]; info='platte'
            else:
                qI=qwert(cq,G[:,0],G[:,1]); qb=qwert(cq,U[:,0],U[:,1])
                rI=biharm(n,nI,T,np.zeros((0,2),np.int64),(hb-qb)[:,None],False)[:,0]; hI=qI+rI; info='quadrik'
            info+=' rq %.4f kR %.2f'%(rq,lam*Rr)
        X=c+G[:,0:1]*t1+G[:,1:2]*t2+hI[:,None]*nrm
    return dict(T=T,X=X,Q=UV2,art='hoehe',info=info)
def kandidaten(n0,n1):
    out=[n0,n1]; t1,t2=rahmen(n0)
    for ang in (20,40,60):
        a=math.radians(ang)
        for k in range(8):
            ph=2*math.pi*k/8; d=math.cos(a)*n0+math.sin(a)*(math.cos(ph)*t1+math.sin(ph)*t2); out.append(d/np.linalg.norm(d))
    return out
def zipper(Oi,a,Ii,b):
    na,nb=len(Oi),len(Ii); a0=a[0]; a=a-a0; b=(b-a0)%(2*np.pi)
    j0=int(np.argmin(np.minimum(b,2*np.pi-b))); Ii=np.roll(Ii,-j0); b=np.roll(b,-j0).copy()
    if b[0]>np.pi: b[0]-=2*np.pi
    for k in range(1,nb):
        while b[k]<b[k-1]: b[k]+=2*np.pi
    t=[]; i=j=0
    while i<na or j<nb:
        an=a[i+1] if i+1<na else 2*np.pi; bn=b[j+1] if j+1<nb else b[0]+2*np.pi
        if i<na and (j>=nb or an<=bn): t.append((Oi[i],Oi[(i+1)%na],Ii[j%nb])); i+=1
        else: t.append((Oi[i%na],Ii[(j+1)%nb],Ii[j%nb])); j+=1
    return t
def flicken_scheibe(Lp,c1=True):
    n=len(Lp); Pb=np.array([v.co[:] for v in Lp])
    seg=np.linalg.norm(np.roll(Pb,-1,0)-Pb,axis=1); S=seg.sum(); sb=np.r_[0,np.cumsum(seg)[:-1]]; th=2*np.pi*sb/S
    lm=seg.mean(); R=S/(2*np.pi); K=max(1,int(round(R/lm)))
    Q=[np.stack([np.cos(th),np.sin(th)],1)]; ring=[(np.arange(n),th)]; nid=n
    for k in range(K-1,0,-1):
        nk=int(round(n*k/K))
        if nk<4: break
        ph=2*np.pi*(np.arange(nk)+.5*(k%2))/nk; Q.append(k/K*np.stack([np.cos(ph),np.sin(ph)],1)); ring.append((np.arange(nid,nid+nk),ph)); nid+=nk
    tri=[]
    for (Oi,a),(Ii,b) in zip(ring[:-1],ring[1:]): tri+=zipper(Oi,a,Ii,b)
    Q.append(np.zeros((1,2))); cidx=nid; Oi,a=ring[-1]
    for i in range(len(Oi)): tri.append((Oi[i],Oi[(i+1)%len(Oi)],cidx))
    Q=np.concatenate(Q); T=np.array(tri); nI=len(Q)-n
    re_,R1=ringkanten(Lp,nI); X=biharm(n,nI,T,re_,np.concatenate([Pb,R1]),c1)
    return dict(T=T,X=X,Q=Q*R,art='scheibe')
def aufraeumen(tag):
    for runde in range(30):
        kl,ni=inseln_bm(bm,400)
        bad=[v for v in bm.verts if sum(1 for e in v.link_edges if e.is_boundary)>2]
        ohr=[v for v in bm.verts if len(v.link_faces)==1 and any(e.is_boundary for e in v.link_edges)]
        lose=[v for v in bm.verts if not v.link_faces]
        if lose: bmesh.ops.delete(bm,geom=lose,context='VERTS')
        if not kl and not bad and not ohr: break
        if kl: bmesh.ops.delete(bm,geom=kl,context='VERTS')
        wf={f for v in bad+ohr if v.is_valid for f in v.link_faces}
        if wf: bmesh.ops.delete(bm,geom=list(wf),context='FACES')
    log('AUFRAEUMEN',tag,'Runden',runde)
def loch_fuellen(Lp,pid):
    n=len(Lp); Pb=np.array([v.co[:] for v in Lp]); c=Pb.mean(0)
    Av=np.cross(Pb-c,np.roll(Pb,-1,0)-c).sum(0)/2; an=np.linalg.norm(Av)
    nn=Vector((0,0,0))
    for v in Lp:
        for f in v.link_faces: nn+=f.normal*f.calc_area()
    nn=np.array(nn.normalized()[:]); nrm0=Av/an if an>1e-12 else nn
    erg=None
    if n==3:
        t1,t2=rahmen(nrm0); erg=dict(T=np.array([[0,1,2]]),X=np.zeros((0,3)),Q=np.stack([(Pb-c)@t1,(Pb-c)@t2],1),art='dreieck')
    else:
        for k_,nrm in enumerate(kandidaten(nrm0,nn)):
            erg=flicken_hoehe(Lp,nrm)
            if erg is not None:
                T_=erg['T']; ee=np.concatenate([T_[:,[0,1]],T_[:,[1,2]],T_[:,[2,0]]]); ee=ee[(ee[:,0]<n)&(ee[:,1]<n)]
                ee=ee[(np.abs(ee[:,0]-ee[:,1])!=1)&(np.abs(ee[:,0]-ee[:,1])!=n-1)]
                if any(bm.edges.get((Lp[i],Lp[j])) is not None for i,j in ee): erg=None; continue
                erg['kand']=k_; nrm0=nrm; break
        if erg is None: erg=flicken_scheibe(Lp)
    nvs=[bm.verts.new(p) for p in erg['X']]; allv=list(Lp)+nvs; fs=[]
    for t_ in erg['T']:
        try:
            f=bm.faces.new([allv[i] for i in t_]); f.smooth=True; f[FL]=pid; f.material_index=0; fs.append(f)
        except ValueError: pass
    for f in fs: f.normal_update()
    for v in Lp:
        for f in v.link_faces: f.normal_update()
    return dict(id=pid,faces=fs,verts=allv,n=n,Q=erg['Q'],art=erg['art'],mitte=c,nrm=nrm0,R=float(np.linalg.norm(Pb-c,axis=1).max()),info=erg.get('info',''),kand=erg.get('kand',-1))
def bewerten(fl):
    fl['faces']=[f for f in fl['faces'] if f.is_valid]
    fset=set(fl['faces']); kn=0; kmin=1.; rk=1.; schlechte=set(); Lp=fl['verts'][:fl['n']]; n=fl['n']
    for f in fl['faces']:
        for e in f.edges:
            if len(e.link_faces)!=2: continue
            a_,b_=e.link_faces
            if a_ in fset and b_ in fset:
                d_=a_.normal.dot(b_.normal); kmin=min(kmin,d_)
                if d_<.3: kn+=1
    for i in range(n):
        if not (Lp[i].is_valid and Lp[(i+1)%n].is_valid): continue
        e=bm.edges.get((Lp[i],Lp[(i+1)%n]))
        if e is None or len(e.link_faces)!=2: continue
        a_,b_=e.link_faces; pf_,of_=(a_,b_) if a_ in fset else (b_,a_)
        d_=pf_.normal.dot(of_.normal); rk=min(rk,d_)
        if d_<.5: schlechte.add(of_)
    fl['knicke']=kn; fl['kmin']=kmin; fl['randknick']=rk; fl['schlechte']=schlechte
    return kn==0 and fl['art']!='scheibe'
for vr in range(4):
    LOOPS=loops_holen(bm); wegk=set()
    for Lp in LOOPS:
        n=len(Lp); Pb=np.array([v.co[:] for v in Lp]); c=Pb.mean(0); Av=np.cross(Pb-c,np.roll(Pb,-1,0)-c).sum(0)/2; an=np.linalg.norm(Av)
        if an<1e-12: continue
        nr_=Av/an
        for i in range(n):
            e=bm.edges.get((Lp[i],Lp[(i+1)%n]))
            if e is None: continue
            for f in e.link_faces:
                if f[FL]<0 and np.dot(f.normal[:],nr_)<-.3: wegk.add(f)
    log('VORLAUF',vr,'umgeklappte Randflaechen',len(wegk))
    if not wegk: break
    bmesh.ops.delete(bm,geom=list(wegk),context='FACES'); aufraeumen('Vorlauf'); bm.normal_update()
FLICKEN=[]; pid=0
for runde in range(3):
    LOOPS=loops_holen(bm)
    if not LOOPS: break
    neu=[]
    for Lp in LOOPS: neu.append(loch_fuellen(Lp,pid)); pid+=1
    bm.normal_update()
    weg_f=set(); nschlecht=0
    for fl in neu:
        ok=bewerten(fl)
        if ok or runde==2: FLICKEN.append(fl); continue
        nschlecht+=1
        if fl['art']=='scheibe' or fl['knicke']:
            for v in fl['verts'][:fl['n']]:
                for f in v.link_faces:
                    if f[FL]<0: weg_f.add(f)
        bmesh.ops.delete(bm,geom=fl['faces'],context='FACES')
    log('RUNDE',runde,'Loecher',len(LOOPS),'gut',len(neu)-nschlecht,'neu versuchen',nschlecht,'Randflaechen weg',len(weg_f))
    if not nschlecht: break
    weg_f=[f for f in weg_f if f.is_valid]
    if weg_f: bmesh.ops.delete(bm,geom=weg_f,context='FACES')
    aufraeumen('nach Runde %d'%runde)
bm.normal_update(); arten={}; schlecht=0
for fl in FLICKEN:
    fl['faces']=[f for f in fl['faces'] if f.is_valid]; bewerten(fl); arten[fl['art']]=arten.get(fl['art'],0)+1
    if fl['knicke'] or fl['randknick']<.5: schlecht+=1
    log('FLICKEN',fl['id'],fl['art'],fl['info'],'kand',fl['kand'],'n',fl['n'],'Dreiecke',len(fl['faces']),'R',round(fl['R'],4),'Mitte',fl['mitte'].round(3).tolist(),'Knicke',fl['knicke'],'min',round(fl['kmin'],2),'Rand min',round(fl['randknick'],2))
# Bandglaettung: Flicken plus zwei Ringe Umgebung, dritter Ring fest
fv=set(v for fl in FLICKEN for f in fl['faces'] for v in f.verts)
r1={w for v in fv for e in v.link_edges for w in (e.other_vert(v),) if w not in fv}
r2={w for v in r1 for e in v.link_edges for w in (e.other_vert(v),) if w not in fv and w not in r1}
r3={w for v in r2 for e in v.link_edges for w in (e.other_vert(v),) if w not in fv and w not in r1 and w not in r2}
beweg=list(fv|r1|r2); alle=beweg+list(r3); ix_={v:i for i,v in enumerate(alle)}; nb_=len(beweg)
ee=np.array([(ix_[v],ix_[e.other_vert(v)]) for v in beweg for e in v.link_edges if e.other_vert(v) in ix_])
Xs=np.array([v.co[:] for v in alle]); deg_=np.bincount(ee[:,0],minlength=len(alle)).astype(float)
for it in range(10):
    for lam_ in (.5,-.53):
        sm=np.zeros_like(Xs); np.add.at(sm,ee[:,0],Xs[ee[:,1]]); Lx=sm/np.maximum(deg_[:,None],1)-Xs
        Xs[:nb_]+=lam_*Lx[:nb_]
for i,v in enumerate(beweg): v.co=Xs[i]
bm.normal_update(); log('BANDGLAETTUNG Punkte',nb_)
for fl in FLICKEN: bewerten(fl)
log('NACH GLAETTUNG Flicken mit Knicken',sum(1 for fl in FLICKEN if fl['knicke']),'Rand min',round(min(fl['randknick'] for fl in FLICKEN),2))
offen=sum(1 for e in bm.edges if e.is_boundary); mehr=sum(1 for e in bm.edges if len(e.link_faces)>2)
log('NACH FUELLEN offene Kanten',offen,'mehrfach',mehr,'Punkte',len(bm.verts),'Dreiecke',len(bm.faces),'Arten',arten,'Flicken mit Knicken',schlecht)# ================= 3. Texel fuer die Flicken =================
bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
au=np.array([[l[uvl].uv[:] for l in f.loops] for f in bm.faces if f[FL]<0])
ys_,xs_,_,_=raster(au,TW,TH); belegt=np.zeros((TH,TW),bool); belegt[ys_,xs_]=True
for _ in range(3):
    b2=belegt.copy(); b2[1:]|=belegt[:-1]; b2[:-1]|=belegt[1:]; b2[:,1:]|=belegt[:,:-1]; b2[:,:-1]|=belegt[:,1:]; belegt=b2
log('ATLAS belegt',round(belegt.mean(),3))
C1=C0.copy(); O1=O0.copy(); N1=N0.copy()
def median_farbe(v):
    seen={v}; front=[v]; ids=[]
    for rr in range(5):
        nf=[]
        for w in front:
            for e in w.link_edges:
                u_=e.other_vert(w)
                if u_ in seen: continue
                seen.add(u_)
                if all(g[FL]<0 for g in u_.link_faces):
                    nf.append(u_)
                    if rr>=1: ids.append(u_[OL])
        front=nf
    if not ids: return None,None
    return np.median(vc[ids],0),np.median(vo[ids],0)
platz_fehlt=0
for fl in FLICKEN:
    fl['faces']=[f for f in fl['faces'] if f.is_valid]
    if not fl['faces']: continue
    keep=[i for i,v in enumerate(fl['verts']) if v.is_valid]; vs=[fl['verts'][i] for i in keep]; Q=fl['Q'][keep]; n=sum(1 for i in keep if i<fl['n'])
    idx={v:k for k,v in enumerate(vs)}
    a2=0; a3n=0
    for v in vs[:n]:
        for f in v.link_faces:
            if f[FL]>=0: continue
            uv_=np.array([l[uvl].uv[:] for l in f.loops])*[TW,TH]; p3=np.array([l.vert.co[:] for l in f.loops])
            a2+=abs(np.cross(uv_[1]-uv_[0],uv_[2]-uv_[0]))/2; a3n+=np.linalg.norm(np.cross(p3[1]-p3[0],p3[2]-p3[0]))/2
    dens=math.sqrt(a2/max(a3n,1e-12))
    ii=np.pad(np.cumsum(np.cumsum(belegt,0,dtype=np.int32),1,dtype=np.int32),((1,0),(1,0)))
    for versuch in range(8):
        lo_=Q.min(0); ext=(Q.max(0)-lo_)*dens; sw,sh_=int(math.ceil(ext[0]))+8,int(math.ceil(ext[1]))+8
        Bx=ii[sh_:,sw:]-ii[:-sh_,sw:]-ii[sh_:,:-sw]+ii[:-sh_,:-sw]; frei=np.argwhere(Bx==0)
        if len(frei): break
        dens*=.75
    if not len(frei): platz_fehlt+=1; log('KEIN PLATZ fuer Flicken',fl['id']); continue
    y0,x0=frei[len(frei)//2]; belegt[y0:y0+sh_,x0:x0+sw]=True
    uvq=np.stack([(x0+4+(Q[:,0]-lo_[0])*dens)/TW,(y0+4+(Q[:,1]-lo_[1])*dens)/TH],1)
    for f in fl['faces']:
        for l in f.loops: l[uvl].uv=uvq[idx[l.vert]]
    mf=[median_farbe(v) for v in vs[:n]]; okc=[m_ for m_ in mf if m_[0] is not None]
    if not okc: continue
    mc=np.mean([m_[0] for m_ in okc],0); mo=np.mean([m_[1] for m_ in okc],0)
    wc=np.zeros((len(vs),8))
    for k,(a_,b_) in enumerate(mf): wc[k,:3]=a_ if a_ is not None else mc; wc[k,3]=1; wc[k,4:7]=b_ if b_ is not None else mo; wc[k,7]=1
    tri=np.array([[idx[v] for v in f.verts] for f in fl['faces']])
    if len(vs)>n:
        Qi=Q[n:]; nb=np.concatenate([np.argmin(((Qi[k:k+1500,None,:]-Q[None,:n])**2).sum(2),1) for k in range(0,len(Qi),1500)]); wc[n:]=wc[nb]
        e=np.unique(np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),1),axis=0); deg=np.bincount(e.ravel(),minlength=len(vs)).astype(float)
        for _ in range(25):
            sm=np.zeros_like(wc); np.add.at(sm,e[:,0],wc[e[:,1]]); np.add.at(sm,e[:,1],wc[e[:,0]]); wc[n:]=sm[n:]/np.maximum(deg[n:,None],1)
    ry,rx,rt,rb=raster(uvq[tri],TW,TH); val=(rb[:,:,None]*wc[tri[rt]]).sum(1)
    C1[ry,rx]=val[:,:4]; O1[ry,rx]=val[:,4:]; N1[ry,rx]=(.5,.5,1.,1.)
    msk=np.zeros((sh_,sw),bool); ly=ry-y0; lx=rx-x0; okk=(ly>=0)&(ly<sh_)&(lx>=0)&(lx<sw); msk[ly[okk],lx[okk]]=True
    for _ in range(4):
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
            src=np.roll(msk,(dy,dx),(0,1)); neu=src&~msk; yy,xx=np.nonzero(neu)
            C1[y0+yy,x0+xx]=C1[y0+yy-dy,x0+xx-dx]; O1[y0+yy,x0+xx]=O1[y0+yy-dy,x0+xx-dx]; N1[y0+yy,x0+xx]=N1[y0+yy-dy,x0+xx-dx]; msk|=neu
log('FLICKEN-TEXEL fertig, ohne Platz:',platz_fehlt)
bm.to_mesh(me); bm.free(); me.update()
co,no,F,UVt,L,P=netz(o); nv=len(co); log('NETZ NEU V',nv,'T',len(F))
# Zwischenstand fuer schnelle Farb-Versuche (frost_umbau_farbe.py)
_tmpz=os.path.join(VS,'nachgeo.neu.npz')
with open(_tmpz,'wb') as _f: np.savez(_f,co=co,no=no,F=F,UVt=UVt,C1=C1.astype(np.float16),O1=O1.astype(np.float16),N1=N1.astype(np.float16),C0=C0.astype(np.float16),O0=O0.astype(np.float16))
os.replace(_tmpz,os.path.join(VS,'nachgeo.npz')); log('ZWISCHENSTAND nachgeo.npz')
if STUFE=='cache': raise SystemExit
if STUFE in ('geo','alles'):
    vor('nach_fuellen',ANS,cc=co,FF=F,UV=UVt,tex=C1)
    alt=np.load(os.path.join(VS,'netz.npz')); coA=alt['co']; FA=alt['F']; UVA=alt['UVt']
    rows=[]
    for m_,g_,b_ in NAH:
        rows.append(np.concatenate([zeichnen(coA,FA,b_,mitte=m_,groesse=g_,res=(300,300),tex=C0,UVt=UVA),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(300,300),tex=C1,UVt=UVt),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(300,300),flach=True)],0))
    ppm(os.path.join(VS,'nah_vergleich.ppm'),np.concatenate(rows,1))
    gal=[]
    for fl in FLICKEN:
        m_=fl['mitte']; nn=fl['nrm']; g_=max(.05,3*fl['R'])
        gal.append(np.concatenate([zeichnen(co,F,nn,mitte=m_,groesse=g_,res=(240,240),tex=C1,UVt=UVt),zeichnen(co,F,nn,mitte=m_,groesse=g_,res=(240,240),flach=True)],0))
    while len(gal)%8: gal.append(np.full_like(gal[0],.82))
    ppm(os.path.join(VS,'flicken.ppm'),np.concatenate([np.concatenate(gal[i:i+8],1) for i in range(0,len(gal),8)],0))
    log('VORSCHAU nach_fuellen')
if STUFE=='geo': raise SystemExit
# ================= 4. Umfaerben und Frostmuster (frost_umbau_farbe.py) =================
from frost_umbau_farbe import umfaerben
FINFO={}
C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=FINFO)
# ================= 5. Texturen schreiben, Material, speichern =================
def neues_bild(name,A,vorbild):
    if name in bpy.data.images: bpy.data.images.remove(bpy.data.images[name])
    img=bpy.data.images.new(name,TW,TH,alpha=True); img.colorspace_settings.name=vorbild.colorspace_settings.name
    bild_schreiben(img,A); pfad=os.path.join(VS,name+'.png'); img.filepath_raw=pfad; img.file_format='PNG'; img.save(); img.pack(); img.filepath_raw='//'+name+'.png'; return img
alt_bilder=dict(TEX)
NB={'Color':neues_bild('Frost_Farbe',C2,alt_bilder['Color']),'ORM':neues_bild('Frost_ORM',O2,alt_bilder['ORM']),'NormalGL':neues_bild('Frost_Normal',N2,alt_bilder['NormalGL'])}
for nd in mat.node_tree.nodes:
    if nd.type=='TEX_IMAGE':
        k=nd.image.name.split('_')[0] if nd.image.name.split('_')[0] in NB else None
        if k: nd.image=NB[k]
for im in alt_bilder.values():
    if im.users==0: bpy.data.images.remove(im)
mat.name='Frost_Material'
for a in ('orig','flick'):
    if a in me.attributes: me.attributes.remove(me.attributes[a])
log('BILDER',[(i.name,i.colorspace_settings.name,i.packed_file is not None) for i in bpy.data.images])
# Vorschau CPU: vorne, hinten, Seite, Kopf (alt/neu)
alt=np.load(os.path.join(VS,'netz.npz')); coA=alt['co']; FA=alt['F']; UVA=alt['UVt']
co,no,F,UVt,L,P=netz(o)
VW=[((0,0,.9),1.9,(0,-1,0)),((0,0,.9),1.9,(0,1,0)),((0,0,.9),1.9,(1,0,0)),((0,0,.9),1.9,(.62,-.78,.1))]
rows=[]
for m_,g_,b_ in VW:
    rows.append(np.concatenate([zeichnen(coA,FA,b_,mitte=m_,groesse=g_,res=(420,560),tex=C0,UVt=UVA),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,560),tex=C2,UVt=UVt)],0))
ppm(os.path.join(VS,'umbau_ganz.ppm'),np.concatenate(rows,1))
KV=[((-.01,-.10,1.58),.30,(0,-1,.05)),((-.01,-.10,1.55),.42,(-.6,-1,.1)),((0,0,1.1),.7,(0,-1,0)),((0,0,1.1),.7,(0,1,0)),((-.33,-.15,.62),.40,(0,-1,0)),((.36,-.10,1.08),.32,(.3,-1,0)),((0,-.17,1.12),.26,(0,-1,0))]
rows=[]
for m_,g_,b_ in KV:
    rows.append(np.concatenate([zeichnen(coA,FA,b_,mitte=m_,groesse=g_,res=(420,420),tex=C0,UVt=UVA),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,420),tex=C2,UVt=UVt)],0))
ppm(os.path.join(VS,'umbau_nah.ppm'),np.concatenate(rows,1))
log('VORSCHAU fertig')
if STUFE=='vorschau': raise SystemExit
ziel=os.path.join(W,'frost_umbau.blend'); tmp=os.path.join(W,'frost_umbau.neu.blend')
bpy.ops.wm.save_as_mainfile(filepath=tmp,compress=True)
os.replace(tmp,ziel); log('GESPEICHERT',ziel,os.path.getsize(ziel))
