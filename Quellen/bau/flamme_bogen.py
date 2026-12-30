# Schritt 4 (Flammenschuetzin): Bogen aus dem Original (obere Haelfte, um den Griff gespiegelt -> symmetrisch, Griff in der Mitte, ~1.46 m),
# neue Sehne (Mitte am Knochen "sehne") und Pfeil (Knochen "pfeil" an handR). Aufruf: blender -b -Y --python flamme_bogen.py -- <work/flamme>
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
W=sys.argv[sys.argv.index('--')+1:][0]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from flamme_masse import J,L,K
bpy.ops.wm.open_mainfile(filepath=W+'flamme_aermel.blend'); sc=bpy.context.scene; ao=bpy.data.objects['Skelett']; fl=bpy.data.objects['Flamme']
with bpy.data.libraries.load(W+'flamme_basis.blend') as (src,dst): dst.meshes=['Flamme']
bme=dst.meshes[0]; lab0=np.load(W+'rig.npz')['lab0']
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
G=Vector(J['griff']); EU=(Vector(J['bspitze'])-Vector(J['bfuss'])).normalized(); EB=Vector((EU.z,0,-EU.x)).normalized(); ES=EU.cross(EB)
lok=lambda p: ((p-G).dot(EU),(p-G).dot(EB),(p-G).dot(ES)); welt=lambda a,b,c: G+EU*a+EB*b+ES*c
# --- Bogenteil aus dem Original
bm=bmesh.new(); bm.from_mesh(bme); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table(); uvl=bm.loops.layers.uv.active
bogen=K['bogen']; weg=[f for f in bm.faces if sum(lab0[v.index]==bogen for v in f.verts)<2]
bmesh.ops.delete(bm,geom=weg,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
AC=.075; r=bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=G+EU*AC,plane_no=EU,clear_inner=True)
# Reste der alten Sehne (duenne Linie neben dem Bogenstab) entfernen
from flamme_masse import BOGEN_Z,BOGEN_X
BPL=[Vector((x_,-.025,z_)) for x_,z_ in zip(BOGEN_X,BOGEN_Z)]
def stababst(p):
    best=9.
    for a,b in zip(BPL[:-1],BPL[1:]):
        q=b-a; t=max(0,min(1,(p-a).dot(q)/q.dot(q))); best=min(best,(p-a-q*t).length)
    return best
rest=[f for f in bm.faces if stababst(f.calc_center_median())>.034]; bmesh.ops.delete(bm,geom=rest,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); print('SEHNENREST Flaechen',len(rest))
# nur das groesste Stueck (obere Haelfte)
seen=set(); teile=[]
for v in bm.verts:
    if v in seen: continue
    st=[v]; seen.add(v); g=[]
    while st:
        q=st.pop(); g.append(q)
        for e in q.link_edges:
            w=e.other_vert(q)
            if w not in seen: seen.add(w); st.append(w)
    teile.append(g)
teile.sort(key=len,reverse=True); print('STUECKE oben',[len(g) for g in teile[:6]]); bmesh.ops.delete(bm,geom=[v for g in teile[1:] for v in g],context='VERTS')
def rgruppen(b):
    rand=[e for e in b.edges if e.is_boundary]; seen=set(); gr=[]
    for e0 in rand:
        if e0 in seen: continue
        st=[e0]; seen.add(e0); g=[]
        while st:
            e=st.pop(); g.append(e)
            for v in e.verts:
                for f_ in v.link_edges:
                    if f_.is_boundary and f_ not in seen: seen.add(f_); st.append(f_)
        gr.append(g)
    return gr
print('SCHNITT Schleifen',[len(g) for g in rgruppen(bm)],'Punkte mit >2 Randkanten',sum(1 for v in bm.verts if sum(e.is_boundary for e in v.link_edges)>2))
A_=np.array([lok(v.co) for v in bm.verts]); print('OBEN a',A_[:,0].min().round(3),A_[:,0].max().round(3),'b',A_[:,1].min().round(3),A_[:,1].max().round(3),'c',A_[:,2].min().round(3),A_[:,2].max().round(3))
# Mittellinie oben (fuer Sehne und Knochen)
amax=A_[:,0].max()
# etwas laenger: um den Griff skalieren, Ziel 1.46 m
SK=1.46/(2*amax*1.0); print('BOGEN halbe Laenge',round(amax,3),'Skalierung',round(SK,3))
for v in bm.verts: v.co=G+(v.co-G)*SK
# Spiegelung um die Ebene senkrecht zur Bogenachse durch den Griff
OBEN_SCHL=[]
for g in rgruppen(bm):
    am=[abs(lok(v.co)[0]-AC*SK) for e in g for v in e.verts]
    if max(am)<.006: OBEN_SCHL.append(g)
    else: bmesh.ops.holes_fill(bm,edges=g,sides=0); print('  Loch (nicht am Schnitt) gefuellt',len(g))
print('SCHNITT zum Verbinden',[len(g) for g in OBEN_SCHL])
geom=bmesh.ops.duplicate(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:]); VM=geom['vert_map']; nv_=[g for g in geom['geom'] if isinstance(g,bmesh.types.BMVert)]; nf_=[g for g in geom['geom'] if isinstance(g,bmesh.types.BMFace)]
for v in nv_:
    a,b,c=lok(v.co); v.co=welt(-a,b,c)
bmesh.ops.reverse_faces(bm,faces=nf_)
bf=[]
for g in OBEN_SCHL:
    gg=[]
    for e in g:
        a_,b2=VM[e.verts[0]],VM[e.verts[1]]; e2=bm.edges.get((a_,b2))
        if e2: gg.append(e2)
    r=bmesh.ops.bridge_loops(bm,edges=list(g)+gg); bf+=r['faces']
print('GRIFF Flaechen',len(bf),'offen danach',sum(1 for e in bm.edges if e.is_boundary),'nicht-mannigfaltig',sum(1 for e in bm.edges if len(e.link_faces)>2))
for f in bf:
    for l_ in f.loops:
        q=[l2 for l2 in l_.vert.link_loops if l2.face not in bf]
        if q: l_[uvl].uv=q[0][uvl].uv
# Standhoehe: Wurfarme zur Sehnenseite biegen (gespannter Bogen, Sehne ~15 cm vor dem Griff), der Griff bleibt in der Faust
KRUMM=.09; H0=max(abs(lok(v.co)[0]) for v in bm.verts)
for v in bm.verts:
    a,b,c=lok(v.co); v.co=welt(a,b-KRUMM*(a/H0)**2,c)
for f in bm.faces: f.smooth=True
bm.normal_update(); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
bmb=bpy.data.meshes.new('Bogen'); bm.to_mesh(bmb); bm.free(); bmb.materials.append(fl.data.materials[0])
bo=bpy.data.objects.new('Bogen',bmb); sc.collection.objects.link(bo)
P=np.empty(len(bmb.vertices)*3); bmb.vertices.foreach_get('co',P); P=P.reshape(-1,3); LA=np.array([lok(Vector(p)) for p in P])
H=float(LA[:,0].max()); print('BOGEN Punkte',len(P),'Laenge',round(2*H,3),'Spitze oben',[round(c,3) for c in welt(H,0,0)])
# Sehnenkerben: Bauchseite (zum Koerper, -b) kurz vor den Spitzen
def kerbe(s):
    m=np.abs(LA[:,0]*s-(H-.025))<.012; return float(LA[m,1].min()) if m.any() else -.05
bk=min(kerbe(1),kerbe(-1)); BS=bk-.002; NT=welt(H-.025,BS,0); NB=welt(-(H-.025),BS,0); MS=welt(0,BS,0)
gb=LA[np.abs(LA[:,0])<.12,1].min(); print('SEHNE b',round(BS,3),'Griff Bauch',round(float(gb),3),'Standhoehe',round(float(gb-BS),3))
# --- Knochen
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT'); eb=ao.data.edit_bones
def neu(n,h,t,p):
    b=eb.new(n); b.head=h; b.tail=t; b.parent=eb[p]; return b
kurve=lambda A: welt(A,-KRUMM*(A/H)**2,0)
neu('bogen',G,G+EU*.10,'handL')
A1=.10*SK/1.06+.0; A2=H*.52
neu('bogen_o1',kurve(A1),kurve(A2),'bogen'); neu('bogen_o2',kurve(A2),kurve(H),'bogen_o1')
neu('bogen_u1',kurve(-A1),kurve(-A2),'bogen'); neu('bogen_u2',kurve(-A2),kurve(-H),'bogen_u1')
neu('sehne',MS,MS-EB*.08,'bogen')
# Pfeil in der rechten Hand: nach unten-vorn, Kerbe hinter der Handflaeche
hr=bpy.data.objects['HandR']; HP=np.empty(len(hr.data.vertices)*3); hr.data.vertices.foreach_get('co',HP); HP=HP.reshape(-1,3); PALM=Vector(HP.mean(0))
hd=(Vector(J['haR'])-Vector(J['wrR'])).normalized(); PD=(hd*.25+Vector((0,-.15,-1))).normalized(); PL=.85; PN=PALM-PD*.10; PT=PN+PD*PL
neu('pfeil',PN,PT,'handR')
bpy.ops.object.mode_set(mode='OBJECT')
# --- Gewichte Bogen: Griff fest, Arme weich in zwei Stuecken
def gruppe(ob,n,idx,w):
    g=ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)
    for i,wi in zip(idx,w):
        if wi>.003: g.add([int(i)],float(wi),'REPLACE')
a=LA[:,0]; aa=np.abs(a); w1=ss((aa-A1+.04)/.08); w2=ss((aa-A2+.06)/.12); idx=np.arange(len(P))
for s,(n1,n2) in ((1,('bogen_o1','bogen_o2')),(-1,('bogen_u1','bogen_u2'))):
    m=(a*s)>0; gruppe(bo,'bogen',idx[m],(1-w1)[m]); gruppe(bo,n1,idx[m],(w1*(1-w2))[m]); gruppe(bo,n2,idx[m],(w1*w2)[m])
bo.parent=ao; md=bo.modifiers.new('Skelett','ARMATURE'); md.object=ao
# --- Sehne: duenner Zylinder Kerbe oben -> Mitte -> Kerbe unten
def zylinder(name,pts,rad,nseg=8):
    vs=[]; fc=[]; ring=[]
    for k,p in enumerate(pts):
        d=(pts[min(k+1,len(pts)-1)]-pts[max(k-1,0)]).normalized(); u=d.orthogonal().normalized(); w=d.cross(u)
        ring.append([len(vs)+q for q in range(nseg)]); vs+=[p+(u*math.cos(2*math.pi*q/nseg)+w*math.sin(2*math.pi*q/nseg))*rad for q in range(nseg)]
    for k in range(len(pts)-1):
        for q in range(nseg): fc.append([ring[k][q],ring[k][(q+1)%nseg],ring[k+1][(q+1)%nseg],ring[k+1][q]])
    c0=len(vs); vs.append(pts[0]); c1=len(vs); vs.append(pts[-1])
    for q in range(nseg): fc.append([ring[0][(q+1)%nseg],ring[0][q],c0]); fc.append([ring[-1][q],ring[-1][(q+1)%nseg],c1])
    m=bpy.data.meshes.new(name); m.from_pydata([v[:] for v in vs],[],fc); m.validate(); bm_=bmesh.new(); bm_.from_mesh(m); bmesh.ops.recalc_face_normals(bm_,faces=bm_.faces[:]); bm_.to_mesh(m); bm_.free()
    for p in m.polygons: p.use_smooth=True
    return m,ring,c0,c1
NS_=12; pts=[NT+(MS-NT)*(k/NS_) for k in range(NS_)]+[MS+(NB-MS)*(k/NS_) for k in range(NS_+1)]
sm,ring,c0,c1=zylinder('Sehne',pts,.0019,6)
mat=bpy.data.materials.new('Sehne'); mat.use_nodes=True; b_=[n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; b_.inputs['Base Color'].default_value=(.86,.80,.72,1); b_.inputs['Roughness'].default_value=.6; sm.materials.append(mat)
so=bpy.data.objects.new('Sehne',sm); sc.collection.objects.link(so)
for k,rg in enumerate(ring):
    t=k/NS_
    if k<=NS_: gruppe(so,'bogen_o2',rg,[1-t]*len(rg)); gruppe(so,'sehne',rg,[t]*len(rg))
    else: t2=(k-NS_)/NS_; gruppe(so,'sehne',rg,[1-t2]*len(rg)); gruppe(so,'bogen_u2',rg,[t2]*len(rg))
gruppe(so,'bogen_o2',[c0],[1]); gruppe(so,'bogen_u2',[c1],[1])
so.parent=ao; md=so.modifiers.new('Skelett','ARMATURE'); md.object=ao
# --- Pfeil: schwarzer Schaft, dunkle Spitze, rote Federn (lokal entlang +Y = Knochenrichtung)
vs=[]; fc=[]; fm=[]
def add_ring(y,r,n=10,ell=1.0):
    st=len(vs)
    for q in range(n): a_=2*math.pi*q/n; vs.append((r*math.cos(a_),y,r*ell*math.sin(a_)))
    return list(range(st,st+n))
def verbinde(r1,r2,m):
    n=len(r1)
    for q in range(n): fc.append([r1[q],r1[(q+1)%n],r2[(q+1)%n],r2[q]]); fm.append(m)
def deckel(rg,y,m,rev):
    c=len(vs); vs.append((0,y,0)); n=len(rg)
    for q in range(n): fc.append([rg[(q+1)%n],rg[q],c] if rev else [rg[q],rg[(q+1)%n],c]); fm.append(m)
R0=.0042; k0=add_ring(0,.0050); k1=add_ring(.018,.0050); verbinde(k0,k1,0); deckel(k0,0,0,True)
s0=add_ring(.018,R0); s1=add_ring(PL-.045,R0); verbinde(s0,s1,0)
h0=add_ring(PL-.045,R0*1.05); h1=add_ring(PL-.040,.0105,10,.30); verbinde(s1,h0,2); verbinde(h0,h1,2); hs=len(vs); vs.append((0,PL,0))
n=len(h1)
for q in range(n): fc.append([h1[q],h1[(q+1)%n],hs]); fm.append(2)
for k in range(3):
    a_=2*math.pi*k/3+math.pi/2; ca,sa=math.cos(a_),math.sin(a_); base=len(vs)
    for (y,h) in ((.025,0),(.145,0),(.135,.016),(.045,.013)): vs.append(((R0+h)*ca,y,(R0+h)*sa))
    fc.append([base,base+1,base+2,base+3]); fm.append(1); fc.append([base+3,base+2,base+1,base]); fm.append(1)
pm=bpy.data.meshes.new('Pfeil'); pm.from_pydata(vs,[],fc); pm.validate()
for m_,col,met,rau in (('Pfeil_Schaft',(.035,.032,.032,1),0,.45),('Pfeil_Feder',(.72,.07,.05,1),0,.7),('Pfeil_Spitze',(.20,.19,.19,1),.85,.35)):
    mt=bpy.data.materials.new(m_); mt.use_nodes=True; b_=[q for q in mt.node_tree.nodes if q.type=='BSDF_PRINCIPLED'][0]; b_.inputs['Base Color'].default_value=col; b_.inputs['Metallic'].default_value=met; b_.inputs['Roughness'].default_value=rau; pm.materials.append(mt)
for p,m_ in zip(pm.polygons,fm): p.material_index=m_; p.use_smooth=m_!=1
yv=PD; xv=yv.orthogonal().normalized(); zv=xv.cross(yv); MW=Matrix((xv,yv,zv)).transposed().to_4x4(); MW.translation=PN; pm.transform(MW)
po=bpy.data.objects.new('Pfeil',pm); sc.collection.objects.link(po); po.vertex_groups.new(name='pfeil').add(list(range(len(pm.vertices))),1.0,'REPLACE'); po.parent=ao; md=po.modifiers.new('Skelett','ARMATURE'); md.object=ao
bpy.data.meshes.remove(bme)
json.dump(dict(krumm=KRUMM,griff=list(G),achse=list(EU),ruecken=list(EB),laenge=2*H,halbe=H,sehne_b=BS,standhoehe=float(gb-BS),kerbe_oben=list(NT),kerbe_unten=list(NB),sehne_mitte=list(MS),
    pfeil=dict(kerbe=list(PN),spitze=list(PT),laenge=PL),knochen=['bogen','bogen_o1','bogen_o2','bogen_u1','bogen_u2','sehne','pfeil']),open(W+'bogen.json','w'),indent=1)
bpy.ops.wm.save_as_mainfile(filepath=W+'flamme_bogen.blend',compress=True); print('FERTIG')