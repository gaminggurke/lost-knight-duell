# Daemonenkoenigin: saubere Stiefelschaefte. Die alten Stiefel hatten oben einen ausgefransten Rand mit Loechern und hautfarbenen
# Dreiecken (Reste der alten Beine). Ab knapp unter dem Rand wird der alte Schaft entfernt und durch einen neuen, glatten Schaft
# ersetzt: Lederschaft mit Goldriemen unten (verdeckt den Uebergang zum alten Stiefel), Goldborte oben und einem Wulst, der zur
# Haut hin abschliesst (man sieht nicht in den Stiefel hinein). Gilt fuer die normale Figur (Netz Daemonin) und die Ult (UltRest).
# Kette: ... -> daemon_rock3.py -> hier -> daemon_export.py. Aufruf: blender -b --python daemon_stiefel.py -- <work> [bild <ordner>]
# Liest work/daemon_rock3.blend, schreibt work/daemon_stiefel.blend.
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
bpy.ops.wm.open_mainfile(filepath=WORK+'daemon_rock3.blend')
sc=bpy.context.scene; ao=bpy.data.objects['Skelett']; dm=bpy.data.objects['Daemonin']; ur=bpy.data.objects['UltRest']; uk=bpy.data.objects['UltKoerper']
S_LO,S_TOP=.172,.275 # Schaft neu von S_LO bis S_TOP (Abstand vom Knoechel entlang des Schienbeins)
R_WEG=.075            # Umkreis des Schienbeins fuer Form und Farbe (alte Flaechen: bis 16 cm, nur an Bein-Knochen)
def bild_von(mat,eingang):
    bs=[n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'][0]; l=bs.inputs[eingang].links
    if not l: return None
    n=l[0].from_node
    while n.type!='TEX_IMAGE': n=[i.links[0].from_node for i in n.inputs if i.links][0]
    return n.image
def pix(im):
    a=np.empty(im.size[0]*im.size[1]*4,np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1],im.size[0],4)[:,:,:3]
def daten(o):
    me=o.data; nf=len(me.polygons)
    P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    fc=np.empty(nf*3); me.polygons.foreach_get('center',fc); fc=fc.reshape(-1,3)
    fm=np.empty(nf,int); me.polygons.foreach_get('material_index',fm)
    ls=np.empty(nf,int); me.polygons.foreach_get('loop_start',ls); lt=np.empty(nf,int); me.polygons.foreach_get('loop_total',lt)
    uv=me.uv_layers.active.data; U=np.empty(len(uv)*2); uv.foreach_get('uv',U); U=U.reshape(-1,2)
    uvc=np.add.reduceat(U[ls[0]:],ls-ls[0])/lt[:,None] if np.all(np.diff(ls)==lt[:-1]) else np.array([U[a:a+b].mean(0) for a,b in zip(ls,lt)])
    return P,fc,fm,uvc
BEIN={}
for s_ in 'LR':
    b=ao.data.bones['shin'+s_]; K=np.array(b.head_local); A=np.array(b.tail_local); ax=(K-A)/np.linalg.norm(K-A)
    e1=np.array([1.0,0,0])-ax*ax[0]; e1/=np.linalg.norm(e1); e2=np.cross(ax,e1); BEIN[s_]=(A,ax,e1,e2)
def zyl(p,s_):
    A,ax,e1,e2=BEIN[s_]; rel=np.atleast_2d(p)-A; s=rel@ax; rv=rel-np.outer(s,ax)
    return s,np.linalg.norm(rv,axis=1),np.degrees(np.arctan2(rv@e2,rv@e1))%360
# ---------------------------------------------------------------- 0. Farben: Leder vom alten Stiefelschaft, Gold vom Rock
tri=[i for i,m in enumerate(dm.data.materials) if m.name.startswith('tripo')][0]; HAUT=[i for i,m in enumerate(dm.data.materials) if m.name=='Haut_Ult'][0]
TEX=pix(bild_von(dm.data.materials[tri],'Base Color')); TH,TW=TEX.shape[:2]
P_D,fc_D,fm_D,uv_D=daten(dm)
xi=np.clip((uv_D[:,0]%1)*TW,0,TW-1).astype(int); yi=np.clip((uv_D[:,1]%1)*TH,0,TH-1).astype(int); col_D=TEX[yi,xi]
lum_D=col_D@np.array([.299,.587,.114]); hell_D=(lum_D>.45)&(col_D[:,0]>col_D[:,2]+.05)
leder=[]
for s_ in 'LR':
    s,r,_=zyl(fc_D,s_); m=(fm_D==tri)&~hell_D&(r<R_WEG)&(s>.12)&(s<.19); leder.append(col_D[m])
leder=np.concatenate(leder); ll=leder@np.array([.299,.587,.114]); o=np.argsort(ll)
LEDER=leder[o[len(o)//4:3*len(o)//4]].mean(0); LEDER_H=leder[o[int(len(o)*.9):]].mean(0); LEDER_D=leder[o[:len(o)//10]].mean(0)
rm=bpy.data.materials['Rock']; RF=pix(bild_von(rm,'Base Color')); RO=pix(bpy.data.images['Rock_ORM'])
gb=RF.shape[0]*8//512,RF.shape[0]*30//512 # Goldborte am Rocksaum (unterste Bildzeilen)
GOLD=np.median(RF[gb[0]:gb[1]].reshape(-1,3),0); RAU_G=float(np.median(RO[gb[0]:gb[1],:,1])); MET_G=float(np.median(RO[gb[0]:gb[1],:,2]))
print('ST Leder',LEDER.round(3),'hell',LEDER_H.round(3),'dunkel',LEDER_D.round(3),'Gold',GOLD.round(3),RAU_G,MET_G,'Texel',len(leder))
# ---------------------------------------------------------------- 1. Form: alter Schaft und Haut je Winkel und Hoehe
P_R,fc_R,fm_R,uv_R=daten(ur); P_K,fc_K,fm_K,_=daten(uk)
def punkte_von(o,P,mats):
    me=o.data; nf=len(me.polygons); fm=np.empty(nf,int); me.polygons.foreach_get('material_index',fm)
    vi=np.empty(sum(len(p.vertices) for p in me.polygons),int); me.polygons.foreach_get('vertices',vi)
    lt=np.empty(nf,int); me.polygons.foreach_get('loop_total',lt); sel=np.repeat(np.isin(fm,mats),lt)
    return P[np.unique(vi[sel])]
tri_R=[i for i,m in enumerate(ur.data.materials) if m.name.startswith('tripo')]
haut_K=[i for i,m in enumerate(uk.data.materials) if m.name=='Haut_Ult']
HAUTP=np.concatenate([punkte_von(dm,P_D,[HAUT]),punkte_von(uk,P_K,haut_K)])
NU=120; PHI=np.arange(NU)*360.0/NU; SG=np.arange(.140,.330,.003)
def profil(pts,s_,q,smin):
    s,r,ph=zyl(pts,s_); m=(r<R_WEG)&(s>SG[0]-.01)&(s<SG[-1]+.01); s,r,ph=s[m],r[m],ph[m]
    out=np.full((NU,len(SG)),np.nan)
    for j,s0 in enumerate(SG):
        ms=np.abs(s-s0)<.006
        if ms.sum()<5: continue
        d=np.abs(((ph[ms][None,:]-PHI[:,None])+180)%360-180); rr=r[ms]
        for i in range(NU):
            k=d[i]<10
            if k.sum()>=smin: out[i,j]=np.quantile(rr[k],q)
    return out
def glatt(a,su,sv):
    a=a.copy()
    for j in range(a.shape[1]):
        c=a[:,j]; ok=np.isfinite(c)
        if ok.sum()>3: a[:,j]=np.interp(PHI,np.r_[PHI[ok]-360,PHI[ok],PHI[ok]+360],np.r_[c[ok],c[ok],c[ok]])
    for i in range(a.shape[0]):
        c=a[i]; ok=np.isfinite(c)
        if ok.sum()>2: a[i]=np.interp(SG,SG[ok],c[ok])
    gu=np.exp(-.5*(np.arange(-3*su,3*su+1)/su)**2); gu/=gu.sum(); n=len(gu)//2
    a=np.stack([np.convolve(np.r_[a[-n:,j],a[:,j],a[:n,j]],gu,'valid') for j in range(a.shape[1])],1)
    gv=np.exp(-.5*(np.arange(-3*sv,3*sv+1)/sv)**2); gv/=gv.sum(); n=len(gv)//2
    return np.stack([np.convolve(np.r_[[a[i,0]]*n,a[i],[a[i,-1]]*n],gv,'valid') for i in range(a.shape[0])])
# ---------------------------------------------------------------- 1b. welche alten Flaechen wegfallen: ganz oberhalb von S_LO, nah am Schienbein, an Bein-Knochen
BEINK=('shin','foot','thigh','toe')
def wahl(o,mats,unten):
    me=o.data; gn=[g.name for g in o.vertex_groups]; P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    dom=np.zeros(len(P),bool)
    for v in me.vertices:
        if v.groups:
            e=max(v.groups,key=lambda e:e.weight); dom[v.index]=gn[e.group].startswith(BEINK)
    S={s_:zyl(P,s_) for s_ in 'LR'}
    weg=[]; nah=[] # nah: verbleibende Stiefelflaechen unterhalb des Schnitts (Bein, Flaeche, kleinstes s)
    for f in me.polygons:
        if f.material_index not in mats: continue
        vi=list(f.vertices)
        for s_ in 'LR':
            s,r,_=S[s_]
            if r[vi].mean()<.16 and dom[vi].mean()>.5 and s[vi].min()>S_LO-unten and s[vi].max()<.38: weg.append(f.index); break # auch die seitlichen Hornzacken
            if r[vi].mean()<.11 and dom[vi].mean()>.5 and s[vi].max()>S_LO-.05 and s[vi].min()<=S_LO-unten: nah.append((f.index,float(s[vi].min()),vi)); break
    # Bruchstuecke: Teile unter dem Schnitt, die nicht mehr mit dem Stiefel weiter unten verbunden sind (z. B. Zackenspitzen)
    eltern=list(range(len(nah)))
    def wurzel(i):
        while eltern[i]!=i: eltern[i]=eltern[eltern[i]]; i=eltern[i]
        return i
    erst={}
    for k,(fi,smin,vi) in enumerate(nah):
        for v in vi:
            key=tuple(np.round(P[v]*1e4).astype(int))
            if key in erst: eltern[wurzel(k)]=wurzel(erst[key])
            else: erst[key]=k
    tief={}
    for k,(fi,smin,vi) in enumerate(nah): w=wurzel(k); tief[w]=min(tief.get(w,9),smin)
    # nur im Streifen bis 5 cm unter dem Schnitt verbunden: was dort nicht bis 4,5 cm hinunter reicht, haengt lose unter dem Riemen
    bruch=[fi for k,(fi,smin,vi) in enumerate(nah) if tief[wurzel(k)]>S_LO-.045]
    print('ST',o.name,'Bruchstuecke unter dem Schnitt',len(bruch),'Flaechen in',len({wurzel(k) for k,(fi,smin,vi) in enumerate(nah) if tief[wurzel(k)]>S_LO-.045}),'Teilen')
    bs_=set(bruch); bleib=[v for fi,smin,vi in nah if fi not in bs_ and S['L' if P[vi[0],0]>-.03 else 'R'][0][vi].max()>S_LO-.03 for v in vi]
    return weg+bruch,P[np.unique(bleib)] if bleib else np.zeros((0,3))
# normale Figur: darunter liegt der geschlossene alte Schaft; Ult: offene Beinschiene, dort auch den Zackenrand knapp unter dem Riemen weg
WEG_D,REST_D=wahl(dm,[tri],.002); WEG_R,REST_R=wahl(ur,tri_R,.010)
STIEFEL=np.concatenate([REST_D,REST_R]); print('ST faellt weg',len(WEG_D),len(WEG_R),'Randpunkte alter Stiefel',len(STIEFEL))
FORM={}
for s_ in 'LR':
    Rb0=profil(STIEFEL,s_,1.0,1); Rb=glatt(Rb0,2,1); Rb=np.maximum(Rb,np.where(np.isfinite(Rb0),Rb0,0)) # nichts vom alten Stiefel ragt heraus
    Rs=profil(HAUTP,s_,1.0,3)
    Rs_ok=np.isfinite(Rs); Rs=glatt(np.where(Rs_ok,Rs,np.nan),2,1)
    # Haut: in der Ult (UltKoerper) bis zum Knoechel, in der normalen Figur erst ab etwa s=0.20; der Schaft liegt ueber beiden
    FORM[s_]=(Rb,Rs)
    for s0 in (.17,.2,.23,.26,.275,.29):
        j=np.argmin(np.abs(SG-s0)); print('ST',s_,'s %.3f'%s0,'Schaft r mm min/mittel/max',int(Rb[:,j].min()*1000),int(Rb[:,j].mean()*1000),int(Rb[:,j].max()*1000),'Haut',int(Rs[:,j].min()*1000),int(Rs[:,j].mean()*1000),int(Rs[:,j].max()*1000))
def bei(a,s0):
    j=np.clip((s0-SG[0])/(SG[1]-SG[0]),0,len(SG)-1.001); j0=int(j); f=j-j0; return a[:,j0]*(1-f)+a[:,j0+1]*f
# ---------------------------------------------------------------- 2. neuer Schaft (Profil je Winkel, v fest je Profilpunkt fuer die Textur)
def schaft(s_):
    Rb,Rs=FORM[s_]
    # Aussenradius: unten der Rand des alten Stiefels (+1,5 mm), nach oben der Haut folgend (+6 mm) mit leichtem Auslauf (3 mm)
    j=(SG>=S_LO-.012)&(SG<=S_LO+.035); RBOT=np.nanmax(np.where(np.isfinite(Rb[:,j]),Rb[:,j],0),1)
    def aussen(s0):
        w=float(ss((s0-S_LO-.012)/.05)); rs=bei(Rs,s0); rs=np.where(rs>0,rs,RBOT-.006)
        return np.maximum(RBOT*(1-w)+(rs+.0045)*w,np.where(bei(Rs,s0)>0,bei(Rs,s0)+.004,0))+.0015+.003*float(ss((s0-.215)/.06))
    pts=[]; vv=[]
    def add(s0,r,v): pts.append((s0,r)); vv.append(v)
    add(S_LO-.008,RBOT-.010,0.0); add(S_LO-.003,RBOT-.0005,.02)        # unten in den alten Stiefel gesteckt
    for k,t in enumerate(np.linspace(0,1,4)):                            # Goldriemen (leicht erhaben)
        s0=S_LO+t*.010; add(s0,aussen(s0)+.0012,.04+.06*t)
    NL=16
    for k,t in enumerate(np.linspace(0,1,NL)[1:-1]):                     # Leder
        s0=S_LO+.010+t*(S_TOP-.010-S_LO-.010); add(s0,aussen(s0),.10+.74*t)
    for k,t in enumerate(np.linspace(0,1,4)):                            # Goldborte oben
        s0=S_TOP-.010+t*.010; add(s0,aussen(s0)+.0010,.84+.08*t)
    ro=aussen(S_TOP)+.0010; ri=bei(Rs,S_TOP+.003)+.0012
    for k,t in enumerate(np.linspace(0,1,6)[1:]):                        # Wulst zur Haut
        a=t*math.pi; s0=S_TOP+.0045*math.sin(a); r=ri+(ro-ri)*(.5+.5*math.cos(a)); add(s0,r,.92+.06*t)
    for k,t in enumerate(np.linspace(0,1,3)[1:]):                        # innen ein Stueck an der Haut hinunter
        s0=S_TOP-.012*t; add(s0,bei(Rs,s0)+.0012,.98+.02*t)
    return pts,vv
U_REP=4
def netz(s_,name):
    A,ax,e1,e2=BEIN[s_]; pts,vv=schaft(s_); NP=len(pts)
    bm=bmesh.new(); uvl=bm.loops.layers.uv.new('UVMap'); ca=np.cos(np.radians(PHI)); sa=np.sin(np.radians(PHI))
    V=[]
    for (s0,r) in pts:
        r=np.broadcast_to(r,(NU,)); p=A[None,:]+s0*ax[None,:]+(r*ca)[:,None]*e1[None,:]+(r*sa)[:,None]*e2[None,:]
        V.append([bm.verts.new(tuple(x)) for x in p])
    for i in range(NP-1):
        for j in range(NU):
            j2=(j+1)%NU; f=bm.faces.new([V[i][j],V[i][j2],V[i+1][j2],V[i+1][j]])
            u0,u1=j/NU*U_REP,(j+1)/NU*U_REP
            for l,uv in zip(f.loops,((u0,vv[i]),(u1,vv[i]),(u1,vv[i+1]),(u0,vv[i+1]))): l[uvl].uv=uv
    bm.normal_update()
    # Normalen nach aussen (vom Schienbein weg) bzw. oben am Wulst; innen zur Haut hin
    me=bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); sc.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    # Ausrichtung pruefen: Mittel der Normalen mal radiale Richtung auf dem Lederstueck muss positiv sein
    s,r,_=zyl(np.array([p.center for p in me.polygons]),s_); nn=np.array([p.normal for p in me.polygons])
    rel=np.array([p.center for p in me.polygons])-A; rv=rel-np.outer(rel@ax,ax); rv/=np.linalg.norm(rv,axis=1,keepdims=True)
    if (nn*rv).sum(1)[:NU*8].mean()<0:
        bpy.context.view_layer.objects.active=o; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.flip_normals(); bpy.ops.object.mode_set(mode='OBJECT')
    print('ST Schaft',s_,'Punkte',len(me.vertices),'Profil',NP)
    return o
# ---------------------------------------------------------------- 3. Textur: Leder mit feiner Narbung, Goldriemen unten, Goldborte oben
TW_,TH_=512,512
yy,xx=np.mgrid[0:TH_,0:TW_]; v=(yy+.5)/TH_; u=(xx+.5)/TW_
rng=np.random.default_rng(7)
def wolke(n,fu,fv):
    w=np.zeros_like(u)
    for _ in range(n):
        k=rng.integers(1,fu+1); l=rng.uniform(-fv,fv); w+=np.sin(2*np.pi*(k*u+l*v)+rng.uniform(0,2*np.pi))/n**.5
    return w
cl=wolke(10,4,3); narb=wolke(40,60,60)
def band(a,b,k=.004): return ss((v-a)/k)*(1-ss((v-b)/k))
G=np.clip(band(.035,.10,.006)+band(.835,.925,.006),0,1)
naht=band(.115,.122,.002)+band(.815,.822,.002) # Ziernaht neben dem Gold
le=LEDER[None,None,:]*(.92+.07*cl+.03*narb)[...,None]
le=le*(1-.35*np.clip(naht,0,1))[...,None]
glanz=ss((v-.10)/.6)*(1-ss((v-.80)/.05)) # oben etwas heller (wie der alte Schaft)
le=le*(1-.15*glanz[...,None])+LEDER_H[None,None,:]*.15*glanz[...,None]
le=np.where((v>.925)[...,None],le*.75,le) # Wulst innen dunkler
go=GOLD[None,None,:]*(.86+.10*cl+.06*narb+.05*np.sin(2*np.pi*(48*u)))[...,None]
FARB=le*(1-G[...,None])+go*G[...,None]
RAU=np.clip(.34+.06*narb+.03*cl,0,1); RAU=RAU*(1-G)+RAU_G*G; MET=MET_G*G
ho=.12*narb+.7*band(.04,.095,.004)+.6*band(.84,.92,.004)-.4*np.clip(naht,0,1)
gx=(np.roll(ho,-1,1)-np.roll(ho,1,1))/2; gy=np.gradient(ho,axis=0); NX=-gx*1.4; NY=-gy*1.4; nl=np.sqrt(NX**2+NY**2+1)
NORM=np.stack([NX/nl*.5+.5,NY/nl*.5+.5,1/nl*.5+.5],-1)
def bild(name,rgb,farbe):
    im=bpy.data.images.new(name,TW_,TH_,alpha=False); im.colorspace_settings.name='sRGB' if farbe else 'Non-Color'
    a=np.concatenate([np.clip(rgb,0,1),np.ones(rgb.shape[:2]+(1,))],-1).astype(np.float32); im.pixels.foreach_set(a.ravel()); im.pack(); return im
B_F=bild('Stiefel_Leder',FARB,True); B_O=bild('Stiefel_ORM',np.stack([np.ones_like(RAU),RAU,MET],-1),False); B_N=bild('Stiefel_Normal',NORM,False)
mt=bpy.data.materials.new('Stiefel'); mt.use_nodes=True; nt=mt.node_tree; bs=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
def tx(im):
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; return t
tf=tx(B_F); nt.links.new(tf.outputs['Color'],bs.inputs['Base Color'])
to=tx(B_O); sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(to.outputs['Color'],sp.inputs[0]); nt.links.new(sp.outputs['Green'],bs.inputs['Roughness']); nt.links.new(sp.outputs['Blue'],bs.inputs['Metallic'])
tn=tx(B_N); nm=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tn.outputs['Color'],nm.inputs['Color']); nt.links.new(nm.outputs['Normal'],bs.inputs['Normal'])
mt.use_backface_culling=False
# ---------------------------------------------------------------- 4. alte Schaftflaechen entfernen
def weg(o,liste):
    me=o.data; bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); dl=[bm.faces[i] for i in liste]
    bmesh.ops.delete(bm,geom=dl,context='FACES'); bm.to_mesh(me); bm.free(); me.update(); print('ST',o.name,'alte Schaftflaechen entfernt',len(dl))
weg(dm,WEG_D); weg(ur,WEG_R)
# ---------------------------------------------------------------- 5. Gewichte von den naechsten Punkten (Haut oben, alter Stiefel unten) und ins Netz einfuegen
def gewichte(o_neu,quelle):
    me=quelle.data; P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    gn=[g.name for g in quelle.vertex_groups]
    sel=np.zeros(len(P),bool)
    for s_ in 'LR':
        s,r,_=zyl(P,s_); sel|=(r<R_WEG+.01)&(s>.10)&(s<.36)
    idx=np.nonzero(sel)[0]; kd=KDTree(len(idx))
    for j,i in enumerate(idx): kd.insert(P[i],j)
    kd.balance()
    for v in o_neu.data.vertices:
        acc={}
        nn=kd.find_n(v.co,6); w=[1/(d+.003) for _,_,d in nn]; ws=sum(w)
        for (co,j,d),wi in zip(nn,w):
            for e in me.vertices[int(idx[j])].groups: acc[gn[e.group]]=acc.get(gn[e.group],0)+e.weight*wi/ws
        top=sorted(acc.items(),key=lambda x:-x[1])[:4]; sm=sum(x[1] for x in top)
        for n,x in top:
            if x/sm<.01: continue
            vg=o_neu.vertex_groups.get(n) or o_neu.vertex_groups.new(name=n); vg.add([v.index],x/sm,'REPLACE')
def einfuegen(ziel,teile,quelle):
    for t in teile:
        t.data.materials.append(mt); gewichte(t,quelle)
    bpy.ops.object.select_all(action='DESELECT')
    for t in teile: t.select_set(True)
    ziel.select_set(True); bpy.context.view_layer.objects.active=ziel; bpy.ops.object.join()
    print('ST eingefuegt in',ziel.name,'Materialien',[m.name for m in ziel.data.materials],'Punkte',len(ziel.data.vertices))
einfuegen(dm,[netz('L','StL'),netz('R','StR')],dm)
einfuegen(ur,[netz('L','StL2'),netz('R','StR2')],dm)
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_stiefel.blend',compress=True); print('ST gespeichert')
# ---------------------------------------------------------------- Kontrollbilder (Ruhelage, Workbench)
if 'bild' in A_:
    Z=A_[A_.index('bild')+1]+'/'
    for t_ in ao.animation_data.nla_tracks: t_.mute=True
    ao.animation_data.action=None
    for pb in ao.pose.bones: pb.matrix_basis.identity()
    sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.light='STUDIO'; sh.show_cavity=True; sh.cavity_type='BOTH'; sh.color_type='TEXTURE'; sh.show_backface_culling=True; sc.view_settings.view_transform='Standard'
    sc.world=bpy.data.worlds.new('w2'); sc.world.color=(.75,.75,.78); sh.background_type='WORLD'
    cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'; sc.render.resolution_x=sc.render.resolution_y=480
    def foto(name,sicht,r,ziel,gr):
        for o in bpy.data.objects:
            if o.type=='MESH': o.hide_render=o.name not in sicht
        d=Vector(r).normalized(); cc.location=Vector(ziel)+d*5; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); cam.ortho_scale=gr
        sc.render.filepath=Z+name+'.png'; bpy.ops.render.render(write_still=True)
    for s_,ziel in (('L',(0.075,-0.03,0.42)),('R',(-0.13,-0.31,0.42))):
        for i in range(4):
            a=math.radians(i*90+30); r=(math.sin(a),-math.cos(a),.25)
            foto('st%s%d'%(s_,i),{'Daemonin'},r,ziel,.26)
            foto('su%s%d'%(s_,i),{'UltRest','UltKoerper'},r,ziel,.26)
    print('ST Bilder fertig')