# Daemonenkoenigin: ganzer Unterleib (Huefte, Po, Schoss, Beine bis zu den Stiefeln) aus dem Ult-Koerper statt der geflickten Haut.
# Kette: ... -> daemon_rock.py -> daemon_rock2.py -> hier -> daemon_rock3.py -> daemon_stiefel.py -> daemon_export.py. Aufruf: blender -b --python daemon_unterleib.py -- <work>
# Liest work/daemon_rock2.blend, schreibt work/daemon_unterleib.blend.
# - Vorab am Ult-Koerper: kleine Brustwarzen und eine dezente Andeutung der Scham (Form und Vertexfarbe); der Unterleib uebernimmt sie.
# - Verschiebung auf die alte Oberflaeche entlang weich gemittelter Normalen: Pofalte und Scham behalten die Form des Ult-Koerpers.
# - Zum Schluss liegt der Rock enger an (Bund am Koerper, Rueschen fallen weich), die Rock-Knochen ruecken mit.
# - Im Netz "Daemonin" fallen unter dem eng anliegenden Rockbund (Z_OBEN) alle Flaechen von Huefte, Po, Schoss und Beinen weg:
#   unter dem Rock alles (auch Stoff und Flicken aus daemon_rock.py), darunter die Haut bis zu den Stiefeln. Stiefel und die
#   dunklen Strumpfbaender unterhalb des Rocksaums bleiben.
# - Ersatz: die Hautflaechen (Haut_Ult) des Ult-Koerpers im selben Bereich, als zweites Material "Haut_Ult" im Netz der Daemonin
#   (eine einheitliche Haut ohne Textur und ohne Vertexfarben, also keine Farbspruenge und keine Details). Form: knapp (HAUT_TIEFE)
#   unter der alten Oberflaeche der Daemonin, damit Rock, Strumpfbaender und Stiefel wie bisher passen. Gewichte vom Ult-Koerper,
#   nahe an verbliebenen Teilen der Daemonin (Rockbund, Strumpfbaender, Stiefel) weich in deren Gewichte uebergehend.
# - Im Spiel: Flaechen mit "Haut..."-Material fallen im Finisher nicht mit (finisher.gd _flaechen), in der Ult zerspringt die Flaeche
#   mit der Huelle und darunter liegt der Ult-Koerper.
import bpy, bmesh, sys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'daemon_rock2.blend')
ao=bpy.data.objects['Skelett']; dm=bpy.data.objects['Daemonin']; uk=bpy.data.objects['UltKoerper']; rk=bpy.data.objects['Rock']
me=dm.data; ukm=uk.data
Z_OBEN=1.10   # bis hier faellt die Daemonin weg (Rockbund liegt ab ~1,09 eng an, Oberkante 1,112)
U_OBEN=1.122  # Ult-Haut reicht etwas hoeher, liegt dort unter der Daemonin (verdeckte Ueberlappung)
Z_UNTEN=.40   # Haut der Daemonin faellt bis hier weg (Stiefelrand bei ~0,46, darunter im Stiefel)
U_UNTEN=.37   # Ult-Haut endet im Stiefel
HAUT_TIEFE=.0015
BEIN=('hips','spine','thighR','thighL','shinR','shinL','footR','footL') # Becken haengt zum Teil an spine
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
def gew(o,f):
    gn=[g.name for g in o.vertex_groups]; return np.array([sum(e.weight for e in v.groups if f(gn[e.group])) for v in o.data.vertices])
ANDERS=lambda n: n.startswith(('haar','wing','umhang')) or n in ('clavR','upperarmR','forearmR','handR','clavL','upperarmL','forearmL','handL','schild','faustL')
# ---------------------------------------------------------------- 1. Daemonin: was wegfaellt
tim=[n.image for n in me.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image.name.startswith('Color')][0]
tw,th=tim.size; tpx=np.empty(tw*th*4,np.float32); tim.pixels.foreach_get(tpx); tpx=tpx.reshape(th,tw,4)[...,:3]
WA_D=gew(dm,ANDERS); WB_D=gew(dm,lambda n:n in BEIN)
cH=np.array(ao.data.bones['hips'].head_local)
def winkel(P): return np.degrees(np.arctan2(P[:,0]-cH[0],-(P[:,1]-cH[1])))%360
# Rocksaum je Winkel (tiefster Punkt des Rocks in Ruhelage, 5-Grad-Faecher, nach unten gezogen auf den Nachbarn)
R_=np.array([v.co[:] for v in rk.data.vertices]); ab=(winkel(R_)/5).astype(int)%72; SAUM=np.full(72,9.0); np.minimum.at(SAUM,ab,R_[:,2])
SAUM=np.minimum.reduce([np.roll(SAUM,k) for k in (-1,0,1)])
print('UL Rocksaum min/max',round(SAUM.min(),3),round(SAUM.max(),3))
bm=bmesh.new(); bm.from_mesh(me); uvl=bm.loops.layers.uv[0]; dl=bm.verts.layers.deform.verify()
bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
bvhD=BVHTree.FromBMesh(bm) # alte Oberflaeche (Bezug fuer die Form)
FD_=list(bm.faces); NF=len(FD_)
FC=np.array([f.calc_center_median()[:] for f in FD_]); FZmax=np.array([max(v.co.z for v in f.verts) for f in FD_])
FUV=np.array([np.mean([l[uvl].uv[:] for l in f.loops],0) for f in FD_])
T=tpx[np.minimum((FUV[:,1]%1*th).astype(int),th-1),np.minimum((FUV[:,0]%1*tw).astype(int),tw-1)]
haut=(T[:,0]>.25)&(T[:,0]>T[:,1]*1.15)&(T[:,1]>T[:,2]*.9)&(T[:,2]<T[:,0]*.9)
lum=T@np.array([.3,.55,.15]); sat=(T.max(1)-T.min(1))/np.maximum(T.max(1),1e-4)
FA=np.array([max(WA_D[v.index] for v in f.verts) for f in FD_]); FB=np.array([np.mean([WB_D[v.index] for v in f.verts]) for f in FD_])
unterleib=(FC[:,2]<Z_OBEN)&(FZmax<Z_OBEN+.012)&(FC[:,2]>Z_UNTEN)&(FA<.3)&(FB>.5)
unter_rock=FC[:,2]>SAUM[(winkel(FC)/5).astype(int)%72]
kleid=~haut&~((lum>.45)&(sat<.25)) # Stoff, Leder, Gold; nicht: Haut, hellgraue Reste
weg=unterleib&(unter_rock|~kleid)
# verbleibende Kleidung im Bereich: nur zusammenhaengende Stuecke (Strumpfbaender, Stiefel), Kleinkram faellt mit weg
bleib=unterleib&~weg; idx={f:i for i,f in enumerate(FD_)}; seen=np.zeros(NF,bool)
for i0 in np.nonzero(bleib)[0]:
    if seen[i0]: continue
    st=[i0]; seen[i0]=True; g=[]
    while st:
        i=st.pop(); g.append(i)
        for e in FD_[i].edges:
            for f2 in e.link_faces:
                j=idx[f2]
                if bleib[j] and not seen[j]: seen[j]=True; st.append(j)
    xs=FC[g,0]; quer=xs.min()<-.02 and xs.max()>.03 and FC[g,2].max()>.70 # ueber die Mitte: Stoff im Schoss (Body), kein Strumpfband
    print('UL Kleidungsstueck',len(g),'z',round(FC[g,2].min(),3),round(FC[g,2].max(),3),'x',round(xs.min(),3),round(xs.max(),3),'weg' if (len(g)<60 and FC[g,2].max()>.50) or quer else '')
    if (len(g)<60 and FC[g,2].max()>.50) or quer: weg[g]=True
print('UL Daemonin: Unterleib',int(unterleib.sum()),'weg',int(weg.sum()),'Kleidung bleibt',int((unterleib&~weg).sum()))
alt_W=[{e:w for e,w in v[dl].items()} for v in bm.verts]; alt_P=np.array([v.co[:] for v in bm.verts])
bmesh.ops.delete(bm,geom=[FD_[i] for i in np.nonzero(weg)[0]],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.verts.ensure_lookup_table()
# verbliebene Punkte der Daemonin in der Naehe (fuer den Gewichtsuebergang)
kR=KDTree(len(bm.verts)); n_=0
for v in bm.verts:
    if U_UNTEN-.03<v.co.z<U_OBEN+.03: kR.insert(v.co,v.index); n_+=1
kR.balance()
# ---------------------------------------------------------------- 0. Ult-Koerper: kleine Brustwarzen und eine dezente Andeutung der Scham
# Form und Vertexfarbe "Farbe" (die Ult zeigt die Vertexfarben, ult.gd farbe_an). Der Unterleib der Daemonin (Schritt 2) uebernimmt beides.
import math
HAUT0=[i for i,m in enumerate(ukm.materials) if m and m.name=='Haut_Ult'][0]
def uk_lesen():
    n=len(ukm.vertices); P=np.empty(n*3); ukm.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    ukm.update(); N=np.empty(n*3); ukm.vertex_normals.foreach_get('vector',N); N=N.reshape(-1,3)
    ist=np.zeros(n,bool)
    for p in ukm.polygons:
        if p.material_index==HAUT0: ist[list(p.vertices)]=True
    E=np.empty(len(ukm.edges)*2,np.int64); ukm.edges.foreach_get('vertices',E)
    return P,N,ist,E.reshape(-1,2)
bk=lambda n:np.array(ao.data.bones[n].head_local)
tL_,tR_=bk('thighL'),bk('thighR'); Y0=math.atan2(tL_[1]-tR_[1],tL_[0]-tR_[0])
eL0=np.array([math.cos(Y0),math.sin(Y0)]); eF0=np.array([math.sin(Y0),-math.cos(Y0)]); M0=(tL_[:2]+tR_[:2])/2 # Becken: quer, nach vorn, Mitte
aL_,aR_=bk('upperarmL'),bk('upperarmR'); lat=(aL_-aR_)[:2]; lat=lat/np.linalg.norm(lat); fw=np.array([lat[1],-lat[0]])
if fw[1]>0: fw=-fw # Brustkorb nach vorn (-Y)
def zentren(P,N,ist):
    war={}
    for s in 'LR':
        w=gew(uk,lambda n,s=s:n=='brust'+s); sel=np.nonzero((w>.5)&ist)[0]
        aus=np.sign(((P[sel,:2]-(aL_[:2]+aR_[:2])/2)@lat).mean())*lat
        d=np.array([*(fw+.22*aus),-.15]); d/=np.linalg.norm(d); war[s]=(int(sel[np.argmax(P[sel]@d)]),w)
    # Schritt: tiefster Punkt der Mittellinie, dessen Flaeche quer ueber die Mitte laeuft (nicht die sich beruehrenden Innenschenkel)
    u=(P[:,:2]-M0)@eL0; k_=np.nonzero(ist&(np.abs(u)<.005)&(np.abs(N[:,:2]@eL0)<.45)&(P[:,2]>.6)&(P[:,2]<1.0))[0]
    return war,int(k_[np.argmin(P[k_,2])])
def kante(P,E,c,r):
    m=np.linalg.norm(P[E[:,0]]-c,axis=1)<r
    return float(np.median(np.linalg.norm(P[E[m,0]]-P[E[m,1]],axis=1))) if m.any() else 0.0
P0,N0,ist0,E0=uk_lesen(); war,iS=zentren(P0,N0,ist0)
ZEN=[(P0[war['L'][0]].copy(),.024),(P0[war['R'][0]].copy(),.024),(P0[iS]+np.r_[eF0*.015,.012],.042)]
print('UL Ult: Warzen',[np.round(c,3).tolist() for c,_ in ZEN[:2]],'Schritt',np.round(P0[iS],3).tolist(),'Kanten mm',[round(kante(P0,E0,c,r*.6)*1000,2) for c,r in ZEN])
for c,r in ZEN: # nur wo das Netz fuer die kleinen Formen zu grob ist (Schritt), auf unter 2 mm verfeinern
    kl=kante(P0,E0,c,r*.6); cuts=int(np.ceil(kl/.0019))-1
    if cuts<1: continue
    bmU=bmesh.new(); bmU.from_mesh(ukm)
    sel=set(v for v in bmU.verts if (v.co-Vector(c)).length<r and any(f.material_index==HAUT0 for f in v.link_faces))
    bmesh.ops.subdivide_edges(bmU,edges=[e for e in bmU.edges if e.verts[0] in sel and e.verts[1] in sel],cuts=cuts,use_grid_fill=True)
    bmU.to_mesh(ukm); bmU.free()
    P0,N0,ist0,E0=uk_lesen(); war,iS=zentren(P0,N0,ist0)
    print('UL Ult verfeinert: Schnitte',cuts,'Punkte',len(P0),'Kanten mm',round(kante(P0,E0,c,r*.6)*1000,2))
ca0=ukm.color_attributes['Farbe']; C0=np.empty(len(P0)*4,np.float32); ca0.data.foreach_get('color',C0); C0=C0.reshape(-1,4)
# Brustwarzen: flacher Warzenhof (0,6 mm), kleine runde Spitze (3,6 mm), beides etwas dunkler und waermer
for s,(i0,w) in war.items():
    c=P0[i0].copy(); n=N0[ist0&(np.linalg.norm(P0-c,axis=1)<.012)].mean(0); n/=np.linalg.norm(n)
    q=P0-c; h_=q@n; t=np.linalg.norm(q-h_[:,None]*n,axis=1); m=ist0&(t<.03)&(np.abs(h_)<.03)&(w>.2)
    ka=(1-ss((t-.012)/.005))*m; kn=(1-ss((t-.0024)/.0034))*m
    P0+=n[None,:]*(.0006*ka+.0036*kn)[:,None]
    C0[:,:3]*=(1-ka[:,None]*np.array([.08,.17,.18]))*(1-kn[:,None]*np.array([.05,.11,.12]))
    print('UL Warze',s,'Hof',int((ka>.01).sum()),'Spitze',int((kn>.01).sum()))
# Scham: schmaler weicher Spalt in der Mitte, vom Schritt vorn hinauf (2,2 mm tief), daneben kaum merklich gewoelbt, Linie etwas dunkler
NSu=N0.copy()
for _ in range(12):
    S=NSu.copy(); np.add.at(S,E0[:,0],NSu[E0[:,1]]); np.add.at(S,E0[:,1],NSu[E0[:,0]]); NSu=S/np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9)
u=(P0[:,:2]-M0)@eL0; f=(P0[:,:2]-M0)@eF0; z=P0[:,2]; fS,zS=f[iS],z[iS]; um=[]
for zz in np.arange(zS+.01,zS+.06,.006): # Mitte vorn nachmessen: der Huegel ist quer gewoelbt, die Mitte steht am weitesten vor
    m=ist0&(np.abs(z-zz)<.003)&(np.abs(u)<.03)&((N0[:,:2]@eF0)>.3)
    if m.sum()>8:
        a2,a1,_a0=np.polyfit(u[m],f[m],2)
        if a2<0: um.append(-a1/(2*a2))
U_OFF=float(np.clip(np.median(um),-.005,.005)) if um else 0.0
uu=u-U_OFF
A=(ist0&(np.abs(uu)<.02)&(z>zS-.006)&(z<zS+.05))*ss((f-(fS-.03))/.012)*(1-ss((z-(zS+.028))/.013))
dc=.0022*np.exp(-(uu/.0032)**2)-.0008*np.exp(-((np.abs(uu)-.0078)/.004)**2)
P0-=NSu*(dc*A)[:,None]
C0[:,:3]*=1-(np.exp(-(uu/.003)**2)*A)[:,None]*np.array([.18,.28,.28])
print('UL Scham: Mitte vorn mm',np.round(np.array(um)*1000,1).tolist(),'Versatz mm',round(U_OFF*1000,1),'Schritt f/z',round(float(fS),3),round(float(zS),3),'Punkte',int((A>.01).sum()))
ukm.vertices.foreach_set('co',P0.ravel()); ca0.data.foreach_set('color',C0.ravel()); ukm.update()
# ---------------------------------------------------------------- 2. Ult-Haut im selben Bereich
WA_U=gew(uk,ANDERS); WB_U=gew(uk,lambda n:n in BEIN)
HAUT=[i for i,m in enumerate(ukm.materials) if m and m.name=='Haut_Ult'][0]
PU=np.array([v.co[:] for v in ukm.vertices]); NU=np.array([v.normal[:] for v in ukm.vertices])
FL=[p for p in ukm.polygons if p.material_index==HAUT and all(U_UNTEN<PU[j,2]<U_OBEN for j in p.vertices)
    and max(WA_U[j] for j in p.vertices)<.3 and np.mean([WB_U[j] for j in p.vertices])>.5]
# nur das grosse zusammenhaengende Stueck (keine Inselchen)
vi=sorted({j for p in FL for j in p.vertices}); neu_i={j:k for k,j in enumerate(vi)}
par=list(range(len(vi)))
def fi(a):
    while par[a]!=a: par[a]=par[par[a]]; a=par[a]
    return a
for p in FL:
    r0=fi(neu_i[p.vertices[0]])
    for j in p.vertices[1:]: par[fi(neu_i[j])]=r0
ro=np.array([fi(k) for k in range(len(vi))]); gr,cnt=np.unique(ro,return_counts=True); gross=set(gr[cnt>500])
FL=[p for p in FL if ro[neu_i[p.vertices[0]]] in gross]
print('UL Ult-Stuecke',sorted(cnt.tolist())[-6:],'Flaechen',len(FL))
vi=sorted({j for p in FL for j in p.vertices}); neu_i={j:k for k,j in enumerate(vi)}
# Form: auf die alte Oberflaeche der Daemonin (nach aussen zeigende Flaeche entlang der Normalen), HAUT_TIEFE darunter
def tiefe(p,n):
    n=Vector(n); o_=Vector(p)+n*.012; rest=.045
    for _ in range(5):
        h=bvhD.ray_cast(o_,-n,rest)
        if h[0] is None: return None
        if h[1].dot(n)>.3: return (Vector(p)-h[0]).dot(n)
        d_=(h[0]-o_).length+1e-4; o_=o_-n*d_; rest-=d_
        if rest<=0: return None
    return None
nb=[set() for _ in vi]
for p in FL:
    q=[neu_i[j] for j in p.vertices]
    for a in range(len(q)): nb[q[a]].add(q[a-1]); nb[q[a-1]].add(q[a])
nb=[list(s) for s in nb]
# Verschiebung entlang weich gemittelter Normalen (statt der eigenen): so behaelt die Haut im Kleinen die Form des Ult-Koerpers
# (Pofalte, Scham), und in engen Mulden laufen die Verschiebungen nicht ineinander (sonst Knubbel)
EA=np.array([(a,b) for a,n in enumerate(nb) for b in n if a<b])
NS=NU[vi].copy()
for _ in range(25):
    S=NS.copy(); np.add.at(S,EA[:,0],NS[EA[:,1]]); np.add.at(S,EA[:,1],NS[EA[:,0]]); NS=S/np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9)
off=np.full(len(vi),np.nan)
for k,j in enumerate(vi):
    t_=tiefe(PU[j],NS[k])
    if t_ is not None: off[k]=np.clip(t_+HAUT_TIEFE,-.010,.032)
# im Schoss nicht abformen (dort hatte die alte Figur unter dem Body Details): Abstand nur von aussen her verteilt
SCH=(np.abs(PU[vi,0]-.005)<.075)&(PU[vi,2]>.76)&(PU[vi,2]<1.0)&(PU[vi,1]<cH[1]+.03)
off[SCH]=np.nan
# Pofalte: dort trifft der Strahl leicht die gegenueberliegende Backe bzw. Reste der alten Kleidung. Abstand nur von den Backen her.
# Das Becken steht im Ruhezustand etwas gedreht: die Falte liegt von PC aus unter dem Winkel PW (gemessen an der Daemonin).
PC=np.array([.005,-.1325]); PW=np.radians(-21); eL=np.array([np.cos(PW),-np.sin(PW)]); eB=np.array([np.sin(PW),np.cos(PW)])
def pofalte(Q):
    u=(Q[:,:2]-PC)@eL; v=(Q[:,:2]-PC)@eB; return u,v
uP_,vP_=pofalte(PU[vi])
SPO=(np.abs(uP_)<.05)&(PU[vi,2]>.76)&(PU[vi,2]<1.08)&(vP_>-.02)
off[SPO]=np.nan; print('UL Pofalte frei',int(SPO.sum()))
fest=~np.isnan(off); print('UL Schoss frei',int(SCH.sum()),'Abstand gefunden',int(fest.sum()),'von',len(vi),'mm',np.round(np.nanpercentile(off,[0,5,50,95,100])*1000,1))
o_=np.where(fest,off,np.nanmedian(off))
for _ in range(300): o_=np.where(fest,off,np.array([np.mean(o_[n]) if n else o_[k] for k,n in enumerate(nb)]))
# Kanten und Falten der alten Kleidung nicht abformen: kraeftig glaetten. Nah an verbliebener Kleidung (Strumpfbaender,
# Stiefel) und am Rockbund nie weiter nach aussen als gemessen; am Rock wird unten nachgeprueft.
PK=np.array([v.co[:] for v in bm.verts if U_UNTEN-.03<v.co.z<U_OBEN+.03]); kK=KDTree(len(PK))
for i,c in enumerate(PK): kK.insert(c,i)
kK.balance()
dK=np.array([kK.find(c)[2] for c in PU[vi]]); fest_w=np.maximum(ss((.03-dK)/.02),ss((PU[vi,2]-(Z_OBEN-.03))/.02))
for _ in range(40):
    m_=np.array([.5*o_[k]+.5*np.mean(o_[n]) if n else o_[k] for k,n in enumerate(nb)])
    o_=np.where(fest_w>.5,np.maximum(m_,off_f:=np.where(fest,off,m_)),m_)*1.0
o_=fest_w*np.maximum(o_,np.where(fest,off,o_))+(1-fest_w)*o_
# Am Schritt laufen Innenschenkel und Scham eng zusammen: dort wird die Haut als Ganzes verschoben (die Form des Ult-Koerpers bleibt genau)
dS=np.linalg.norm(PU[vi]-PU[iS],axis=1); wc=1-ss((dS-.03)/.045); kern=wc>.5
nm=(NS[kern]*o_[kern,None]).mean(0); DISP=(1-wc)[:,None]*(NS*o_[:,None])+wc[:,None]*nm[None,:]
PF=PU[vi]-DISP
print('UL Schritt: Verschiebung dort mm (5/50/95 %)',np.round(np.percentile(o_[kern],[5,50,95])*1000,1).tolist(),'gemeinsam mm',np.round(nm*1000,1).tolist())
print('UL Verschiebung mm (5/50/95 %)',np.round(np.percentile(o_,[5,50,95])*1000,1).tolist())
# ---------------------------------------------------------------- 3. Gewichte: Ult, nahe an verbliebener Daemonin deren Gewichte
ugn=[g.name for g in uk.vertex_groups]
for n_ in ugn:
    if n_ not in dm.vertex_groups: dm.vertex_groups.new(name=n_)
dgn=[g.name for g in dm.vertex_groups]; gidx={n_:dm.vertex_groups[n_].index for n_ in dgn}
GW=[]
for k,j in enumerate(vi):
    w={}
    for e in ukm.vertices[j].groups:
        if e.weight>1e-4: w[gidx[ugn[e.group]]]=e.weight
    s=sum(w.values()) or 1; w={a:b/s for a,b in w.items()}
    near=kR.find_n(PF[k],4)
    d0=near[0][2] if near else 9
    a=float(ss((.035-d0)/.025)) if near else 0.0 # 1 bis 1 cm, 0 ab 3,5 cm
    if a>0:
        wd={}; ws=0
        for co,i,d in near:
            f_=1/(d+.003); ws+=f_
            for g,x in bm.verts[i][dl].items(): wd[g]=wd.get(g,0)+x*f_
        sd=sum(wd.values()) or 1; wd={g:x/sd for g,x in wd.items()}
        w={g:(1-a)*w.get(g,0)+a*wd.get(g,0) for g in set(w)|set(wd)}
    gs=sorted(((x,g) for g,x in w.items() if x>1e-4),reverse=True)[:4]; s=sum(x for x,_ in gs) or 1
    GW.append({g:x/s for x,g in gs})
# in der Pofalte die Gewichte beider Backen weich mischen (sonst Knubbel beim Laufen, wenn ein Oberschenkel die Falte zieht)
GG=sorted({g for w in GW for g in w}); gi_={g:i for i,g in enumerate(GG)}; WM=np.zeros((len(GW),len(GG)))
for k,w in enumerate(GW):
    for g,x in w.items(): WM[k,gi_[g]]=x
u_,v_=pofalte(PF)
wW=np.clip(1.5*ss((.06-np.abs(u_))/.03)*ss((PF[:,2]-.78)/.04)*ss((1.09-PF[:,2])/.03)*ss((v_+.08)/.03),0,1)
for _ in range(40): WM=WM+(np.array([WM[n].mean(0) if n else WM[k] for k,n in enumerate(nb)])-WM)*(.6*wW)[:,None]
for k in np.nonzero(wW>.01)[0]:
    o=np.argsort(-WM[k])[:4]; s=WM[k,o].sum() or 1; GW[k]={GG[i]:WM[k,i]/s for i in o if WM[k,i]>1e-4}
# ---------------------------------------------------------------- 4. ins Netz der Daemonin, Material Haut_Ult
mh=bpy.data.materials['Haut_Ult']
if mh.name not in [m.name for m in me.materials if m]: me.materials.append(mh)
MI=[m.name for m in me.materials].index(mh.name)
uvU=ukm.uv_layers[0].data
# Hautschattierung des Ult-Koerpers (Vertexfarben "Farbe": nur Tiefe und Waerme, keine Details) fuer die neue Haut, alte Punkte weiss
ca_u=ukm.color_attributes['Farbe']; CU=np.empty(len(ukm.vertices)*4,np.float32); ca_u.data.foreach_get('color',CU); CU=CU.reshape(-1,4)
for c_ in list(me.color_attributes): me.color_attributes.remove(c_)
cl=bm.verts.layers.float_color.new('Farbe')
for v in bm.verts: v[cl]=(1.0,1.0,1.0,1.0)
nv=[]
for k in range(len(vi)):
    v=bm.verts.new(PF[k]); nv.append(v); v[cl]=(*CU[vi[k],:3],1.0)
    for g,x in GW[k].items(): v[dl][g]=x
n_f=0
for p in FL:
    try: f=bm.faces.new([nv[neu_i[j]] for j in p.vertices])
    except ValueError: continue
    f.material_index=MI; f.smooth=True; n_f+=1
    for l,li in zip(f.loops,p.loop_indices): l[uvl].uv=uvU[li].uv
bm.to_mesh(me); bm.free()
me.color_attributes.active_color=me.color_attributes['Farbe']
print('UL neu: Punkte',len(vi),'Flaechen',n_f,'Netz',len(me.vertices),len(me.polygons),'Materialien',[m.name for m in me.materials])
# ---------------------------------------------------------------- 4b. Rock eng an den Koerper: Bund liegt an, nach unten fallen die Rueschen weich weiter
# Je Winkel/Hoehe ruecken alle Punkte des Rocks gleich weit nach innen (Falten und Lagen bleiben). Abstand zur konvexen Huelle des
# Koerpers (ohne Arme): am Bund 4 mm, unten 2,5 cm, unten nur zum Teil (Rueschen stehen weiter etwas ab). Die Rock-Knochen ruecken mit.
from mathutils.geometry import convex_hull_2d
me.update()
PD=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',PD); PD=PD.reshape(-1,3)
koer=PD[gew(dm,ANDERS)<.3]
ZG=np.arange(.85,1.135,.01); NZ=len(ZG); TG=np.radians(np.arange(72)*5.0); DV=np.stack([np.sin(TG),-np.cos(TG)],1)
HB=np.full((72,NZ),np.nan)
for b,z in enumerate(ZG):
    q=koer[np.abs(koer[:,2]-z)<.006][:,:2]-cH[:2]
    if len(q)<10: continue
    h_=q[convex_hull_2d([tuple(x) for x in q])]; e=np.roll(h_,-1,0)-h_; n=np.stack([e[:,1],-e[:,0]],1)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9); c=(n*h_).sum(1); n[c<0]*=-1; c=np.abs(c); dn=DV@n.T
    HB[:,b]=np.where(dn>1e-6,c[None,:]/np.maximum(dn,1e-6),9).min(1)
RR=np.empty(len(rk.data.vertices)*3); rk.data.vertices.foreach_get('co',RR); RR=RR.reshape(-1,3)
def polar(P):
    q=P[:,:2]-cH[:2]; return q,np.linalg.norm(q,axis=1),np.degrees(np.arctan2(q[:,0],-q[:,1]))%360
qR,rR_,tR_=polar(RR)
RMIN=np.full((72,NZ),9.0); np.minimum.at(RMIN,(np.round(tR_/5).astype(int)%72,np.clip(np.round((RR[:,2]-ZG[0])/.01).astype(int),0,NZ-1)),rR_)
RM=RMIN.copy()
for a in (-1,0,1):
    for b in (-1,0,1): RM=np.minimum(RM,np.roll(np.roll(RMIN,a,0),b,1))
ok=(RM<9)&np.isfinite(HB)
LUECKE=np.interp(ZG,[.88,1.06],[.025,.004]); ANTEIL=np.interp(ZG,[.88,1.05],[.45,1.0])
DR=np.where(ok,np.maximum(0,RM-np.nan_to_num(HB,nan=9)-LUECKE)*ANTEIL,0.0)
for i in range(72):
    d_=np.nonzero(ok[i])[0]
    if len(d_):
        for b in range(NZ):
            if not ok[i,b]: DR[i,b]=DR[i,d_[np.argmin(np.abs(d_-b))]]
gk=np.exp(-.5*(np.arange(-6,7)/2.0)**2); gk/=gk.sum()
DS=np.stack([np.convolve(np.r_[DR[-6:,b],DR[:,b],DR[:6,b]],gk,'valid') for b in range(NZ)],1)
gz_=np.exp(-.5*(np.arange(-3,4)/1.2)**2); gz_/=gz_.sum()
DS=np.stack([np.convolve(np.r_[[DS[i,0]]*3,DS[i],[DS[i,-1]]*3],gz_,'valid') for i in range(72)])
DS=np.minimum(DS,np.where(ok,np.maximum(0,RM-np.nan_to_num(HB,nan=9)-.003),np.inf))
def feld(F_,P):
    q,r,t=polar(P); ft=t/5.0; i0=np.floor(ft).astype(int)%72; i1=(i0+1)%72; a=ft-np.floor(ft)
    fz=np.clip((P[:,2]-ZG[0])/.01,0,NZ-1.001); j0=np.floor(fz).astype(int); j1=j0+1; b=fz-j0
    return q,r,(F_[i0,j0]*(1-a)+F_[i1,j0]*a)*(1-b)+(F_[i0,j1]*(1-a)+F_[i1,j1]*a)*b
def enger(P):
    q,r,D_=feld(DS,P); neu=P.copy(); neu[:,:2]=cH[:2]+q*(np.maximum(r-D_,1e-4)/np.maximum(r,1e-4))[:,None]; return neu,D_
RN,DRk=enger(RR)
HBf=np.nan_to_num(HB,nan=0.0); bund=RR[:,2]>1.08
_,r0,hb0=feld(HBf,RR); _,r1,hb1=feld(HBf,RN)
print('UL Rock enger mm: Median',round(float(np.median(DRk))*1000,1),'95%',round(float(np.percentile(DRk,95))*1000,1),'max',round(float(DRk.max())*1000,1),
      '| Bund zur Huelle mm (Median) vorher',round(float(np.median((r0-hb0)[bund]))*1000,1),'nachher',round(float(np.median((r1-hb1)[bund]))*1000,1),
      '| Punkte naeher als 2 mm an der Huelle',int(((r1-hb1)<.002).sum()))
rk.data.vertices.foreach_set('co',RN.ravel()); rk.data.update()
bpy.context.view_layer.objects.active=ao; ao.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
eb=[b for b in ao.data.edit_bones if b.name.startswith('rock')]
H0=np.array([b.head[:] for b in eb]); T0=np.array([b.tail[:] for b in eb]); H1,_=enger(H0); T1,_=enger(T0)
for b,h,t in zip(eb,H1,T1): b.head=Vector(h); b.tail=Vector(t)
bpy.ops.object.mode_set(mode='OBJECT')
def seg(p,a,b):
    ab=b-a; t=np.clip(((p-a)@ab)/(ab@ab),0,1); return np.linalg.norm(p-(a+np.outer(t,ab)),axis=1)
dk=lambda T:np.minimum(seg(T,bk('thighR'),bk('shinR')),seg(T,bk('thighL'),bk('shinL')))
print('UL Rock-Knochen',len(eb),'Gelenke naeher als 9,5 cm an den Beinkapseln: vorher',int((dk(T0)<.095).sum()),'nachher',int((dk(T1)<.095).sum()))
R_=RN
# ---------------------------------------------------------------- 5. Kontrolle: Abstand zum Rock (Ruhelage), radial um die Hueftachse
NT,DZ=72,.01
def bins(P): return (winkel(P)/5).astype(int)%72, np.clip((P[:,2]/DZ).astype(int),0,199)
tR,zR=bins(R_); rR=np.hypot(R_[:,0]-cH[0],R_[:,1]-cH[1]); IN=np.full((NT,200),9.0); np.minimum.at(IN,(tR,zR),rR)
tS,zS=bins(PF); rS=np.hypot(PF[:,0]-cH[0],PF[:,1]-cH[1]); m=(IN[tS,zS]<9)
print('UL Haut naeher als 3 mm am Rock (Punkte)',int((m&(rS>IN[tS,zS]-.003)).sum()),'davon ausserhalb',int((m&(rS>IN[tS,zS])).sum()))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_unterleib.blend',compress=True); print('UL gespeichert')
