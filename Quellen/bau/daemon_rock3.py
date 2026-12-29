# Daemonenkoenigin: Rock komplett neu gebaut, nach dem Vorbild des Rueschenrocks der Ritterin: drei Rueschen-Lagen rundum,
# gleichmaessiger Saum, eng am Koerper (Bund 4 mm, nach unten je Lage mehr Luft), weiche Falten, Goldborte an jedem Saum.
# Dazu ein gleichmaessiges Federgeruest: 18 Ketten im 20-Grad-Abstand um das Becken, je 2 Glieder vom Bund bis zum Saum;
# Gewichte weich nach Winkel (zwischen zwei Ketten) und Hoehe (oben am Becken, nach unten an den Gliedern). Wie bei der Ritterin
# folgt rock<k>_0 in den Animationen teilweise den Oberschenkeln, den Rest macht im Spiel die Federphysik.
# Kette: ... -> daemon_unterleib.py -> hier -> daemon_stiefel.py -> daemon_export.py. Aufruf: blender -b --python daemon_rock3.py -- <work> [bild <ordner>]
# Liest work/daemon_unterleib.blend, schreibt work/daemon_rock3.blend. Der alte Rock (Netz, Knochen, Animationsspuren, Bilder) faellt weg.
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector, Quaternion
from mathutils.geometry import convex_hull_2d
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
bpy.ops.wm.open_mainfile(filepath=WORK+'daemon_unterleib.blend')
sc=bpy.context.scene; ao=bpy.data.objects['Skelett']; dm=bpy.data.objects['Daemonin']; alt=bpy.data.objects['Rock']
print('R3 Skelett-Matrix Einheit',np.allclose(np.array(ao.matrix_world),np.eye(4)),'Daemonin',np.allclose(np.array(dm.matrix_world),np.eye(4)))
bk=lambda n:np.array(ao.data.bones[n].head_local)
tR,tL=bk('thighR'),bk('thighL'); C0=(tR[:2]+tL[:2])/2; AD=math.degrees(math.atan2(tL[1]-tR[1],tL[0]-tR[0]))
print('R3 Becken-Mitte',C0.round(4),'Drehung',round(AD,1))
# ---------------------------------------------------------------- 0. Farben vom bisherigen Rock (Stoff, Gold, Rauheit)
def bild_von(mat,eingang):
    bs=[n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; l=bs.inputs[eingang].links
    if not l: return None
    n=l[0].from_node
    while n.type!='TEX_IMAGE': n=[i.links[0].from_node for i in n.inputs if i.links][0]
    return n.image
ma=alt.data.materials[0]; IF,IO,IN_=bild_von(ma,'Base Color'),bild_von(ma,'Roughness'),bild_von(ma,'Normal')
def pix(im):
    a=np.empty(im.size[0]*im.size[1]*4,np.float32); im.pixels.foreach_get(a); return a.reshape(-1,4)[:,:3]
F_=pix(IF); O_=pix(IO); lum=F_@np.array([.299,.587,.114]); ben=F_.sum(1)>.004
gold=ben&(O_[:,2]>.35); stoff=ben&(O_[:,2]<.04)
def bei(mask,q):
    idx=np.nonzero(mask)[0]; o=idx[np.argsort(lum[idx])]; i=int(q*(len(o)-1)); return F_[o[max(0,i-400):i+400]].mean(0)
ST_D,ST_M,ST_H=bei(stoff,.12),bei(stoff,.5),bei(stoff,.9); GOLD=bei(gold,.6); RAU_S=float(np.median(O_[stoff,1])); RAU_G=float(np.median(O_[gold,1])); MET_G=float(np.median(O_[gold,2]))
print('R3 Farben Stoff',ST_D.round(3),ST_M.round(3),ST_H.round(3),'Gold',GOLD.round(3),'Rauheit Stoff/Gold',round(RAU_S,2),round(RAU_G,2),'Metall Gold',round(MET_G,2),'Texel',int(stoff.sum()),int(gold.sum()))
del F_,O_,lum,ben,gold,stoff
# ---------------------------------------------------------------- 1. alten Rock entfernen (Netz, Material, Bilder, Knochen, Animationsspuren)
PAR=alt.parent; PMI=alt.matrix_parent_inverse.copy()
me_alt=alt.data; bpy.data.objects.remove(alt); bpy.data.meshes.remove(me_alt); bpy.data.materials.remove(ma)
for im in (IF,IO,IN_):
    if im is not None: bpy.data.images.remove(im)
bpy.context.view_layer.objects.active=ao; ao.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
for eb in [b for b in ao.data.edit_bones if b.name.startswith('rock')]: ao.data.edit_bones.remove(eb)
bpy.ops.object.mode_set(mode='OBJECT')
def kurven(a):
    out=[]
    for ly in a.layers:
        for st in ly.strips:
            for sl in a.slots:
                cb=st.channelbag(sl)
                if cb: out.append(cb)
    return out
nweg=0
for a in bpy.data.actions:
    for cb in kurven(a):
        for fc in [f for f in cb.fcurves if f.data_path.startswith('pose.bones["rock')]: cb.fcurves.remove(fc); nweg+=1
for o in bpy.data.objects:
    if o.type=='MESH':
        for g in [g for g in o.vertex_groups if g.name.startswith('rock')]: o.vertex_groups.remove(g)
print('R3 alter Rock weg, Animationsspuren',nweg)
# ---------------------------------------------------------------- 2. Koerperhuelle je Winkel und Hoehe (konvexe Huelle der Scheibe, ohne Arme und Haare)
KG=('hips','spine','thighR','thighL','shinR','shinL','chest')
gnD=[g.name for g in dm.vertex_groups]; PD=np.empty(len(dm.data.vertices)*3); dm.data.vertices.foreach_get('co',PD); PD=PD.reshape(-1,3)
kw=np.zeros(len(PD)); hw=np.zeros(len(PD))
for v in dm.data.vertices:
    for e in v.groups:
        n=gnD[e.group]
        if n in KG: kw[v.index]+=e.weight
        elif n.startswith('haar') or 'arm' in n or 'hand' in n: hw[v.index]+=e.weight
KOER=PD[(kw>.6)&(hw<.05)&(PD[:,2]>.80)&(PD[:,2]<1.17)]
ZG=np.arange(.82,1.165,.005); NZ=len(ZG); NT=360; TG=np.radians(np.arange(NT)); DV=np.stack([np.sin(TG),-np.cos(TG)],1)
HB=np.full((NT,NZ),np.nan)
for b,z in enumerate(ZG):
    q=KOER[np.abs(KOER[:,2]-z)<.004][:,:2]-C0
    if len(q)<12: continue
    h_=q[convex_hull_2d([tuple(x) for x in q])]; e=np.roll(h_,-1,0)-h_; n=np.stack([e[:,1],-e[:,0]],1)
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9); c=(n*h_).sum(1); n[c<0]*=-1; c=np.abs(c); dn=DV@n.T
    HB[:,b]=np.where(dn>1e-6,c[None,:]/np.maximum(dn,1e-6),9).min(1)
for i in range(NT): # Luecken in der Hoehe fuellen
    ok=np.isfinite(HB[i]); HB[i]=np.interp(ZG,ZG[ok],HB[i,ok])
g3=np.exp(-.5*(np.arange(-8,9)/3.0)**2); g3/=g3.sum()
HB=np.stack([np.convolve(np.r_[HB[-8:,b],HB[:,b],HB[:8,b]],g3,'valid') for b in range(NZ)],1)
gz=np.exp(-.5*(np.arange(-3,4)/1.3)**2); gz/=gz.sum()
HB=np.stack([np.convolve(np.r_[[HB[i,0]]*3,HB[i],[HB[i,-1]]*3],gz,'valid') for i in range(NT)])
def H(th,z): # th in Grad
    ft=(np.asarray(th)%360); i0=np.floor(ft).astype(int)%NT; i1=(i0+1)%NT; a=ft-np.floor(ft)
    fz=np.clip((np.asarray(z)-ZG[0])/.005,0,NZ-1.001); j0=np.floor(fz).astype(int); b=fz-j0
    return (HB[i0,j0]*(1-a)+HB[i1,j0]*a)*(1-b)+(HB[i0,j0+1]*(1-a)+HB[i1,j0+1]*a)*b
for zz in (1.11,1.06,1.0,.94,.88):
    print('R3 Huelle z %.2f Radius vorn/links/hinten/rechts mm'%zz,[int(H(AD+w,zz)*1000) for w in (0,90,180,270)])
# ---------------------------------------------------------------- 3. drei Rueschen-Lagen
NU,NV=240,14
LAGEN=[dict(oben=1.112,saum=1.010,g0=.004,g1=.019,A=.0085,N=19),
       dict(oben=1.060,saum=.940,g0=.003,g1=.028,A=.0115,N=22),
       dict(oben=1.002,saum=.872,g0=.003,g1=.036,A=.0145,N=25)]
th=np.arange(NU)*360.0/NU; TR=np.radians(th); S=np.linspace(0,1,NV+1)[:,None]
ringe=[]
for t,L in enumerate(LAGEN):
    rng=np.random.default_rng(11+t); ph=rng.uniform(0,2*np.pi,4); N=L['N']
    TM=TR+.06*np.sin(5*TR+ph[3])+.03*np.sin(9*TR+ph[2]) # Falten nicht ganz regelmaessig
    f=.84*np.sin(N*TM+ph[0])+.12*np.sin(2*N*TM+ph[1])+.10*np.sin((N//2)*TR+ph[2])
    amp=1+.25*np.sin(3*TR+ph[3])
    z=L['oben']-S*(L['oben']-L['saum'])-.004*f[None,:]*S**3
    A=L['A']*amp[None,:]*(.15+.85*S**1.2)
    TH=np.broadcast_to(th,z.shape); h=H(TH,z)
    r=h+L['g0']+(L['g1']-L['g0'])*S+A*f[None,:]
    ng=nb=0
    if ringe: # unter der Lage darueber bleiben (5 mm), notfalls bis 4 mm in den Koerper (dort verdeckt)
        zo,ro_=ringe[-1]
        for j in range(NU):
            zc,rc=zo[::-1,j],ro_[::-1,j]; m=(z[:,j]>=zc[0])&(z[:,j]<=zc[-1])
            if not m.any(): continue
            lim=np.interp(z[m,j],zc,rc)-.005; neu=np.maximum(np.minimum(r[m,j],lim),h[m,j]-.004)
            ng+=int((neu<r[m,j]-1e-6).sum()); nb+=int((neu>lim+1e-6).sum()); r[m,j]=neu
    print('R3 Lage',t+1,'z %.3f..%.3f'%(z.min(),z.max()),'Luft zur Huelle mm min/Saum',round(float((r-h).min())*1000,1),round(float((r[-1]-h[-1]).mean())*1000,1),'unter die Lage darueber gezogen',ng,'Konflikte',nb)
    ringe.append((z,r))
# ---------------------------------------------------------------- 4. Netz, Dicke, UV
U_REP=10
bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap')
for t,(z,r) in enumerate(ringe):
    X=C0[0]+r*np.sin(TR)[None,:]; Y=C0[1]-r*np.cos(TR)[None,:]
    vs=[[bm.verts.new((X[i,j],Y[i,j],z[i,j])) for j in range(NU)] for i in range(NV+1)]
    for i in range(NV):
        for j in range(NU):
            j2=(j+1)%NU; f=bm.faces.new([vs[i][j],vs[i+1][j],vs[i+1][j2],vs[i][j2]])
            u0,u1=j/NU*U_REP,(j+1)/NU*U_REP; v0,v1=1-i/NV,1-(i+1)/NV
            for l,uv in zip(f.loops,((u0,v0),(u0,v1),(u1,v1),(u1,v0))): l[uvl].uv=uv
me=bpy.data.meshes.new('Rock'); bm.to_mesh(me); bm.free()
rk=bpy.data.objects.new('Rock',me); sc.collection.objects.link(rk)
for p in me.polygons: p.use_smooth=True
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=rk; rk.select_set(True)
md=rk.modifiers.new('dick','SOLIDIFY'); md.thickness=.002; md.offset=-1; md.use_rim=True; md.use_even_offset=True
bpy.ops.object.modifier_apply(modifier=md.name)
me=rk.data; print('R3 Netz Punkte',len(me.vertices),'Flaechen',len(me.polygons))
# ---------------------------------------------------------------- 5. Stoff-Textur (kachelbar um den Rock herum), ORM und Normalen
TW,TH_=1024,512
yy,xx=np.mgrid[0:TH_,0:TW]; v=(yy+.5)/TH_; s=1-v; u=(xx+.5)/TW
rng=np.random.default_rng(5)
def wolke(n,fu,fv):
    w=np.zeros_like(u)
    for _ in range(n):
        k=rng.integers(1,fu+1); l=rng.uniform(-fv,fv); w+=np.sin(2*np.pi*(k*u+l*v)+rng.uniform(0,2*np.pi))/n**.5
    return w
cl=wolke(10,6,3); cl2=wolke(14,40,20)
twill=np.sin(2*np.pi*(96*u+150*v)); faden=np.sin(2*np.pi*(260*u))*.5
def band(a,b,k=.004): return ss((s-a)/k)*(1-ss((s-b)/k))
G=band(.925,1.2,.005)+band(.872,.884,.003) # Goldborte am Saum, schmale Goldlinie darueber
G=np.clip(G,0,1); dunkel=band(.912,.925,.003)+band(.862,.872,.002)
st=ST_M[None,None,:]*(.90+.08*cl+.025*cl2+.02*twill)[...,None]
st=st*(.62+.38*ss(s/.16))[...,None]*(1+.10*s)[...,None]
st=st*(1-.35*np.clip(dunkel,0,1))[...,None]
go=GOLD[None,None,:]*(.86+.10*cl+.06*cl2+.05*np.sin(2*np.pi*(70*u)))[...,None]
FARB=st*(1-G[...,None])+go*G[...,None]
RAU=RAU_S+.05*cl2+.02*twill; RAU=RAU*(1-G)+RAU_G*G
MET=MET_G*G
ho=.25*twill+.12*faden+.6*band(.928,.938,.003)+.6*band(.986,.996,.003)+.35*band(.874,.882,.002)-.25*dunkel
gx=(np.roll(ho,-1,1)-np.roll(ho,1,1))/2; gy=np.gradient(ho,axis=0); NX=-gx*1.6; NY=-gy*1.6; NZ_=np.ones_like(ho); nl=np.sqrt(NX**2+NY**2+1)
NORM=np.stack([NX/nl*.5+.5,NY/nl*.5+.5,NZ_/nl*.5+.5],-1)
def bild(name,rgb,farbe):
    im=bpy.data.images.new(name,TW,TH_,alpha=False); im.colorspace_settings.name='sRGB' if farbe else 'Non-Color'
    a=np.concatenate([np.clip(rgb,0,1),np.ones(rgb.shape[:2]+(1,))],-1).astype(np.float32); im.pixels.foreach_set(a.ravel()); im.pack(); return im
B_F=bild('Rock_Stoff',FARB,True); B_O=bild('Rock_ORM',np.stack([np.ones_like(RAU),RAU,MET],-1),False); B_N=bild('Rock_Normal',NORM,False)
mt=bpy.data.materials.new('Rock'); mt.use_nodes=True; nt=mt.node_tree; bs=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
def tx(im):
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; return t
tf=tx(B_F); nt.links.new(tf.outputs['Color'],bs.inputs['Base Color'])
to=tx(B_O); sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(to.outputs['Color'],sp.inputs[0]); nt.links.new(sp.outputs['Green'],bs.inputs['Roughness']); nt.links.new(sp.outputs['Blue'],bs.inputs['Metallic'])
tn=tx(B_N); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],bs.inputs['Normal'])
mt.use_backface_culling=False
me.materials.clear(); me.materials.append(mt)
# ---------------------------------------------------------------- 6. Federketten (12 x 2 Glieder) und Gewichte
NK=18; GELENK_R=.03; BEIN_KAPSEL=.10; SPITZE=.11; # wie im Spiel (spielerin.gd: bein_kapsel, Gelenkradius, verlaengertes Kettenende)
PHI=(AD+np.arange(NK)*360.0/NK)%360; Z_KOPF,Z_SAUM=1.075,LAGEN[-1]['saum']
def seg(p,a,b):
    ab=b-a; t=np.clip(((p-a)@ab)/(ab@ab),0,1); return np.linalg.norm(p-(a+np.outer(t,ab)),axis=1)
def bein_abstand(p):
    p=np.atleast_2d(p); return np.minimum.reduce([seg(p,bk('thighR'),bk('shinR')),seg(p,bk('thighL'),bk('shinL'))])
def punkt(phi,z,r):
    a=math.radians(phi); return np.array([C0[0]+r*math.sin(a),C0[1]-r*math.cos(a),z])
gel=[]
for k,phi in enumerate(PHI):
    kopf=punkt(phi,Z_KOPF,float(H(phi,Z_KOPF))+.006)
    rs=float(H(phi,Z_SAUM))+LAGEN[-1]['g1']*.8; ende=punkt(phi,Z_SAUM,rs)
    # Gelenke liegen auf dem Rock (sonst wirkt die Kollision mit den Beinen erst, wenn der Stoff schon im Bein steckt); nur wo sie
    # sehr nah am Bein liegen, ein Stueck nach aussen. Im Spiel halten die Beinkapseln (10 cm + Gelenk 3 cm) den Rock dann vom Bein weg.
    for _ in range(40):
        mitte=(kopf+ende)/2
        if bein_abstand(ende)[0]>=.077+GELENK_R and bein_abstand(mitte)[0]>=.077+GELENK_R: break
        rs+=.003; ende=punkt(phi,Z_SAUM,rs)
    gel.append((kopf,(kopf+ende)/2,ende))
print('R3 Ketten: Abstand zu den Beinkapseln mm (min ueber Mitte/Ende/Spitze)',[int(min(bein_abstand(m)[0],bein_abstand(e)[0],bein_abstand(e+(e-m)/np.linalg.norm(e-m)*SPITZE)[0])*1000) for _,m,e in gel])
print('R3 Ketten: Ende ueber dem Saum hinaus mm',[int((np.linalg.norm(e[:2]-C0)-float(H(PHI[k],Z_SAUM)))*1000) for k,(_,m,e) in enumerate(gel)])
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=ao; ao.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
hb=ao.data.edit_bones['hips']
for k,(a,b,c) in enumerate(gel):
    b0=ao.data.edit_bones.new(f'rock{k}_0'); b0.head=Vector(a); b0.tail=Vector(b); b0.parent=hb; b0.use_connect=False; b0.roll=0
    b1=ao.data.edit_bones.new(f'rock{k}_1'); b1.head=Vector(b); b1.tail=Vector(c); b1.parent=b0; b1.use_connect=True; b1.roll=0
bpy.ops.object.mode_set(mode='OBJECT')
P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
tv=np.degrees(np.arctan2(P[:,0]-C0[0],-(P[:,1]-C0[1])))%360
# Anteil der Ketten: hinten oben am Becken, ab 1,00 m ganz an den Ketten. Vorn und an den Seiten (ueber den Leisten) bleibt die oberste
# Lage und der sichtbare Anfang der zweiten bis 1,005 m an der Haut darunter, sonst drueckt der Oberschenkel beim Anheben (Sprint)
# durch den Stoff; ab 0,935 m ganz an den Ketten.
rel_=((tv-AD+180)%360)-180; fs_=1-ss((np.abs(rel_)-100)/40)
R_=ss((1.100-P[:,2])/(1.100-1.000))*(1-fs_)+ss((1.005-P[:,2])/(1.005-.935))*fs_
a_=((tv-PHI[0])%360)/(360.0/NK); k0=np.floor(a_).astype(int)%NK; fr=a_-np.floor(a_); k1=(k0+1)%NK
zm=np.array([g[1][2] for g in gel])
def L1(k): return ss((zm[k]+.03-P[:,2])/.06)
# oben (Bund) folgt der Rock der Haut darunter: Gewichte der naechsten Koerperpunkte (Becken, Ruecken, Oberschenkel), sonst drueckt
# die Huefte beim Rennen durch die oberste Lage
from mathutils.kdtree import KDTree
KGW=('hips','spine','thighL','thighR'); gi={gnD.index(n):n for n in KGW if n in gnD}
kidx=np.nonzero((kw>.6)&(hw<.05)&(PD[:,2]>.85)&(PD[:,2]<1.16))[0]
kd=KDTree(len(kidx))
for j,i in enumerate(kidx): kd.insert(PD[i],j)
kd.balance()
KW=np.zeros((len(kidx),len(KGW)))
for j,i in enumerate(kidx):
    for e in dm.data.vertices[int(i)].groups:
        if e.group in gi: KW[j,KGW.index(gi[e.group])]+=e.weight
KW/=np.maximum(KW.sum(1,keepdims=True),1e-6)
HW=np.zeros((len(P),len(KGW)))
for i,p in enumerate(P):
    nn=kd.find_n(Vector(p),6); w=np.array([1/(d+.004) for _,_,d in nn]); HW[i]=(KW[[j for _,j,_ in nn]]*w[:,None]).sum(0)/w.sum()
W={n:(1-R_)*HW[:,c] for c,n in enumerate(KGW)}
print('R3 Bund folgt der Haut: Anteil Oberschenkel oben (Mittel, max)',round(float((HW[:,2:].sum(1)*(1-R_)).mean()),3),round(float((HW[:,2:].sum(1)*(1-R_)).max()),3))
for kk,wa in ((k0,1-fr),(k1,fr)):
    l1=L1(kk)
    for k in range(NK):
        m=kk==k
        if not m.any(): continue
        W.setdefault(f'rock{k}_0',np.zeros(len(P)))[m]+=(R_*(1-l1)*wa)[m]
        W.setdefault(f'rock{k}_1',np.zeros(len(P)))[m]+=(R_*l1*wa)[m]
names=list(W); M=np.stack([W[n] for n in names],1)
# hoechstens 4 Knochen je Punkt
o=np.argsort(-M,1); keep=np.zeros_like(M,bool); np.put_along_axis(keep,o[:,:4],True,1); M=np.where(keep&(M>.002),M,0); M/=M.sum(1,keepdims=True)
print('R3 Knochen je Punkt',np.bincount((M>0).sum(1)).tolist())
for j,n in enumerate(names):
    vg=rk.vertex_groups.new(name=n); nz=np.nonzero(M[:,j])[0]
    for i in nz: vg.add([int(i)],float(M[i,j]),'REPLACE')
rk.parent=PAR; rk.matrix_parent_inverse=PMI
am=rk.modifiers.new('Armature','ARMATURE'); am.object=ao
# ---------------------------------------------------------------- 7. Animationen: rock<k>_0 folgt den Oberschenkeln teilweise (wie bei der Ritterin)
ROCK_ANTEIL=.85; VORN_ANTEIL=.95 # vorn geht der Rock fast ganz mit dem Oberschenkel mit (sonst drueckt das Bein beim Rennen durch)
B3={b.name:b.matrix_local.to_3x3() for b in ao.data.bones}; PARn={b.name:(b.parent.name if b.parent else None) for b in ao.data.bones}
HDD={s_:(ao.data.bones['shin'+s_].head_local-ao.data.bones['thigh'+s_].head_local).normalized() for s_ in 'RL'}
def quat(cb,b,fr_):
    fc=[cb.fcurves.find(f'pose.bones["{b}"].rotation_quaternion',index=i) for i in range(4)]
    if fc[0] is None: return Quaternion()
    return Quaternion([f.evaluate(fr_) for f in fc]).normalized()
n_keys=0
for t_ in ao.animation_data.nla_tracks:
    for st_ in t_.strips:
        a=st_.action; cbs=kurven(a)
        if not cbs: continue
        cb=cbs[0]; f0,f1=int(a.frame_range[0]),int(a.frame_range[1]); werte={k:[] for k in range(NK)}
        for fr_ in range(f0,f1+1):
            R={}
            for b in ('root','hips','thighR','thighL'):
                Rb=B3[b]@quat(cb,b,fr_).to_matrix()@B3[b].transposed(); p_=PARn[b]; R[b]=(R[p_]@Rb) if p_ in R else Rb
            qh=R['hips'].to_quaternion(); q=[]
            for s_ in 'RL':
                cur=R['thigh'+s_]@HDD[s_]; hd2=Vector((cur.x*.4,cur.y,cur.z)).normalized(); q.append(Vector((0,0,-1)).rotation_difference(hd2))
            for k in range(NK):
                phi=k*2*math.pi/NK; side=math.sin(phi); wl=.5+.5*max(-1,min(1,side*1.6)); amt=VORN_ANTEIL*ss((math.cos(phi)-.1)/.5)+.42*ROCK_ANTEIL*(1-ss((math.cos(phi)-.1)/.5))
                dq=q[0].slerp(q[1],wl); fw=dq@Vector((0,0,-1)); a2=amt if (-fw.y)*math.cos(phi)>0 else amt*.25
                Rr=(Quaternion().slerp(dq,a2)@qh).to_matrix(); Rl=R['hips'].transposed()@Rr; B=B3[f'rock{k}_0']; bq=(B.transposed()@Rl@B).to_quaternion()
                if werte[k] and werte[k][-1][1].dot(bq)<0: bq.negate()
                werte[k].append((fr_,bq))
        for k,l in werte.items():
            for i in range(4):
                fc=cb.fcurves.new(f'pose.bones["rock{k}_0"].rotation_quaternion',index=i)
                fc.keyframe_points.add(len(l)); fc.keyframe_points.foreach_set('co',np.array([(fr_,q_[i]) for fr_,q_ in l],np.float32).ravel())
                for kp in fc.keyframe_points: kp.interpolation='LINEAR'
                fc.update(); n_keys+=len(l)
print('R3 Animationsschluessel',n_keys)
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_rock3.blend',compress=True); print('R3 gespeichert')
# ---------------------------------------------------------------- Kontrollbilder (Ruhelage, Workbench)
if 'bild' in A_:
    Z=A_[A_.index('bild')+1]+'/'
    for t_ in ao.animation_data.nla_tracks: t_.mute=True
    ao.animation_data.action=None
    for pb in ao.pose.bones: pb.matrix_basis.identity()
    sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='STUDIO'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.color_type='TEXTURE'; sh.show_backface_culling=True; sc.view_settings.view_transform='Standard'
    sc.world=bpy.data.worlds.new('w2'); sc.world.color=(.75,.75,.78); sh.background_type='WORLD'
    cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'; sc.render.resolution_x=sc.render.resolution_y=420
    def foto(name,sicht,r,ziel,gr):
        for o in bpy.data.objects:
            if o.type=='MESH': o.hide_render=o.name not in sicht
        d=Vector(r).normalized(); cc.location=Vector(ziel)+d*5; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); cam.ortho_scale=gr
        sc.render.filepath=Z+name+'.png'; bpy.ops.render.render(write_still=True)
    for i in range(8):
        a=math.radians(i*45); r=(math.sin(a),-math.cos(a),.15)
        foto('rk%d'%i,{'Rock'},r,(0,-.12,.98),.62); foto('rb%d'%i,{'Rock','Daemonin'},r,(0,-.12,.98),.75)
    foto('rk_unten',{'Rock'},(0,0,-1),(0,-.12,.98),.7); foto('rb_nah',{'Rock','Daemonin'},(.3,-1,.05),(0,-.15,1.0),.36)
    print('R3 Bilder fertig')