# Schritt 3 (Flammenschuetzin): Schnitte, Aermel/Bogen/Sehne entfernen, Loecher schliessen, HandR und ZugR, Skelett (Namen wie Ritterin/Daemonin),
# Gewichte, Haarketten (windverwehtes Haar in haengende Ruhelage gedreht) und Rockketten. Aufruf: blender -b -Y --python flamme_rig.py -- <work/flamme>
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
W=sys.argv[sys.argv.index('--')+1:][0]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from flamme_masse import J,L,K
bpy.ops.wm.open_mainfile(filepath=W+'flamme_basis.blend'); sc=bpy.context.scene; o=bpy.data.objects['Flamme']; me=o.data
lab=np.load(W+'teile.npz')['lab'].copy(); col=np.load(W+'farbe.npy').astype(float)
nv0=len(me.vertices); co0=np.empty(nv0*3); me.vertices.foreach_get('co',co0); co0=co0.reshape(-1,3)
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
def seg(P,a,b): q=b-a; t=np.clip(((P-a)@q)/(q@q),0,1); return np.linalg.norm(P-a-t[:,None]*q,axis=1)
def beinab(P,s): return np.minimum.reduce([seg(P,J['hip'+s],J['knee'+s]),seg(P,J['knee'+s],J['ank'+s]),seg(P,J['ank'+s],J['toe'+s])])
# --- 1. Nachbesserung: rotes Aermelfutter unter dem Rocksaum gehoert zum Aermel (oder zum Strumpfband am Bein)
m=np.where((lab==K['rock'])&(co0[:,2]<.895))[0]
if len(m):
    P=co0[m]; bR,bL=beinab(P,'R'),beinab(P,'L'); bein=np.minimum(bR,bL)<.095
    lab[m]=np.where(bein,np.where(bR<bL,K['beinR'],K['beinL']),np.where(P[:,0]<0,K['aermelR'],K['aermelL']))
    print('ROCK unter Saum',len(m),'zum Bein',int(bein.sum()))
# Griffstueck des Bogens in der Faust (war als Hand markiert) gehoert zum Bogen und faellt mit ihm weg
from flamme_masse import BOGEN_Z,BOGEN_X
BPL=np.stack([np.array(BOGEN_X),np.full(len(BOGEN_Z),-.025),np.array(BOGEN_Z)],1); dbz=np.full(nv0,9.)
for a,b in zip(BPL[:-1],BPL[1:]): dbz=np.minimum(dbz,seg(co0,a,b))
R0,G0,B0=col.T; haut0=(R0>.55)&(G0>.35)&(B0>.25)&(R0>=G0)&(G0>=B0)&(R0-B0>.08)&((R0-B0)/np.maximum(R0,1e-3)<.5)
m=(lab==K['handL'])&~haut0&(dbz<.020); lab[m]=K['bogen']; print('GRIFF in der Faust zum Bogen',int(m.sum()))
lab0=lab.copy()
# Kollisionsfeld fuer die Haengelage der Haare (aus dem unveraenderten Koerper samt alten Aermeln): je (x,z)-Zelle vorderstes/hinterstes y
HX0,HZ0,HD=-.64,.20,.01; NXH,NZH=int(1.28/HD)+1,int(1.32/HD)+1
kb=~np.isin(lab0,[K['haare'],K['bogen'],K['sehne']]); P=co0[kb]; ix=np.round((P[:,0]-HX0)/HD).astype(int); iz=np.round((P[:,2]-HZ0)/HD).astype(int); ok=(ix>=0)&(ix<NXH)&(iz>=0)&(iz<NZH)
YF=np.full((NXH,NZH),np.inf); YB=np.full((NXH,NZH),-np.inf); np.minimum.at(YF,(ix[ok],iz[ok]),P[ok,1]); np.maximum.at(YB,(ix[ok],iz[ok]),P[ok,1])
for _ in range(2):
    F2,B2=YF.copy(),YB.copy()
    for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)): F2=np.minimum(F2,np.roll(np.roll(YF,dx,0),dz,1)); B2=np.maximum(B2,np.roll(np.roll(YB,dx,0),dz,1))
    YF,YB=F2,B2
# --- 2. Schnitte zwischen Teilen, die sich getrennt bewegen
nf=len(me.polygons); fv=np.empty(nf*3,np.int32); me.polygons.foreach_get('vertices',fv); fv=fv.reshape(-1,3)
a_,b_,c_=lab[fv].T; fl=np.where(b_==c_,b_,a_); CUT=set()
def cut(n,*q):
    for p in q: CUT.add((K[n],K[p])); CUT.add((K[p],K[n]))
cut('haare','armR','armL','rumpf','rock','beinR','beinL','handR','handL'); cut('kopf','armR','armL','handR','handL')
cut('rock','beinR','beinL','armR','armL','handR','handL'); cut('handR','rumpf','beinR','beinL','armR','haare','kopf'); cut('handL','rumpf','beinL','beinR','armL','kopf')
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table(); ll=bm.faces.layers.int.new('lab'); lc=bm.verts.layers.float_vector.new('col0'); uvl=bm.loops.layers.uv.active
li=bm.verts.layers.int.new('alt')
for i,v in enumerate(bm.verts): v[lc]=col[i]; v[li]=i
for f in bm.faces: f[ll]=int(fl[f.index])
sp=[]
for ed in bm.edges:
    if len(ed.link_faces)!=2: continue
    p,q=ed.link_faces[0][ll],ed.link_faces[1][ll]
    if p==q: continue
    mz=(ed.verts[0].co.z+ed.verts[1].co.z)/2; pr={p,q}; k=(p,q) in CUT
    if pr=={K['beinR'],K['beinL']} and mz<.95: k=True
    if pr in ({K['armR'],K['rumpf']},{K['armL'],K['rumpf']}) and mz<1.36: k=True
    if pr=={K['rock'],K['rumpf']} and mz<1.04: k=True
    if k: sp.append(ed)
bmesh.ops.split_edges(bm,edges=sp); print('SCHNITT Kanten',len(sp))
# --- 3. Aermel, Bogen und Sehne entfernen (die Aermel entstehen in flamme_aermel.py neu, der Bogen in flamme_bogen.py)
weg={K['aermelR'],K['aermelL'],K['bogen'],K['sehne']}
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f[ll] in weg],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# --- 4. offene rechte Hand als eigenes Stueck
def stueck(faces):
    b2=bmesh.new(); vm={}
    lu2=b2.loops.layers.uv.new('UVMap'); lc2=b2.verts.layers.float_vector.new('col0')
    for f in faces:
        vs=[]
        for v in f.verts:
            if v not in vm: nv_=b2.verts.new(v.co); nv_[lc2]=v[lc]; vm[v]=nv_
            vs.append(vm[v])
        g=b2.faces.new(vs); g.smooth=True
        for l2,l1 in zip(g.loops,f.loops): l2[lu2].uv=l1[uvl].uv
    return b2
hf=[f for f in bm.faces if f[ll]==K['handR']]; hb=stueck(hf); bmesh.ops.delete(bm,geom=hf,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# --- 5. Loecher schliessen: echte Randschleifen (am Punkt durch den Flaechenfaecher gehen), Raender glaetten, Kappen aus Ringen mit leichter Woelbung
def randschleifen(b):
    seen=set(); out=[]
    for e0 in b.edges:
        if not e0.is_boundary or e0 in seen: continue
        L0=e0.link_loops[0]; Lc=L0; vs=[]; ok=True
        while True:
            seen.add(Lc.edge); vs.append(Lc.link_loop_next.vert); cur=Lc.link_loop_prev; n_=0
            while not cur.edge.is_boundary:
                cur=cur.link_loop_radial_next.link_loop_prev; n_+=1
                if n_>500: ok=False; break
            if not ok: break
            Lc=cur
            if Lc==L0 or len(vs)>20000: break
        if ok and len(vs)>=3: out.append((vs,L0))
    return out
def raender_glaetten(b,runden=12):
    nah=[]
    for v in b.verts:
        q=[e.other_vert(v) for e in v.link_edges if e.is_boundary]
        if len(q)==2: nah.append((v,q))
    for _ in range(runden):
        p_=[(v,v.co*.5+(q[0].co+q[1].co)*.25) for v,q in nah]
        for v,p in p_: v.co=p
_img=next(i for i in bpy.data.images if i.name.startswith('Color_')); PXT=np.empty(_img.size[0]*_img.size[1]*_img.channels,np.float32); _img.pixels.foreach_get(PXT); PXT=PXT.reshape(_img.size[1],_img.size[0],_img.channels)[:,:,:3]
def fuellen(b,lay,uvlay,lcol,lalt,log=''):
    raender_glaetten(b); gr=randschleifen(b); nf_=0; info=[]
    for vs,L0 in gr:
        P=np.array([v.co[:] for v in vs]); C=P.mean(0); ln=float(np.linalg.norm(np.diff(np.r_[P,P[:1]],axis=0),axis=1).sum())
        fn_=[f for v in vs for f in v.link_faces]; nn=sum((f.normal for f in fn_),Vector()); nn=np.array(nn.normalized()[:]) if nn.length>1e-9 else np.zeros(3)
        R_=float(np.linalg.norm(P-C,axis=1).mean()); KR=int(np.clip(R_/.018,1,5)); dom=.12*R_
        ref=min((l_ for v in vs for l_ in v.link_loops),key=lambda l_:np.linalg.norm(np.array(l_.vert.co[:])-C))
        ringe=[vs]
        for k in range(1,KR):
            t=k/KR; Q=P+(C-P)*t+nn*dom*np.sin(t*np.pi/2)
            for _ in range(6): Q=.5*Q+.25*(np.roll(Q,1,0)+np.roll(Q,-1,0))
            rv=[]
            for q in Q:
                v_=b.verts.new(Vector(q.tolist())); v_[lcol]=ref.vert[lcol]; v_[lalt]=-1; rv.append(v_)
            ringe.append(rv)
        cv=b.verts.new(Vector((C+nn*dom).tolist())); cv[lcol]=ref.vert[lcol]; cv[lalt]=-1; neu_=[]
        for k in range(len(ringe)):
            A_=ringe[k]; n=len(A_)
            for i in range(n):
                a_,b2=A_[i],A_[(i+1)%n]
                try:
                    if k<len(ringe)-1: B_=ringe[k+1]; f1=b.faces.new((a_,b2,B_[(i+1)%n],B_[i]))
                    else: f1=b.faces.new((a_,b2,cv))
                except ValueError: continue
                neu_.append(f1)
        ns_=set(neu_); alt_l=[next((l_ for l_ in v.link_loops if l_.face not in ns_),ref) for v in vs]
        # Handloecher (Griff des Bogens): Deckel einfarbig in Hautfarbe (Farbe direkt aus der Textur am UV gepruefet)
        if lay is not None:
            hl_=[l_.face[lay] for l_ in alt_l]; HANDLAB=(K['handL'],K['handR'])
            if sum(q in HANDLAB for q in hl_)>len(hl_)//2:
                def tex_haut(l_):
                    u,v=l_[uvlay].uv; c=PXT[int(v*PXT.shape[0])%PXT.shape[0],int(u*PXT.shape[1])%PXT.shape[1]]
                    return c[0]>.55 and c[1]>.35 and c[2]>.25 and c[0]>=c[1]>=c[2] and c[0]-c[2]>.08 and (c[0]-c[2])/max(c[0],1e-3)<.5
                seen_=set(vs); fr=list(vs); hs_=[]
                for _ in range(10):
                    nf2=[]
                    for v in fr:
                        for e in v.link_edges:
                            w=e.other_vert(v)
                            if w not in seen_: seen_.add(w); nf2.append(w)
                    fr=nf2; hs_+=[l_ for v in fr for l_ in v.link_loops if l_.face not in ns_ and l_.face[lay] in HANDLAB and tex_haut(l_)]
                    if len(hs_)>20: break
                if hs_:
                    hc_=np.array([l_.vert.co[:] for l_ in hs_]); h1_=hs_[int(np.argmin(np.linalg.norm(hc_-C,axis=1)))]; alt_l=[h1_]*len(vs); print('  Handloch Hautdeckel',len(vs),'Farbe',[round(float(q),2) for q in PXT[int(h1_[uvlay].uv[1]*PXT.shape[0])%PXT.shape[0],int(h1_[uvlay].uv[0]*PXT.shape[1])%PXT.shape[1]]])
        for f1 in neu_:
            c1=np.array(f1.calc_center_median()[:]); r_=alt_l[int(np.argmin(np.linalg.norm(P-c1,axis=1)))]
            if lay is not None: f1[lay]=r_.face[lay]
            f1.smooth=True
            for l_ in f1.loops: l_[uvlay].uv=r_[uvlay].uv
        nf_+=len(neu_); info.append(round(ln,2))
    print('LOECHER',log,'Schleifen',len(gr),'Flaechen neu',nf_,'Laengen',sorted(info,reverse=True)[:14])
    rest=[e for e in b.edges if e.is_boundary]; falsch=sum(1 for e in b.edges if len(e.link_faces)==2 and e.link_loops[0].vert==e.link_loops[1].vert); print('  noch offene Kanten',len(rest),'Kanten mit falscher Windung',falsch)
for v in bm.verts: pass
fuellen(bm,ll,uvl,lc,li,'Koerper')
hl=hb.faces.layers.int.new('lab'); hli=hb.verts.layers.int.new('alt'); fuellen(hb,hl,hb.loops.layers.uv.active,hb.verts.layers.float_vector['col0'],hli,'HandR')
# --- 6. Koerper zurueckschreiben, Punktdaten neu
bm.verts.ensure_lookup_table(); nv=len(bm.verts)
vl=np.zeros(nv,int); colr=np.zeros((nv,3)); alt=np.zeros(nv,int)
for i,v in enumerate(bm.verts):
    q=[f[ll] for f in v.link_faces]; vl[i]=max(set(q),key=q.count) if q else 0; colr[i]=v[lc]; alt[i]=v[li] if v[li]>=0 else -1
bm.to_mesh(me); bm.free(); me.validate(); print('KOERPER Punkte',len(me.vertices),'Flaechen',len(me.polygons))
nv=len(me.vertices); assert nv==len(vl)
co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); x,y,z=co.T
# HandR als Objekt
hm=bpy.data.meshes.new('HandR'); hb.to_mesh(hm); hb.free(); hm.materials.append(me.materials[0]); ho=bpy.data.objects.new('HandR',hm); sc.collection.objects.link(ho)
for p in hm.polygons: p.use_smooth=True
# --- 7. Zugfaust rechts: linke Faust (ohne Bogen, Loecher zu) gespiegelt ans rechte Handgelenk
fi=np.where(vl==K['handL'])[0]; fset=set(fi.tolist())
bmf=bmesh.new(); bmf.from_mesh(me); bmf.faces.ensure_lookup_table()
bmesh.ops.delete(bmf,geom=[f for f in bmf.faces if not all(v.index in fset for v in f.verts)],context='FACES'); bmesh.ops.delete(bmf,geom=[v for v in bmf.verts if not v.link_faces],context='VERTS')
WR,WL=Vector(J['wrR']),Vector(J['wrL']); HRd=(Vector(J['haR'])-WR).normalized(); HLd=(Vector(J['haL'])-WL).normalized()
m2=Matrix.Diagonal((-1,1,1)); r2=(m2@HLd).rotation_difference(HRd).to_matrix()
FC=sum((v.co for v in bmf.verts),Vector())/len(bmf.verts)
for v in bmf.verts: v.co=WR+r2@(m2@(v.co-WL))
bmesh.ops.reverse_faces(bmf,faces=bmf.faces[:]); zm=bpy.data.meshes.new('ZugR'); bmf.to_mesh(zm); bmf.free(); zm.materials.append(me.materials[0])
zo=bpy.data.objects.new('ZugR',zm); sc.collection.objects.link(zo)
for p in zm.polygons: p.use_smooth=True
print('ZUGFAUST Punkte',len(zm.vertices),'Mitte links',[round(c,3) for c in FC],'rechts',[round(c,3) for c in WR+r2@(m2@(FC-WL))])
# --- 8. Skelett
bones=[]
def bn(n,h,t,p): bones.append((n,np.array(h,float),np.array(t,float),p))
bn('root',(0,0,0),(0,0,.2),None); bn('hips',J['pel'],J['wai'],'root'); bn('spine',J['wai'],J['che'],'hips'); bn('chest',J['che'],J['nec'],'spine'); bn('neck',J['nec'],J['hea'],'chest'); bn('head',J['hea'],J['top'],'neck')
for s in 'RL':
    bn('clav'+s,J['cl'+s],J['sh'+s],'chest'); bn('upperarm'+s,J['sh'+s],J['el'+s],'clav'+s); bn('forearm'+s,J['el'+s],J['wr'+s],'upperarm'+s); bn('hand'+s,J['wr'+s],J['ha'+s],'forearm'+s)
    bn('thigh'+s,J['hip'+s],J['knee'+s],'hips'); bn('shin'+s,J['knee'+s],J['ank'+s],'thigh'+s); bn('foot'+s,J['ank'+s],J['toe'+s],'shin'+s)
bn('zugR',J['wrR'],J['haR'],'handR')
W_={}
def add(n,idx,w): W_.setdefault(n,np.zeros(nv))[idx]+=w
def chain(idx,names,pts,bl,first=None):
    P=co[idx]; best=np.full(len(P),1e9); S=np.zeros(len(P)); acc=0; brk=[]
    for i in range(len(pts)-1):
        a,b=pts[i],pts[i+1]; d=b-a; ln=np.linalg.norm(d); t=(P-a)@d/ln
        tt=np.clip(t,0 if i else -9,ln if i<len(pts)-2 else 9); di=np.linalg.norm(P-a-tt[:,None]*d/ln,axis=1); m=di<best; best[m]=di[m]; S[m]=acc+tt[m]; acc+=ln; brk.append(acc)
    rem=np.ones(len(P))
    if first: w=ss((S+bl)/(2*bl)); add(first,idx,1-w); rem=w
    for i,n in enumerate(names):
        if i<len(names)-1: w=ss((S-brk[i]+bl)/(2*bl)); add(n,idx,rem*(1-w)); rem=rem*w
        else: add(n,idx,rem)
def down(zs,idx,wt,pref,n,zb,h=.045):
    rem=wt.copy()
    for j in range(n):
        if j<n-1: w=ss((zb[j+1]+h-zs)/(2*h)); add(f'{pref}_{j}',idx,rem*(1-w)); rem=rem*w
        else: add(f'{pref}_{j}',idx,rem)
I=lambda n: np.where(vl==K[n])[0]
i=I('rumpf'); zz=z[i]; w1=ss((zz-1.04)/.10); w2=ss((zz-1.19)/.13); w3=ss((zz-1.42)/.05)
add('hips',i,1-w1); add('spine',i,w1*(1-w2)); add('chest',i,w1*w2*(1-w3)); add('neck',i,w1*w2*w3)
for s in 'RL':
    chain(I('arm'+s),['upperarm'+s],[J['sh'+s],J['el'+s]],.032,'clav'+s)
    chain(I('bein'+s),['thigh'+s,'shin'+s,'foot'+s],[J['hip'+s],J['knee'+s],J['ank'+s],J['toe'+s]],.042,'hips')
add('handL',I('handL'),1.)
ko=I('kopf'); wn=ss((z[ko]-1.45)/.07); wn[np.abs(x[ko])>.10]=1; add('head',ko,wn); add('neck',ko,1-wn)
# --- 9. Haare: Ketten rund um den Kopf
hi_=I('haare'); hx,hy,hz=co[hi_].T; HC=(0.0,.03)
ang=np.arctan2(hx-HC[0],hy-HC[1]); al=ang[hz<1.28]; NK=9; ctr=np.quantile(al,np.linspace(.05,.95,NK))
for _ in range(40):
    q=np.abs(al[:,None]-ctr).argmin(1); ctr=np.array([al[q==k].mean() if (q==k).any() else ctr[k] for k in range(NK)])
ctr=np.sort(ctr); ctr=np.concatenate(([[-2.45]] if ctr[0]>-2.1 else [])+[ctr]+([[2.45]] if ctr[-1]<2.1 else [])); ZB=[1.50,1.35,1.20,1.05,.90,.75,.60,.45]; near=np.abs(ang[:,None]-ctr).argmin(1); HCH=[]
for k in range(len(ctr)):
    pts=[]
    for j,zz in enumerate(ZB):
        m=(near==k)&(np.abs(hz-zz)<.05)
        if m.sum()>25: p=co[hi_][m].mean(0); pts.append(np.r_[p[:2],zz])
        elif j==0: pts.append(np.array([HC[0]+.10*np.sin(ctr[k]),HC[1]+.10*np.cos(ctr[k]),zz]))
        else: break
    if len(pts)<2: pts.append(pts[0]-[0,0,.12])
    HCH.append(np.array(pts))
print('HAAR Winkel',np.degrees(ctr).round(),'Punkte',[len(p) for p in HCH])
wh=ss((hz-1.44)/.12); add('head',hi_,wh); sgm=np.maximum(np.gradient(ctr)*.45,.12); aw=np.exp(-((ang[:,None]-ctr)/sgm)**2/2)+1e-9; aw[aw<aw.max(1,keepdims=True)*.12]=0; aw/=aw.sum(1,keepdims=True)
for k in range(len(ctr)): down(hz,hi_,(1-wh)*aw[:,k],f'haar{k}',len(HCH[k])-1,ZB)
# --- 10. Rock: 16 Ketten rund um die Huefte (0 = vorn, + = links)
ri=I('rock'); cx,cy=0.0,-.045; N=16; an=np.arctan2(x[ri]-cx,-(y[ri]-cy)); st=2*np.pi/N; ZR=[1.09,1.0,.91]; RC=[]
for k in range(N):
    c0=k*st; da=(an-c0+np.pi)%(2*np.pi)-np.pi; m0=np.abs(da)<st*.6; pts=[]
    for j,zz in enumerate(ZR):
        m=m0&(np.abs(z[ri]-zz)<.045); r=np.hypot(x[ri][m]-cx,y[ri][m]-cy).mean() if m.sum()>25 else None
        if r is None: r=.16+.03*j
        pts.append(np.array([cx+r*np.sin(c0),cy-r*np.cos(c0),zz]))
    RC.append(np.array(pts))
    for j in range(len(pts)-1): bn(f'rock{k}_{j}',pts[j],pts[j+1],'hips' if j==0 else f'rock{k}_{j-1}')
    wa=np.clip(1-np.abs(da)/st,0,1); wr=ss((1.09-z[ri])/.09); down(z[ri],ri,wa*wr,f'rock{k}',len(pts)-1,ZR)
add('hips',ri,1-ss((1.09-z[ri])/.09)); print('ROCK Radien',[round(float(np.hypot(p[-1][0]-cx,p[-1][1]-cy)),3) for p in RC])
# --- 11. Haengelage der Haarketten: Seil mit Schwerkraft, Koerper als Hoehenfeld (vorn/hinten)
def feld(p,vorn):
    i_=int(round((p[0]-HX0)/HD)); k_=int(round((p[2]-HZ0)/HD))
    if not (0<=i_<NXH and 0<=k_<NZH) or not np.isfinite(YF[i_,k_]) or p[2]>1.47: return p
    f_,b_=YF[i_,k_]-.014,YB[i_,k_]+.016
    if f_<p[1]<b_: p=p.copy(); p[1]=f_ if vorn else b_
    return p
HQ=[]
for k,P in enumerate(HCH):
    vorn=abs(ctr[k])>2.0; n=len(P)
    if n<2: HQ.append(P.copy()); continue
    U=4; F=np.array([P[j]+(P[j+1]-P[j])*t for j in range(n-1) for t in np.arange(U)/U]+[P[-1]]); l=np.linalg.norm(np.diff(F,axis=0),axis=1); Q=F.copy()
    for it in range(500):
        Q[1:,2]-=.006
        for j in range(1,len(Q)):
            d=Q[j]-Q[j-1]; Q[j]=Q[j-1]+d/max(np.linalg.norm(d),1e-9)*l[j-1]; Q[j]=feld(Q[j],vorn)
    for j in range(1,len(Q)): d=Q[j]-Q[j-1]; Q[j]=Q[j-1]+d/max(np.linalg.norm(d),1e-9)*l[j-1]
    HQ.append(Q[::U].copy())
print('HAAR haengend Enden',[tuple(np.round(q[-1],2)) for q in HQ])
for k in range(len(ctr)):
    for j in range(len(HQ[k])-1): bn(f'haar{k}_{j}',HQ[k][j],HQ[k][j+1],'head' if j==0 else f'haar{k}_{j-1}')
# --- 12. Glaetten, 4 Knochen je Punkt
nm=[b[0] for b in bones if b[0] in W_]; M=np.stack([W_.get(n,np.zeros(nv)) for n in nm],1).astype(np.float32); print('OHNE GEWICHT',int((M.sum(1)<1e-4).sum()))
leer=M.sum(1)<1e-4
if leer.any(): # Reste (z.B. Fuellstuecke ohne Teil): naechster gewichteter Punkt
    from mathutils.kdtree import KDTree
    gi=np.where(~leer)[0]; kt=KDTree(len(gi))
    for n_,g_ in enumerate(gi): kt.insert(co[g_],n_)
    kt.balance()
    for q in np.where(leer)[0]: M[q]=M[gi[kt.find(co[q])[1]]]
M/=np.maximum(M.sum(1,keepdims=True),1e-6)
e=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2)
src=np.r_[e[:,0],e[:,1]]; dst=np.r_[e[:,1],e[:,0]]; od=np.argsort(src,kind='stable'); src=src[od]; dst=dst[od]; us,st0=np.unique(src,return_index=True); deg=np.diff(np.r_[st0,len(src)])
fix=(vl==K['handL'])|(vl==K['kopf'])
for it in range(14):
    A=np.add.reduceat(M[dst],st0,axis=0)/deg[:,None]; Mn=M.copy(); Mn[us]=.5*M[us]+.5*A; Mn[fix]=M[fix]; M=Mn
od=np.argsort(-M,1)[:,:4]; T=np.zeros_like(M); np.put_along_axis(T,od,np.take_along_axis(M,od,1),1); T[T<.01]=0; T/=np.maximum(T.sum(1,keepdims=True),1e-6)
# --- 13. Haare in die Haengelage verformen (lineare Hautverformung mit den Haargewichten)
BI={n:j for j,n in enumerate(nm)}; RT={}
for k in range(len(ctr)):
    for j in range(len(HQ[k])-1):
        a0,a1=Vector(HCH[k][j]),Vector(HCH[k][j+1]); b0,b1=Vector(HQ[k][j]),Vector(HQ[k][j+1])
        R=(a1-a0).rotation_difference(b1-b0).to_matrix(); Rn=np.array(R); RT[f'haar{k}_{j}']=(Rn,np.array(b0)-Rn@np.array(a0))
hv=np.where(T[:,[BI[n] for n in RT if n in BI]].sum(1)>1e-4)[0]; neu=co[hv]*T[hv][:,[j for n,j in BI.items() if n not in RT]].sum(1)[:,None]
for n,(Rn,t) in RT.items():
    if n in BI: neu+=T[hv,BI[n]][:,None]*(co[hv]@Rn.T+t)
d_=np.linalg.norm(neu-co[hv],axis=1); print('HAAR verschoben',len(hv),'Punkte, Weg Mittel',d_.mean().round(3),'max',d_.max().round(3))
co[hv]=neu; me.vertices.foreach_set('co',co.ravel()); me.update()
# --- 14. Gruppen, Armature
for j,n in enumerate(nm):
    g=o.vertex_groups.new(name=n); w=np.round(T[:,j],2)
    for v in np.unique(w):
        if v>0: g.add(np.where(w==v)[0].tolist(),float(v),'REPLACE')
ad=bpy.data.armatures.new('Skelett'); ao=bpy.data.objects.new('Skelett',ad); sc.collection.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for n,h,t,p in bones:
    b=ad.edit_bones.new(n); b.head=h; b.tail=t
    if p: b.parent=ad.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')
for ob in (o,ho,zo):
    ob.parent=ao; md=ob.modifiers.new('Skelett','ARMATURE'); md.object=ao
ho.vertex_groups.new(name='handR').add(list(range(len(ho.data.vertices))),1.0,'REPLACE')
zo.vertex_groups.new(name='zugR').add(list(range(len(zo.data.vertices))),1.0,'REPLACE')
for p in me.polygons: p.use_smooth=True
# Kordelringe an den Oberarmen (fuer die Unteraermel): rotes Band, das rundherum geht (die Quasten haengen nur vorn)
RINGE={}
for s in 'RL':
    a,b=J['sh'+s],J['el'+s]; d=b-a; ln=np.linalg.norm(d); d/=ln; ia=I('arm'+s); P=co[ia]; t=(P-a)@d; q=P-a-np.outer(t,d); r=np.linalg.norm(q,axis=1)
    u1=np.cross(d,[0,0,1.]); u1/=np.linalg.norm(u1); u2=np.cross(d,u1); wi=np.arctan2(q@u2,q@u1)
    R,G,B=colr[ia].T; rot=(R>.35)&(R>G*1.6)&(R>B*1.5)&(r<.08); tb=np.arange(0,ln+.03,.01); dk=[]
    for t0 in tb:
        m=rot&(np.abs(t-t0)<.006); dk.append(len(np.unique(((wi[m]+np.pi)/(2*np.pi)*12).astype(int)%12)) if m.sum()>3 else 0)
    dk=np.array(dk); gut=tb[dk>=10]; t0,t1=(float(gut.min()),float(gut.max())) if len(gut) else (.08,.13)
    band=rot&(t>t0-.004)&(t<t1+.004); rr=np.quantile(r[band],[.5,.9]) if band.sum()>10 else np.array([.045,.055])
    haut=(R>.55)&(R>=G)&(G>=B)&(t<t0)&(t>t0-.05); rh=float(np.quantile(r[haut],.5)) if haut.sum()>10 else .04
    RINGE[s]=dict(t0=t0,t1=t1,r50=float(rr[0]),r90=float(rr[1]),haut=rh,achse=d.tolist(),schulter=a.tolist(),laenge=float(ln))
    print('RING',s,'t',round(t0,3),round(t1,3),'von',round(ln,3),'r',rr.round(3),'Haut darueber',round(rh,3),'Abdeckung',dk.tolist())
np.savez(W+'rig.npz',vl=vl,alt=alt,colr=colr,lab0=lab0)
json.dump(dict(ringe=RINGE,haar=dict(winkel=ctr.tolist(),wind=[p.tolist() for p in HCH],haengend=[q.tolist() for q in HQ],zb=ZB),
    rock=dict(mitte=[cx,cy],n=N,zr=ZR,ketten=[p.tolist() for p in RC]),knochen=len(bones)),open(W+'rig.json','w'),indent=1)
bpy.ops.wm.save_as_mainfile(filepath=W+'flamme_rig.blend',compress=True); print('KNOCHEN',len(bones),'FERTIG')