# Schritt 3: Trennschnitte, Skelett (Knochennamen wie Ritterin) und Gewichte. Aufruf: blender -b --python daemon_rig.py -- <work>
# Umhanghaelften: je 5 Streben "wing<S><k>_<j>" (k=0 aussen/vorn .. 4 innen/hinten) an "wing<S>1"; "wing<S>2" laeuft fuer den Flugton im Spiel mit.
import bpy, bmesh, sys, os, json, numpy as np
from mathutils import Vector, Matrix
from mathutils.kdtree import KDTree
W=sys.argv[-1]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from daemon_masse import J,L,K
bpy.ops.wm.open_mainfile(filepath=W+'daemon_basis.blend'); o=bpy.data.objects['Daemonin']; me=o.data
lab=np.load(W+'teile.npz')['lab']; col=np.load(W+'netz.npz')['col']
nf=len(me.polygons); fv=np.empty(nf*3,np.int32); me.polygons.foreach_get('vertices',fv); fv=fv.reshape(-1,3)
a,b,c=lab[fv].T; fl=np.where(b==c,b,a); CUT=set()
def cut(n,*m):
    for q in m: CUT.add((K[n],K[q])); CUT.add((K[q],K[n]))
cut('haare','armR','armL','rumpf','umhangL','umhangR','schleppe','schwert','beinR','beinL'); cut('kopf','armR','armL')
cut('schleppe','beinR','beinL','armR','armL','schwert','schurz','umhangR','umhangL'); cut('schurz','beinR','beinL','armL','armR','umhangL')
cut('schwert','beinR','beinL','rumpf','umhangR'); cut('umhangR','rumpf','beinR','beinL','armL','armR','umhangL'); cut('umhangL','rumpf','beinR','beinL','armR','armL')
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table(); ll=bm.faces.layers.int.new('lab'); lc=bm.verts.layers.float_vector.new('col0'); uvl=bm.loops.layers.uv.active
for i,v in enumerate(bm.verts): v[lc]=col[i]
for f in bm.faces: f[ll]=int(fl[f.index])
sp=[]
for ed in bm.edges:
    if len(ed.link_faces)!=2: continue
    p,q=ed.link_faces[0][ll],ed.link_faces[1][ll]
    if p==q: continue
    m=(ed.verts[0].co+ed.verts[1].co)/2; pr={p,q}; k=(p,q) in CUT
    if pr=={K['beinR'],K['beinL']} and m.z<.93: k=True
    if pr in({K['armR'],K['rumpf']},{K['armL'],K['rumpf']}) and m.z<1.30: k=True
    if pr=={K['kopf'],K['rumpf']} and (m.x+.005)**2+(m.y+.14)**2>.075**2: k=True
    if k: sp.append(ed)
bmesh.ops.split_edges(bm,edges=sp)
# Schnittkanten am Stoff glattziehen, sonst fransen sie beim Auffaechern aus
stoff={K[n] for n in ('umhangR','umhangL','schleppe','schurz')}; nah=[]
for v in bm.verts:
    q=[e.other_vert(v) for e in v.link_edges if e.is_boundary]
    if len(q)==2 and any(f[ll] in stoff or f[ll] in (K['beinR'],K['beinL']) for f in v.link_faces): nah.append((v,q))
for _ in range(16):
    p_=[(v,v.co*.45+(q[0].co+q[1].co)*.275) for v,q in nah]
    for v,p in p_: v.co=p
# Alte zerfetzte Umhanghaelften entfernen, vorher ihre obere Kante am Arm merken
OBEN={}
for s,sg in (('R',-1),('L',1)):
    q=np.array([v.co[:] for v in bm.verts if 1.17<v.co.z<1.23 and any(f[ll]==K['umhang'+s] for f in v.link_faces)]); M=J['sh'+s]+(J['el'+s]-J['sh'+s])*.93; w=np.arctan2(q[:,1]-M[1],(q[:,0]-M[0])*sg); w=np.where(w<-1.7,w+2*np.pi,w); lo,hi=np.quantile(w,[.06,.94]); g=np.linspace(lo,hi,8); print('OBEN',s,np.degrees([lo,hi]).round())
    OBEN[s]=np.array([np.r_[q[np.abs(w-a)<(hi-lo)/9][:,:2].mean(0) if (np.abs(w-a)<(hi-lo)/9).any() else [np.nan]*2,1.25] for a in g])
    for a in range(2):
        c_=OBEN[s][:,a]; m_=np.isnan(c_); c_[m_]=np.interp(np.where(m_)[0],np.where(~m_)[0],c_[~m_])
    for _ in range(2): OBEN[s][1:-1]=(OBEN[s][:-2]+2*OBEN[s][1:-1]+OBEN[s][2:])/4
stoffarm=set(v for f in bm.faces if f[ll] in (K['umhangR'],K['umhangL']) for v in f.verts)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f[ll] in (K['umhangR'],K['umhangL'])],context='FACES')
# kleine Schnittloecher schliessen, Farbe vom Rand uebernehmen
rand=[e for e in bm.edges if e.is_boundary]; seen=set(); fill=[]
for e0 in rand:
    if e0 in seen: continue
    st=[e0]; seen.add(e0); g=[]
    while st:
        e=st.pop(); g.append(e)
        for v in e.verts:
            for f in v.link_edges:
                if f.is_boundary and f not in seen: seen.add(f); st.append(f)
    if sum(e.calc_length() for e in g)<(.9 if any(f[ll] in (K['armR'],K['armL']) for e in g for f in e.link_faces) else .45): fill+=g
fill=[e for e in fill if not any(f[ll]==K['haare'] for f in e.link_faces)]
r=bmesh.ops.holes_fill(bm,edges=fill,sides=0); r=bmesh.ops.triangulate(bm,faces=r['faces']); neu=set(r['faces'])
for f in neu:
    alt=[lp for v in f.verts for lp in v.link_loops if lp.face not in neu]
    if alt:
        f[ll]=alt[0].face[ll]
        for lp in f.loops:
            q=[l2 for l2 in lp.vert.link_loops if l2.face not in neu]; lp[uvl].uv=(q[0] if q else alt[0])[uvl].uv
print('SCHNITT',len(sp),'gefuellt',len(neu),'von',len(rand),'Randkanten',len(fill))
bm.to_mesh(me); nv=len(me.vertices); vl=np.zeros(nv,int); colr=np.zeros((nv,3)); bm.verts.ensure_lookup_table()
for i,v in enumerate(bm.verts):
    q=[f[ll] for f in v.link_faces]; vl[i]=max(set(q),key=q.count) if q else 0; colr[i]=v[lc]
bm.free()
co=np.empty(nv*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3).astype(float); x,y,z=co.T
E_=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get('vertices',E_); E_=E_.reshape(-1,2); NO=np.empty(nv*3,np.float32); me.vertices.foreach_get('normal',NO); NO=NO.reshape(-1,3)
R,G,B=colr.T; violett=(B>R*1.15)&(B>G*1.3)
bones=[]
def bn(n,h,t,p): bones.append((n,np.array(h,float),np.array(t,float),p))
bn('root',(0,0,0),(0,0,.2),None); bn('hips',J['pel'],J['wai'],'root'); bn('spine',J['wai'],J['che'],'hips'); bn('chest',J['che'],J['nec'],'spine'); bn('neck',J['nec'],J['hea'],'chest'); bn('head',J['hea'],J['top'],'neck')
for s in 'RL':
    bn('clav'+s,J['cl'+s],J['sh'+s],'chest'); bn('upperarm'+s,J['sh'+s],J['el'+s],'clav'+s); bn('forearm'+s,J['el'+s],J['wr'+s],'upperarm'+s); bn('hand'+s,J['wr'+s],J['ha'+s],'forearm'+s)
    bn('thigh'+s,J['hip'+s],J['knee'+s],'hips'); bn('shin'+s,J['knee'+s],J['ank'+s],'thigh'+s); bn('foot'+s,J['ank'+s],J['toe'+s],'shin'+s)
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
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
I=lambda n: np.where(vl==K[n])[0]
i=I('rumpf'); zz=z[i]; w1=ss((zz-1.10)/.10); w2=ss((zz-1.21)/.13); w3=ss((zz-1.42)/.05)
add('hips',i,1-w1); add('spine',i,w1*(1-w2)); add('chest',i,w1*w2*(1-w3)); add('neck',i,w1*w2*w3)
for s in 'RL':
    i=I('arm'+s); chain(i,['upperarm'+s,'forearm'+s,'hand'+s],[J['sh'+s],J['el'+s],J['wr'+s],J['ha'+s]],.032,'clav'+s)
    i=I('bein'+s); chain(i,['thigh'+s,'shin'+s,'foot'+s],[J['hip'+s],J['knee'+s],J['ank'+s],J['toe'+s]],.042,'hips')
add('handR',I('schwert'),1.)
def down(zs,idx,wt,pref,n,zb,h=.045):
    rem=wt.copy()
    for j in range(n):
        if j<n-1: w=ss((zb[j+1]+h-zs)/(2*h)); add(f'{pref}_{j}',idx,rem*(1-w)); rem=rem*w
        else: add(f'{pref}_{j}',idx,rem)
# --- Umhanghaelften neu: geschlossenes Tuch ohne Loecher, flach als Faecher gebaut, je Seite 8 x 10 Stoffpunkte (Knochen wing<S><i>_<j>)
CU,CV=8,10; UML=1.22; UMR=.24; UMW=np.radians(58)
def faecher(u,v,oben,sg): # u 0..1 aussen->innen, v 0..1 oben->unten; Ruhelage haengt flach seitlich vom Arm
    a=(np.asarray(u)-.5)*UMW; r=UMR+UML*np.asarray(v); M=np.mean(oben,0); return np.stack([M[0]+sg*0+(-sg)*np.sin(a)*r, np.full_like(r,M[1]), M[2]+UMR-np.cos(a)*r],-1)
def mach_umhang(s,sg,oben):
    U,Vv=np.meshgrid(np.linspace(0,1,CU),np.linspace(0,1,CV),indexing='ij'); KN=faecher(U,Vv,oben,sg)
    for i in range(CU):
        for j in range(CV): bn(f'wing{s}{i}_{j}',KN[i,j],KN[i,j]+[0,0,-.05],'root')
    bn('wing%s1'%s,oben.mean(0),oben.mean(0)+[0,0,.08],'upperarm'+s); bn('wing%s2'%s,oben.mean(0),oben.mean(0)-[0,0,.4],'wing%s1'%s)
    MU,MV=57,73; u=np.linspace(0,1,MU); v=np.linspace(0,1,MV); saum=1-.05*(.5-.5*np.cos(2*np.pi*u*4))-.012*np.sin(2*np.pi*u*7+1) # Saum mit weichen Zipfeln statt Rissen
    UU,VV=np.meshgrid(u,v,indexing='ij'); VS=VV*(1-(1-saum[:,None])*VV**3); P=faecher(UU,VS,oben,sg); P[...,1]+=(.017*np.sin(2*np.pi*(UU*7.5+.25*np.sin(3*VS)))+.007*np.sin(2*np.pi*(UU*17+.4*VS)))*ss(VS*1.6)*(.45+.55*VS); return dict(P=P,U=UU,V=VS,KN=KN)
UM={}
for s,sg in (('R',-1),('L',1)): UM[s]=mach_umhang(s,sg,OBEN[s])
# --- Haare
hi_=np.where((vl==K['haare'])|((vl==K['kopf'])&violett&(z<1.49)&(np.hypot(x+.012,y+.15)>.075)&~((np.abs(x)>.15)&(y<-.10))))[0]
ko=np.setdiff1d(I('kopf'),hi_); wn=ss((z[ko]-1.45)/.07); wn[np.abs(x[ko])>.10]=1; add('head',ko,wn); add('neck',ko,1-wn)
hx,hy,hz=co[hi_].T; ang=np.arctan2(hx+.012,hy+.13); lo_=(hz<1.28); al=ang[lo_]; ctr=np.quantile(al,np.linspace(.06,.94,7))
for _ in range(30):
    q=np.abs(al[:,None]-ctr).argmin(1); ctr=np.array([al[q==k].mean() if (q==k).any() else ctr[k] for k in range(7)])
ctr=np.concatenate([[-2.4],np.sort(ctr),[2.4]]); zb=[1.50,1.40,1.30,1.20,1.10,1.00]; near=np.abs(ang[:,None]-ctr).argmin(1); hc=[]
for k in range(len(ctr)):
    pts=[]
    for j,zz in enumerate(zb):
        m=(near==k)&(np.abs(hz-zz)<.05)
        if m.sum()>25: p=co[hi_][m].mean(0); pts.append(np.r_[p[:2],zz])
        elif j==0: pts.append(np.array([.09*np.sin(ctr[k])-.012,.09*np.cos(ctr[k])-.13,zz]))
        elif pts: break
    if len(pts)<2: pts.append(pts[0]-[0,0,.1])
    hc.append(pts)
    for j in range(len(pts)-1): bn(f'haar{k}_{j}',pts[j],pts[j+1],'head' if j==0 else f'haar{k}_{j-1}')
print('HAAR',ctr.round(2),[len(p) for p in hc])
wh=ss((hz-1.42)/.12); add('head',hi_,wh); sgm=np.maximum(np.gradient(ctr)*.45,.12); aw=np.exp(-((ang[:,None]-ctr)/sgm)**2/2)+1e-9; aw[aw<aw.max(1,keepdims=True)*.12]=0; aw/=aw.sum(1,keepdims=True)
for k in range(len(ctr)): down(hz,hi_,(1-wh)*aw[:,k],f'haar{k}',len(hc[k])-1,zb)
# --- Schleppe und Schurz als 12 Ketten rund um die Huefte (0 = vorn, + = links)
ri=np.where((vl==K['schleppe'])|(vl==K['schurz']))[0]; cx,cy=.0,-.12; N=18; an=np.arctan2(x[ri]-cx,-(y[ri]-cy)); st=2*np.pi/N; zr=[1.09,1.0,.90,.79,.67,.55,.42,.29,.17,.06]; rc=[]
for k in range(N):
    c0=k*st; da=(an-c0+np.pi)%(2*np.pi)-np.pi; m0=np.abs(da)<st*.6; pts=[]
    for j,zz in enumerate(zr):
        m=m0&(np.abs(z[ri]-zz)<.045); r=np.hypot(x[ri][m]-cx,y[ri][m]-cy).mean() if m.sum()>25 else None
        if r is None:
            if j<2: r=.15+.03*j
            else: break
        pts.append(np.array([cx+r*np.sin(c0),cy-r*np.cos(c0),zz]))
    rc.append(pts)
    for j in range(len(pts)-1): bn(f'rock{k}_{j}',pts[j],pts[j+1],'hips' if j==0 else f'rock{k}_{j-1}')
    wa=np.clip(1-np.abs(da)/st,0,1); wr=ss((1.09-z[ri])/.09); down(z[ri],ri,wa*wr,f'rock{k}',len(pts)-1,zr)
add('hips',ri,1-ss((1.09-z[ri])/.09)); print('ROCK',[len(p) for p in rc])
# --- Glaetten, 4 Knochen je Punkt
nm=[b[0] for b in bones if b[0] in W_]; M=np.stack([W_.get(n,np.zeros(nv)) for n in nm],1).astype(np.float32); print('OHNE GEWICHT',int((M.sum(1)<1e-4).sum())); M/=np.maximum(M.sum(1,keepdims=True),1e-6)
e=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2)
src=np.r_[e[:,0],e[:,1]]; dst=np.r_[e[:,1],e[:,0]]; od=np.argsort(src,kind='stable'); src=src[od]; dst=dst[od]; us,st0=np.unique(src,return_index=True); deg=np.diff(np.r_[st0,len(src)])
fix=(vl==K['schwert'])|((vl==K['kopf'])&(z>1.5))
for it in range(14):
    A=np.add.reduceat(M[dst],st0,axis=0)/deg[:,None]; Mn=M.copy(); Mn[us]=.5*M[us]+.5*A; Mn[fix]=M[fix]; M=Mn
od=np.argsort(-M,1)[:,:4]; T=np.zeros_like(M); np.put_along_axis(T,od,np.take_along_axis(M,od,1),1); T[T<.01]=0; T/=np.maximum(T.sum(1,keepdims=True),1e-6)
for j,n in enumerate(nm):
    g=o.vertex_groups.new(name=n); w=np.round(T[:,j],2)
    for v in np.unique(w):
        if v>0: g.add(np.where(w==v)[0].tolist(),float(v),'REPLACE')
ad=bpy.data.armatures.new('Skelett'); ao=bpy.data.objects.new('Skelett',ad); bpy.context.scene.collection.objects.link(ao)
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for n,h,t,p in bones:
    b=ad.edit_bones.new(n); b.head=h; b.tail=t
    if p: b.parent=ad.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT'); o.parent=ao; md=o.modifiers.new('Skelett','ARMATURE'); md.object=ao
for p in me.polygons: p.use_smooth=True
# --- Innenhaut: geschlossene Haut unter Nacken, Schultern und Oberarmen, damit dort bei keiner Bewegung ein Loch sichtbar wird
KB=np.isin(vl,[K['rumpf'],K['armR'],K['armL'],K['kopf']])&(z>1.12)&(z<1.52)&~violett&(np.abs(x)<.34); KI=np.where(KB)[0]; KP=co[KI]; hautc=np.median(colr[KI][(R[KI]>.45)&(R[KI]>B[KI]*1.12)],0); print('HAUT',hautc.round(3),len(KI))
im_=bmesh.new()
def kapsel(p,q,rmax,name):
    p,q=np.array(p,float),np.array(q,float); d=q-p; ln=np.linalg.norm(d); t=(KP-p)@d/ln**2; m=(t>.05)&(t<.95); ab=np.linalg.norm(KP-p-t[:,None]*d,axis=1); ab=ab[m]; ab=ab[ab<.12]; r=min(rmax,np.quantile(ab,.10)-.003) if len(ab)>30 else rmax*.8; r=max(r,.02); print('  Kapsel',name,round(float(r),3))
    for f in np.linspace(0,1,max(2,int(ln/.012))): bmesh.ops.create_icosphere(im_,subdivisions=2,radius=float(r),matrix=Matrix.Translation(Vector((p+d*f).tolist())))
kapsel((-.003,-.150,1.38),(-.008,-.138,1.50),.052,'Hals')
for s,sg in (('R',-1),('L',1)):
    kapsel((.0,-.150,1.375),J['sh'+s]-[0,0,.012],.060,'Schulter'+s); kapsel((-.004,-.135,1.435),J['sh'+s]+[-sg*.012,0,.002],.040,'Nacken'+s); kapsel(J['sh'+s]-[0,0,.01],J['el'+s],.052,'Oberarm'+s)
ihm=bpy.data.meshes.new('Innenhaut'); im_.to_mesh(ihm); im_.free(); iho=bpy.data.objects.new('Innenhaut',ihm); bpy.context.scene.collection.objects.link(iho); bpy.ops.object.select_all(action='DESELECT'); iho.select_set(True); bpy.context.view_layer.objects.active=iho
q_=iho.modifiers.new('r','REMESH'); q_.mode='VOXEL'; q_.voxel_size=.007; bpy.ops.object.modifier_apply(modifier='r'); q_=iho.modifiers.new('s','SMOOTH'); q_.factor=.5; q_.iterations=12; bpy.ops.object.modifier_apply(modifier='s'); ihm=iho.data; ihm.shade_smooth()
ihb=bpy.data.images.new('Innenhaut_Farbe',8,8); ihb.pixels.foreach_set(np.tile(np.r_[hautc,1],64).astype(np.float32)); ihb.pack(); mi=bpy.data.materials.new('Innenhaut'); mi.use_nodes=True; nt=mi.node_tree; bs=[n_ for n_ in nt.nodes if n_.type=='BSDF_PRINCIPLED'][0]; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=ihb; nt.nodes.active=tx; nt.links.new(tx.outputs['Color'],bs.inputs['Base Color']); bs.inputs['Roughness'].default_value=.5; mi.use_backface_culling=True; ihm.materials.clear(); ihm.materials.append(mi)
ihm.uv_layers.new(name='UVMap'); KW=np.where(np.isin(vl,[K['rumpf'],K['armR'],K['armL']])&(z>1.10)&(z<1.52))[0]; kt=KDTree(len(KW)); [kt.insert(co[g_],n_) for n_,g_ in enumerate(KW)]; kt.balance(); Wi=np.zeros((len(ihm.vertices),len(nm)),np.float32)
for v in ihm.vertices:
    for _,n_,ab in kt.find_n(v.co,24): Wi[v.index]+=T[KW[n_]]/(ab+.01)
Wi/=Wi.sum(1,keepdims=True); od_=np.argsort(-Wi,1)[:,:4]; T2=np.zeros_like(Wi); np.put_along_axis(T2,od_,np.take_along_axis(Wi,od_,1),1); T2/=T2.sum(1,keepdims=True)
for j,n_ in enumerate(nm):
    if T2[:,j].max()<.01: continue
    g=iho.vertex_groups.new(name=n_)
    for q in np.where(T2[:,j]>.005)[0]: g.add([int(q)],float(T2[q,j]),'REPLACE')
iho.parent=ao; m_=iho.modifiers.new('Skelett','ARMATURE'); m_.object=ao
# --- Umhang als eigenes Netz mit eigener Textur (links im Bild Aussenseite, rechts Futter)
um=(lab==K['umhangR'])|(lab==K['umhangL']); C0=col[um]; hell=C0.max(1); aussen=np.median(C0[hell<np.quantile(hell,.5)],0); innen=np.median(C0[(C0[:,2]>C0[:,1]*1.6)&(hell>np.quantile(hell,.7))],0); print('STOFF aussen',aussen.round(3),'innen',innen.round(3))
rs=np.random.RandomState(4); BW,BH=1024,1024; vv=np.linspace(1,0,BH)[:,None]; uu=np.linspace(0,1,BW//2)[None]
def wolke(n):
    g=rs.rand(n+1,n+1); a=np.linspace(0,n,BH)[:,None].repeat(BW//2,1); b=np.linspace(0,n,BW//2)[None].repeat(BH,0); i,j=np.minimum(a.astype(int),n-1),np.minimum(b.astype(int),n-1); fa,fb=ss(a-i),ss(b-j); return g[i,j]*(1-fa)*(1-fb)+g[i+1,j]*fa*(1-fb)+g[i,j+1]*(1-fa)*fb+g[i+1,j+1]*fa*fb
w_=.55*wolke(6)+.3*wolke(17)+.15*wolke(60); faden=.96+.04*np.sin(np.arange(BH)*2.1)[:,None]*np.sin(np.arange(BW//2)*2.1)[None]
def flaeche(c,saumf,st): h=(.78+.45*w_)*faden; k=st*ss((vv-.45)/.55); return np.clip((c[None,None]*(1-k[...,None])+saumf[None,None]*k[...,None])*h[...,None],0,1)
bild=np.ones((BH,BW,4),np.float32); violett_=np.array([.30,.13,.50]); bild[:,:BW//2,:3]=flaeche(aussen,violett_*.75,.55); bild[:,BW//2:,:3]=flaeche(innen,violett_*1.15,.6)
im=bpy.data.images.new('Umhang_Stoff',BW,BH); im.pixels.foreach_set(bild.ravel()); im.pack()
mt=bpy.data.materials.new('Umhang'); mt.use_nodes=True; nt=mt.node_tree; bs=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=im; nt.nodes.active=tx; nt.links.new(tx.outputs['Color'],bs.inputs['Base Color']); bs.inputs['Roughness'].default_value=.62; bs.inputs['Metallic'].default_value=0; mt.use_backface_culling=True
UO=[]
for s,sg in (('R',-1),('L',1)):
    D=UM[s]; MU,MV=D['U'].shape; n=MU*MV; P=D['P'].reshape(-1,3); dick=np.array([0,.0022,0]); vs=np.r_[P+dick,P-dick]; ix=lambda i,j: i*MV+j; fc=[]; uvs=[]; wahr=lambda i,j,t:((D['U'][i,j]*.49+.005)+(.5 if t else 0),1-VV_(j,MV))
    VV_=lambda j,m: j/(m-1)
    for i in range(MU-1):
        for j in range(MV-1):
            q=[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]
            for t in (0,1): # t=0 Aussenseite (+y), t=1 Futter
                r_=q if (t==0)==(sg<0) else q[::-1]; fc.append([ix(*c)+t*n for c in r_]); uvs+=[wahr(*c,t) for c in r_]
    rd=[(i,0) for i in range(MU)]+[(MU-1,j) for j in range(1,MV)]+[(i,MV-1) for i in range(MU-2,-1,-1)]+[(0,j) for j in range(MV-2,0,-1)]
    for a,b in zip(rd,rd[1:]+rd[:1]): f_=[ix(*a),ix(*b),ix(*b)+n,ix(*a)+n]; f_=f_ if sg>0 else f_[::-1]; fc.append(f_); uvs+=[wahr(*a,0)]*4
    um_=bpy.data.meshes.new('Umhang'+s); um_.from_pydata(vs.tolist(),[],fc); ul=um_.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv',np.array(uvs,np.float32).ravel()); um_.materials.append(mt); um_.shade_smooth(); uo=bpy.data.objects.new('Umhang'+s,um_); bpy.context.scene.collection.objects.link(uo); uo.parent=ao; m_=uo.modifiers.new('Skelett','ARMATURE'); m_.object=ao; UO.append(uo)
    fu=D['U'].ravel()*(CU-1); fv_=D['V'].ravel()*(CV-1); i0=np.minimum(fu.astype(int),CU-2); j0=np.minimum(fv_.astype(int),CV-2); du,dv=fu-i0,fv_-j0; du=du*du*(3-2*du)*.35+du*.65; dv=dv*dv*(3-2*dv)*.35+dv*.65; Wn=np.zeros((n,CU,CV)); r_=np.arange(n)
    for a in (0,1):
        for b in (0,1): Wn[r_,i0+a,j0+b]+=(du if a else 1-du)*(dv if b else 1-dv)
    for i in range(CU):
        for j in range(CV):
            g=uo.vertex_groups.new(name=f'wing{s}{i}_{j}')
            for k in np.where(Wn[:,i,j]>.004)[0]: g.add([int(k),int(k+n)],float(Wn[k,i,j]),'REPLACE')
# --- Hueftstoff: geschlossenes Stueck unter dem Guertel hinter der Schleppe, damit oben keine Luecken bleiben
ts=np.where((vl==K['schleppe'])&(z>.74)&(z<.92))[0]; wt_=np.arctan2(x[ts]-cx,-(y[ts]-cy))%(2*np.pi); w0,w1_=np.quantile(wt_,[.015,.985]); w0=max(w0,np.radians(104)); w1_=min(w1_,np.radians(256)); HU,HV=61,19; wg=np.linspace(w0,w1_,HU); zg=np.linspace(1.135,.72,HV)
ks_=np.where(np.isin(vl,[K['rumpf'],K['beinR'],K['beinL']])&(z>.68)&(z<1.17))[0]; wk_=np.arctan2(x[ks_]-cx,-(y[ks_]-cy))%(2*np.pi); rk=np.hypot(x[ks_]-cx,y[ks_]-cy); RAD=np.full((HU,HV),np.nan)
for a in range(HU):
    for b in range(HV):
        m=(np.abs(wk_-wg[a])<.09)&(np.abs(z[ks_]-zg[b])<.022)
        if m.sum()>3: RAD[a,b]=np.quantile(rk[m],.97)
for a in range(HU):
    g_=~np.isnan(RAD[a]); RAD[a]=np.interp(np.arange(HV),np.where(g_)[0],RAD[a][g_]) if g_.any() else np.nan
g_=~np.isnan(RAD[:,0])
for b in range(HV): RAD[:,b]=np.interp(np.arange(HU),np.where(g_)[0],RAD[g_,b])
for b in range(1,HV): RAD[:,b]=np.maximum(RAD[:,b],RAD[:,b-1]-.004) # faellt gerade, folgt keiner Woelbung nach innen
RAD0=RAD.copy()
for _ in range(6): RAD[1:-1]=(RAD[:-2]+2*RAD[1:-1]+RAD[2:])/4; RAD[:,1:-1]=(RAD[:,:-2]+2*RAD[:,1:-1]+RAD[:,2:])/4
RAD=np.maximum(RAD,RAD0*.5+RAD*.5)+.002; print('HUEFTSTOFF Winkel',np.degrees([w0,w1_]).round(),'Radius',RAD.min().round(3),RAD.max().round(3))
WG,ZG=np.meshgrid(wg,zg,indexing='ij'); n=HU*HV; Pa=np.stack([cx+RAD*np.sin(WG),cy-RAD*np.cos(WG),ZG],-1).reshape(-1,3); nach=np.stack([np.sin(WG),-np.cos(WG),0*WG],-1).reshape(-1,3); vs=np.r_[Pa,Pa-nach*.004]; ix=lambda i,j:i*HV+j; fc=[]; uvs=[]
for i in range(HU-1):
    for j in range(HV-1):
        q=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
        for t in (0,1): r_=q if t==0 else q[::-1]; fc.append([ix(*c)+t*n for c in r_]); uvs+=[(.02+.45*c[0]/HU+(.5 if t else 0),1-.35*c[1]/HV) for c in r_]
hm=bpy.data.meshes.new('Hueftstoff'); hm.from_pydata(vs.tolist(),[],fc); ul=hm.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv',np.array(uvs,np.float32).ravel()); hm.materials.append(mt); hm.shade_smooth(); ho=bpy.data.objects.new('Hueftstoff',hm); bpy.context.scene.collection.objects.link(ho); ho.parent=ao; m_=ho.modifiers.new('Skelett','ARMATURE'); m_.object=ao
f0=np.asarray(hm.polygons[0].normal); assert f0@nach[0]>0, 'Hueftstoff zeigt nach innen'
GW={}; zv=ZG.ravel(); wv=WG.ravel(); los=ss((1.09-zv)/.09); GW['hips']=1-los
for k in range(N):
    da=(wv-k*st+np.pi)%(2*np.pi)-np.pi; rem=np.clip(1-np.abs(da)/st,0,1)*los; nk=len(rc[k])-1
    for j in range(nk):
        w=ss((zr[j+1]+.045-zv)/.09) if j<nk-1 else 0*zv; GW[f'rock{k}_{j}']=rem*(1-w); rem=rem*w
for b_,w in GW.items():
    if w.max()<.005: continue
    g=ho.vertex_groups.new(name=b_)
    for q in np.where(w>.005)[0]: g.add([int(q),int(q+n)],float(w[q]),'REPLACE')
json.dump(dict(oben={s:OBEN[s].tolist() for s in 'RL'},CU=CU,CV=CV,rock=[len(p) for p in rc]),open(W+'umhang.json','w'))
bpy.ops.wm.save_as_mainfile(filepath=W+'daemon_rig.blend',compress=True); print('KNOCHEN',len(bones))