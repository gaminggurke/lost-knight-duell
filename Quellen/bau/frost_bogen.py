# Schritt 4 (Frostschuetzin, nach flamme_bogen.py): eigener Reflexbogen (prozedural, weiss-silber, 1.10 m Spitze-Spitze, blaue Quasten),
# Sehne (Enden an den Ohren, Mitte am Knochen "sehne") und Pfeil (weisser Schaft, blaue Federn, Knochen "pfeil" an handR).
# Aufruf: blender -b -Y --python frost_bogen.py -- <work/frost> [DREH]   (liest frost_aermel.blend, schreibt frost_bogen.blend, bogen.json)
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
ARG=sys.argv[sys.argv.index('--')+1:]; W=ARG[0].rstrip('/')+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_masse import J,L,K,BOGEN_LAENGE,BOGEN_ACHSE
bpy.ops.wm.open_mainfile(filepath=W+'frost_aermel.blend'); sc=bpy.context.scene; ao=bpy.data.objects['Skelett']; fr=bpy.data.objects['Frost']
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
G=Vector(J['griff']); EU=Vector(BOGEN_ACHSE.tolist()).normalized()
# Ruecken (weg von der Sehne): wie bei der Flammenschuetzin senkrecht zur Achse nach aussen, um DREH Grad nach hinten gedreht,
# damit die Sehne in Ruhe vor dem Unterarm (Unteraermel) vorbeilaeuft
DREH=float(ARG[1]) if len(ARG)>1 else 14.0
EB0=Vector((EU.z,0,-EU.x)).normalized(); EB=(Matrix.Rotation(math.radians(DREH),3,EU)@EB0).normalized(); ES=EU.cross(EB)
lok=lambda p: ((p-G).dot(EU),(p-G).dot(EB),(p-G).dot(ES)); welt=lambda a,b,c: G+EU*a+EB*b+ES*c
# --- Mittellinie der oberen Haelfte ueber den Biegewinkel phi(s): Griff gerade, Wurfarm biegt zur Sehne (-b), Knie mit Knick nach vorn, gerades Ohr (Siyah)
S0,S1,S2,S3=.06,.40,.47,.58; P1,P2=math.radians(-45),math.radians(25)
NS=1200; s_=np.linspace(0,S3,NS)
def winkel(s):
    if s<S0: return 0.
    if s<S1: return P1*((s-S0)/(S1-S0))**1.25
    if s<S2: return P1+(P2-P1)*float(ss((s-S1)/(S2-S1)))
    return P2
ph=np.array([winkel(s) for s in s_]); ds=np.diff(s_,prepend=0)
A=np.cumsum(np.cos(ph)*ds); B=np.cumsum(np.sin(ph)*ds); SKAL=(BOGEN_LAENGE/2)/A[-1]; A*=SKAL; B*=SKAL; SL=s_*SKAL
def dims(s):  # (Dicke zur Sehne, Breite quer) ueber die Bogenlaenge s (unskaliert)
    if s<.055: return .032,.028
    if s<.12: k=float(ss((s-.055)/.065)); return .032+(.020-.032)*k,.028+(.040-.028)*k
    if s<S1: k=(s-.12)/(S1-.12); return .020+(.012-.020)*k,.040+(.022-.040)*k
    if s<S2: k=float(ss((s-S1)/(S2-S1))); return .012+(.016-.012)*k,.022+(.018-.022)*k
    k=(s-S2)/(S3-S2); return .016+(.011-.016)*k,.018+(.013-.018)*k
TH=np.array([dims(s)[0] for s in s_]); WD=np.array([dims(s)[1] for s in s_])
# Spitzen rund schliessen
kap=s_>S3-.010; q=np.clip((s_[kap]-(S3-.010))/.010,0,1); f_=np.sqrt(np.clip(1-q*q,0,1))*.85+.15; TH[kap]*=f_; WD[kap]*=f_
BAUCH=B-np.cos(ph)*TH/2  # Bauchseite (zur Sehne) in b
ibr=int(np.argmin(BAUCH)); BSTR=float(BAUCH[ibr])
print('BOGEN Skalierung',round(SKAL,4),'Spitze a',round(A[-1],3),'b',round(B[-1],3),'Knie (tiefster Bauch) s',round(SL[ibr],3),'a',round(A[ibr],3),'b',round(BSTR,3),'Bogenlaenge entlang',round(2*SL[-1],3))
# Stationen (ca. alle 5 mm, an den Uebergaengen dichter)
st=[0]
for i in range(1,NS):
    s=s_[i]; d=.0025 if (abs(s-S0)<.012 or abs(s-S1)<.02 or abs(s-S2)<.02 or s>S3-.012) else .005
    if s-s_[st[-1]]>=d-1e-9: st.append(i)
if st[-1]!=NS-1: st.append(NS-1)
st=np.array(st)
# --- Netz: ein Rohr von der unteren zur oberen Spitze
NSEG=16; bm=bmesh.new(); ringe=[]; info=[]
def station(i,sg):
    a,b,p=A[i],B[i],ph[i]
    if sg<0: a=-a; nw=EU*(math.sin(p))+EB*math.cos(p)
    else: nw=EU*(-math.sin(p))+EB*math.cos(p)
    c=welt(a,b,0); vs=[]
    for k in range(NSEG):
        an=2*math.pi*k/NSEG; vs.append(bm.verts.new(c+nw*(TH[i]/2*math.cos(an))+ES*(WD[i]/2*math.sin(an))))
    ringe.append(vs); info.append((sg*s_[i],i))
for i in st[::-1][:-1]: station(i,-1)
for i in st: station(i,1)
bm.verts.ensure_lookup_table()
# Materialien: 0 Silber (Wurfarme), 1/2 Griffwicklung dunkel/hell blau, 3 Eisblau (Einlage, Baender, Spitzen), 4 Quaste, 5 Silberring
def mat_of(s,k,ir):
    a=abs(s)
    if a<.055: return 1 if (ir+(k//8))%2==0 else 2
    if a<.066: return 5
    if S1-.004<a<S1+.012: return 3
    if a>S3-.014: return 3
    if .085<a<S1-.03 and k in (15,0,1): return 3
    return 0
for r in range(len(ringe)-1):
    s=(info[r][0]+info[r+1][0])/2
    for k in range(NSEG):
        f=bm.faces.new((ringe[r][k],ringe[r][(k+1)%NSEG],ringe[r+1][(k+1)%NSEG],ringe[r+1][k])); f.material_index=mat_of(s,k,r); f.smooth=True
for rg,sg in ((ringe[0],-1),(ringe[-1],1)):
    c=bm.verts.new(sum((v.co for v in rg),Vector())/NSEG)
    for k in range(NSEG):
        f=bm.faces.new((rg[k],rg[(k+1)%NSEG],c)); f.material_index=3; f.smooth=True
NBOGEN=len(bm.verts)
# --- Quasten (starr): kleine Silberperle, blaue Fransen; an beiden Spitzen und zwei unter dem Griff
QU=[]
def quaste(top,laenge,r0,r1,knochen):
    d=-EU; u=ES; w=d.cross(u).normalized(); v0=len(bm.verts)
    # Schnur
    cord=[]; 
    for j,t in enumerate((0,.012)):
        cord.append([bm.verts.new(top+d*t+(u*math.cos(2*math.pi*k/6)+w*math.sin(2*math.pi*k/6))*.0012) for k in range(6)])
    for k in range(6): bm.faces.new((cord[0][k],cord[0][(k+1)%6],cord[1][(k+1)%6],cord[1][k])).material_index=4
    # Perle
    pc=top+d*.018; pr=[]
    for j in range(7):
        t=j/6; z=-math.cos(math.pi*t)*.006; rr=math.sin(math.pi*t)*.0062+.0004
        pr.append([bm.verts.new(pc+d*z+(u*math.cos(2*math.pi*k/12)+w*math.sin(2*math.pi*k/12))*rr) for k in range(12)])
    for j in range(6):
        for k in range(12): f=bm.faces.new((pr[j][k],pr[j][(k+1)%12],pr[j+1][(k+1)%12],pr[j+1][k])); f.material_index=5; f.smooth=True
    # Fransen: Sternrohr, unten ungleich lang
    n=20; top2=pc+d*.005; rings=[]
    for j in range(7):
        t=j/6; rr=r0+(r1-r0)*t**.8
        ring=[]
        for k in range(n):
            ra=rr*(1.0 if k%2==0 else .72); ll=laenge*(1 if j<6 else (1-.18*((k*7)%5)/4))
            ring.append(bm.verts.new(top2+d*(ll*t if j<6 else ll)+(u*math.cos(2*math.pi*k/n)+w*math.sin(2*math.pi*k/n))*ra))
        rings.append(ring)
    for j in range(6):
        for k in range(n): f=bm.faces.new((rings[j][k],rings[j][(k+1)%n],rings[j+1][(k+1)%n],rings[j+1][k])); f.material_index=4; f.smooth=True
    c=bm.verts.new(top2+d*laenge*.97)
    for k in range(n): f=bm.faces.new((rings[-1][k],rings[-1][(k+1)%n],c)); f.material_index=4; f.smooth=True
    QU.append((v0,len(bm.verts),knochen))
ispitze=NS-1
for sg,kn in ((1,'bogen_o2'),(-1,'bogen_u2')):
    a,b=A[ispitze]*sg,B[ispitze]; quaste(welt(a-.004*sg,b+.002,0)-EU*.002,.075,.0045,.010,kn)
for c_,ll in ((.007,.10),(-.007,.085)):
    quaste(welt(-.060,TH[0]/2*.6,c_),ll,.004,.009,'bogen')
bm.normal_update(); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
bmb=bpy.data.meshes.new('Bogen'); bm.to_mesh(bmb); bm.free()
MATS=[('Bogen_Silber',(.86,.89,.93),.45,.28),('Bogen_Griff_dunkel',(.08,.20,.48),0,.62),('Bogen_Griff_hell',(.20,.42,.78),0,.55),('Bogen_Eis',(.42,.70,.95),.15,.30),
      ('Bogen_Quaste',(.16,.40,.86),0,.72),('Bogen_Ring',(.70,.75,.82),.85,.25)]
for n_,col,met,rau in MATS:
    mt=bpy.data.materials.new(n_); mt.use_nodes=True; b_=[q for q in mt.node_tree.nodes if q.type=='BSDF_PRINCIPLED'][0]
    b_.inputs['Base Color'].default_value=(*col,1); b_.inputs['Metallic'].default_value=met; b_.inputs['Roughness'].default_value=rau; mt.diffuse_color=(*col,1); bmb.materials.append(mt)
bo=bpy.data.objects.new('Bogen',bmb); sc.collection.objects.link(bo)
P=np.empty(len(bmb.vertices)*3); bmb.vertices.foreach_get('co',P); P=P.reshape(-1,3); LA=np.array([lok(Vector(p)) for p in P])
H=float(LA[:NBOGEN,0].max()); print('BOGEN Punkte',len(P),'davon Rohr',NBOGEN,'Laenge',round(2*H,3),'Spitze oben',[round(c,3) for c in welt(H,B[-1],0)])
# --- Sehne: Kerbe am Ohr (Bauchseite, 15 mm vor der Spitze) -> am Ohr entlang bis zum Knie -> gerade zur Mitte
RS=.0019
ik=int(np.searchsorted(s_,S3-.015)); 
def bauchpkt(i,sg):
    a,b,p=A[i],B[i],ph[i]; n=np.array([-math.sin(p),math.cos(p)]); q=np.array([a,b])-n*(TH[i]/2+RS)
    return welt(q[0]*sg,q[1],0)
oben=[bauchpkt(i,1) for i in range(ik,ibr,-max(1,(ik-ibr)//8))]+[bauchpkt(ibr,1)]
MS=welt(0,BSTR-RS,0); BR=oben[-1]; NT=oben[0]; NB=bauchpkt(ik,-1)
NG=10; gerade=[BR+(MS-BR)*(k/NG) for k in range(1,NG)]
unten=[bauchpkt(i,-1) for i in range(ik,ibr,-max(1,(ik-ibr)//8))]+[bauchpkt(ibr,-1)]
pts=oben+gerade+[MS]+[MS+(unten[-1]-MS)*(k/NG) for k in range(1,NG)]+unten[::-1]
gb=float(LA[:NBOGEN][np.abs(LA[:NBOGEN,0])<.05,1].min()); BS=float(BSTR-RS)
print('SEHNE b',round(BS,4),'Griff Bauch',round(gb,4),'Standhoehe ab Griffmitte',round(-BS,3),'ab Griffvorderseite',round(gb-BS,3),'Punkte',len(pts))
# --- Knochen
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT'); eb=ao.data.edit_bones
def neu(n,h,t,p):
    b=eb.new(n); b.head=h; b.tail=t; b.parent=eb[p]; return b
def kurve(s,sg=1):
    i=int(np.searchsorted(s_,s)); return welt(A[min(i,NS-1)]*sg,B[min(i,NS-1)],0)
SK1,SK2=.085,.43
neu('bogen',G,G+EU*.10,'handL')
neu('bogen_o1',kurve(SK1),kurve(SK2),'bogen'); neu('bogen_o2',kurve(SK2),kurve(S3),'bogen_o1')
neu('bogen_u1',kurve(SK1,-1),kurve(SK2,-1),'bogen'); neu('bogen_u2',kurve(SK2,-1),kurve(S3,-1),'bogen_u1')
neu('sehne',MS,MS-EB*.08,'bogen')
# Pfeil in der rechten Hand: nach unten-vorn, Kerbe hinter der Handflaeche (wie Flammenschuetzin)
hr=bpy.data.objects['HandR']; HP=np.empty(len(hr.data.vertices)*3); hr.data.vertices.foreach_get('co',HP); HP=HP.reshape(-1,3); PALM=Vector(HP.mean(0))
hd=(Vector(J['haR'].tolist())-Vector(J['wrR'].tolist())).normalized(); PD=(hd*.25+Vector((0,-.15,-1))).normalized(); PL=.85; PN=PALM-PD*.10; PT=PN+PD*PL
neu('pfeil',PN,PT,'handR')
bpy.ops.object.mode_set(mode='OBJECT')
def gruppe(ob,n,idx,w):
    g=ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)
    for i,wi in zip(idx,w):
        if wi>.003: g.add([int(i)],float(wi),'REPLACE')
# --- Gewichte Bogen: Griff fest, Wurfarm (o1) weich, Ohr (o2) ab dem Knie starr
sv=np.zeros(NBOGEN); 
for r,(s,i) in enumerate(info): sv[r*NSEG:(r+1)*NSEG]=s
sv[NBOGEN-2]=-S3; sv[NBOGEN-1]=S3
aa=np.abs(sv); w1=ss((aa-SK1+.02)/.05); w2=ss((aa-SK2+.03)/.04); idx=np.arange(NBOGEN)
for sg,(n1,n2) in ((1,('bogen_o1','bogen_o2')),(-1,('bogen_u1','bogen_u2'))):
    m=(sv*sg)>0; gruppe(bo,'bogen',idx[m],(1-w1)[m]); gruppe(bo,n1,idx[m],(w1*(1-w2))[m]); gruppe(bo,n2,idx[m],(w1*w2)[m])
m=sv==0; gruppe(bo,'bogen',idx[m],np.ones(int(m.sum())))
for v0,v1,kn in QU: gruppe(bo,kn,list(range(v0,v1)),[1.]*(v1-v0))
bo.parent=ao; md=bo.modifiers.new('Skelett','ARMATURE'); md.object=ao
# --- Sehne als duenner Zylinder
def zylinder(name,pts,rad,nseg=8):
    vs=[]; fc=[]; ring=[]
    for k,p in enumerate(pts):
        d=(pts[min(k+1,len(pts)-1)]-pts[max(k-1,0)]).normalized(); u=ES.copy(); u=(u-d*u.dot(d)).normalized(); w=d.cross(u)
        ring.append([len(vs)+q for q in range(nseg)]); vs+=[p+(u*math.cos(2*math.pi*q/nseg)+w*math.sin(2*math.pi*q/nseg))*rad for q in range(nseg)]
    for k in range(len(pts)-1):
        for q in range(nseg): fc.append([ring[k][q],ring[k][(q+1)%nseg],ring[k+1][(q+1)%nseg],ring[k+1][q]])
    c0=len(vs); vs.append(pts[0]); c1=len(vs); vs.append(pts[-1])
    for q in range(nseg): fc.append([ring[0][(q+1)%nseg],ring[0][q],c0]); fc.append([ring[-1][q],ring[-1][(q+1)%nseg],c1])
    m=bpy.data.meshes.new(name); m.from_pydata([v[:] for v in vs],[],fc); m.validate(); bm_=bmesh.new(); bm_.from_mesh(m); bmesh.ops.recalc_face_normals(bm_,faces=bm_.faces[:]); bm_.to_mesh(m); bm_.free()
    for p in m.polygons: p.use_smooth=True
    return m,ring,c0,c1
sm,ring,c0,c1=zylinder('Sehne',pts,RS,6)
mat=bpy.data.materials.new('Sehne'); mat.use_nodes=True; b_=[n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; b_.inputs['Base Color'].default_value=(.90,.93,.97,1); b_.inputs['Roughness'].default_value=.5; sm.materials.append(mat)
so=bpy.data.objects.new('Sehne',sm); sc.collection.objects.link(so)
no_=len(oben); ng=NG  # Ringe: 0..no_-1 am oberen Ohr, dann gerade bis MS (Index no_-1+NG), dann gerade bis zum unteren Knie, dann unteres Ohr
imid=no_-1+NG
for k,rg in enumerate(ring):
    if k<=no_-1: gruppe(so,'bogen_o2',rg,[1.]*len(rg))
    elif k<=imid: t=(k-(no_-1))/NG; gruppe(so,'bogen_o2',rg,[1-t]*len(rg)); gruppe(so,'sehne',rg,[t]*len(rg))
    elif k<=imid+NG: t=(k-imid)/NG; gruppe(so,'sehne',rg,[1-t]*len(rg)); gruppe(so,'bogen_u2',rg,[t]*len(rg))
    else: gruppe(so,'bogen_u2',rg,[1.]*len(rg))
gruppe(so,'bogen_o2',[c0],[1]); gruppe(so,'bogen_u2',[c1],[1])
so.parent=ao; md=so.modifiers.new('Skelett','ARMATURE'); md.object=ao
# --- Pfeil: weisser Schaft, Silberspitze, blaue Federn (lokal entlang +Y = Knochenrichtung)
vs=[]; fc=[]; fm=[]
def add_ring(y,r,n=10,ell=1.0):
    st_=len(vs)
    for q in range(n): a_=2*math.pi*q/n; vs.append((r*math.cos(a_),y,r*ell*math.sin(a_)))
    return list(range(st_,st_+n))
def verbinde(r1,r2,m):
    n=len(r1)
    for q in range(n): fc.append([r1[q],r1[(q+1)%n],r2[(q+1)%n],r2[q]]); fm.append(m)
def deckel(rg,y,m,rev):
    c=len(vs); vs.append((0,y,0)); n=len(rg)
    for q in range(n): fc.append([rg[(q+1)%n],rg[q],c] if rev else [rg[q],rg[(q+1)%n],c]); fm.append(m)
R0=.0042; k0=add_ring(0,.0050); k1=add_ring(.018,.0050); verbinde(k0,k1,3); deckel(k0,0,3,True)
s0=add_ring(.018,R0); s1=add_ring(PL-.045,R0); verbinde(s0,s1,0)
h0=add_ring(PL-.045,R0*1.05); h1=add_ring(PL-.040,.0105,10,.30); verbinde(s1,h0,2); verbinde(h0,h1,2); hs=len(vs); vs.append((0,PL,0))
n=len(h1)
for q in range(n): fc.append([h1[q],h1[(q+1)%n],hs]); fm.append(2)
for k in range(3):
    a_=2*math.pi*k/3+math.pi/2; ca,sa=math.cos(a_),math.sin(a_); base=len(vs)
    for (y,h) in ((.025,0),(.145,0),(.135,.016),(.045,.013)): vs.append(((R0+h)*ca,y,(R0+h)*sa))
    fc.append([base,base+1,base+2,base+3]); fm.append(1); fc.append([base+3,base+2,base+1,base]); fm.append(1)
pm=bpy.data.meshes.new('Pfeil'); pm.from_pydata(vs,[],fc); pm.validate()
for m_,col,met,rau in (('Pfeil_Schaft',(.88,.90,.93,1),0,.42),('Pfeil_Feder',(.16,.40,.86,1),0,.7),('Pfeil_Spitze',(.78,.85,.93,1),.85,.25),('Pfeil_Kerbe',(.20,.42,.78,1),0,.5)):
    mt=bpy.data.materials.new(m_); mt.use_nodes=True; b_=[q for q in mt.node_tree.nodes if q.type=='BSDF_PRINCIPLED'][0]; b_.inputs['Base Color'].default_value=col; b_.inputs['Metallic'].default_value=met; b_.inputs['Roughness'].default_value=rau; mt.diffuse_color=col; pm.materials.append(mt)
for p,m_ in zip(pm.polygons,fm): p.material_index=m_; p.use_smooth=m_!=1
yv=PD; xv=yv.orthogonal().normalized(); zv=xv.cross(yv); MW=Matrix((xv,yv,zv)).transposed().to_4x4(); MW.translation=PN; pm.transform(MW)
po=bpy.data.objects.new('Pfeil',pm); sc.collection.objects.link(po); po.vertex_groups.new(name='pfeil').add(list(range(len(pm.vertices))),1.0,'REPLACE'); po.parent=ao; md=po.modifiers.new('Skelett','ARMATURE'); md.object=ao
# --- Pruefung: Abstaende zu Koerper und Aermeln in Ruhe
def punkte(ob):
    Q=np.empty(len(ob.data.vertices)*3); ob.data.vertices.foreach_get('co',Q); return Q.reshape(-1,3)
SP=np.array([p[:] for p in pts]); BP=P[:NBOGEN]
for n_ in ('Frost','AermelL','AermelR','HandR','ZugR'):
    if n_ not in bpy.data.objects: continue
    Q=punkte(bpy.data.objects[n_]); far=np.linalg.norm(Q-np.array(G[:]),axis=1)>.075
    Q=Q[far]
    if not len(Q): continue
    def mind(X):
        best=9.; arg=None
        for k in range(0,len(X)):
            d=np.linalg.norm(Q-X[k],axis=1); j=int(np.argmin(d))
            if d[j]<best: best=float(d[j]); arg=(X[k].round(3).tolist(),Q[j].round(3).tolist())
        return best,arg
    print('ABSTAND',n_,'Sehne',[round(mind(SP)[0],3),mind(SP)[1]],'Bogen',[round(mind(BP[::3])[0],3),mind(BP[::3])[1]])
# Faust um den Griff: Punkte des Koerpers nahe am Griff im Bogenraum
Q=punkte(fr); near=np.linalg.norm(Q-np.array(G[:]),axis=1)<.075; QL=np.array([lok(Vector(q)) for q in Q[near]])
print('FAUST Punkte',int(near.sum()),'a',QL[:,0].min().round(3),QL[:,0].max().round(3),'b',QL[:,1].min().round(3),QL[:,1].max().round(3),'c',QL[:,2].min().round(3),QL[:,2].max().round(3))
json.dump(dict(dreh=DREH,form=dict(S=[S0,S1,S2,S3],phi=[math.degrees(P1),math.degrees(P2)],skal=SKAL),griff=list(G),achse=list(EU),ruecken=list(EB),laenge=2*H,halbe=H,sehne_b=BS,standhoehe=float(gb-BS),
    kerbe_oben=list(NT),kerbe_unten=list(NB),knie_oben=list(BR),sehne_mitte=list(MS),
    pfeil=dict(kerbe=list(PN),spitze=list(PT),laenge=PL),knochen=['bogen','bogen_o1','bogen_o2','bogen_u1','bogen_u2','sehne','pfeil']),open(W+'bogen.json.neu','w'),indent=1); os.replace(W+'bogen.json.neu',W+'bogen.json')
bpy.ops.wm.save_as_mainfile(filepath=W+'frost_bogen.blend',compress=True); print('FERTIG')
