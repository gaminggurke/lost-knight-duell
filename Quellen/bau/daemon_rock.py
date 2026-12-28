# Daemonenkoenigin: Rock der Ritterin (mit den zwei langen Seitenteilen) statt Schurz und Schleppe.
# Kette: daemon_anim.py -> daemon_ult.py -> daemon_wippe.py -> hier -> daemon_export.py. Aufruf: blender -b --python daemon_rock.py -- <work> [bild <ordner>]
# Liest work/daemon_wippe.blend und (nur lesend) Spiel/modelle/ritterin.glb, schreibt work/daemon_rock.blend.
# - Schurz, Schleppe (Teil des Netzes "Daemonin", Ketten rock0..17) und der Hueftstoff dahinter fallen weg, ebenso ihre Knochen und Animationsspuren.
# - Der Rock der Ritterin (ihre Ketten rock0..11, Gewichte wie bei ihr) wird auf Becken und Hueften der Daemonin gesetzt (eigenes Netz "Rock"),
#   so weit nach aussen geschoben, dass er Koerper und Beine nicht durchdringt; die Seitenteile werden laenger (Ketten dort feiner unterteilt),
#   vorne reichen die Rueschen etwas tiefer (verdecken den Ansatz ihres Body-Vorderteils).
# - Animationen: rock<k>_0 folgt den Oberschenkeln wie bei der Ritterin (minigame/Quellen/bau/anim_neu.py), den Rest macht im Spiel die Federphysik.
# - Neue Textur: Struktur des Ritterin-Rocks, umgefaerbt in dunkles Violett mit altgoldenen Kanten und dezentem Stoffmuster.
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector, Matrix, Quaternion
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
RIT='/var/home/cornichon/Downloads/lost-knight-duell/Spiel/modelle/ritterin.glb'
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
NUR_BILD='nurbild' in A_
bpy.ops.wm.open_mainfile(filepath=WORK+('daemon_rock.blend' if NUR_BILD else 'daemon_wippe.blend'))
ao=bpy.data.objects['Skelett']; dm=bpy.data.objects['Daemonin']
def gewichte(o,pref):
    gn=[g.name for g in o.vertex_groups]; return np.array([sum(e.weight for e in v.groups if gn[e.group].startswith(pref)) for v in o.data.vertices])
def lage(o):
    P=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get('co',P); return P.reshape(-1,3)
if not NUR_BILD:
    # ---------------------------------------------------------------- 1. Schurz und Schleppe entfernen
    rw=gewichte(dm,'rock'); bm=bmesh.new(); bm.from_mesh(dm.data); bm.verts.ensure_lookup_table()
    weg=[f for f in bm.faces if sum(rw[v.index]>.5 for v in f.verts)*2>len(f.verts)]
    bmesh.ops.delete(bm,geom=weg,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    # kleine abgetrennte Reste der Schleppe
    bm.faces.ensure_lookup_table(); seen=set(); klein=[]
    for f0 in bm.faces:
        if f0 in seen: continue
        st=[f0]; seen.add(f0); g=[]
        while st:
            f=st.pop(); g.append(f)
            for e in f.edges:
                for f2 in e.link_faces:
                    if f2 not in seen: seen.add(f2); st.append(f2)
        if len(g)<40: klein+=g
    bmesh.ops.delete(bm,geom=klein,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    # Rest des Schurz-Randes, der am rechten Oberschenkel innen herabhing (duenner Streifen, war bisher vom Schurz verdeckt)
    bm.verts.index_update(); P_=np.array([v.co[:] for v in bm.verts]); x_,y_,z_=P_.T
    streif=(np.abs(x_-(-.0503*z_+.0586))<.024)&(np.abs(y_-(.0193*z_-.3428))<.024)&(z_>.5)&(z_<.835)
    st_=[f for f in bm.faces if all(streif[v.index] for v in f.verts)]; bmesh.ops.delete(bm,geom=st_,context='FACES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    print('ROCK Daemonin: entfernt',len(weg),'Flaechen, Reste',len(klein),'Streifen',len(st_)); bm.to_mesh(dm.data); bm.free()
    for o in [q for q in bpy.data.objects if q.type=='MESH']:
        gs=[g for g in o.vertex_groups if g.name.startswith('rock')]
        if not gs: continue
        gi={g.index for g in gs}; hip=o.vertex_groups.get('hips') or o.vertex_groups.new(name='hips'); n=0
        for v in o.data.vertices:
            w=sum(e.weight for e in v.groups if e.group in gi)
            if w>0: hip.add([v.index],w,'ADD'); n+=1
        for g in gs: o.vertex_groups.remove(g)
        print('ROCK Gewichte',o.name,'an hips:',n)
    hs=bpy.data.objects['Hueftstoff']; hm=hs.data; bpy.data.objects.remove(hs); bpy.data.meshes.remove(hm)
    bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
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
    for a in bpy.data.actions:
        for cb in kurven(a):
            for fc in [f for f in cb.fcurves if f.data_path.startswith('pose.bones["rock')]: cb.fcurves.remove(fc)
    # ---------------------------------------------------------------- 2. Rock der Ritterin holen
    alt=(set(bpy.data.objects),set(bpy.data.actions),set(bpy.data.images),set(bpy.data.materials),set(bpy.data.meshes),set(bpy.data.armatures))
    bpy.ops.import_scene.gltf(filepath=RIT)
    neu_o=[o for o in bpy.data.objects if o not in alt[0]]
    ro=[o for o in neu_o if o.type=='MESH' and o.name.startswith('Ritterin')][0]; ra=[o for o in neu_o if o.type=='ARMATURE'][0]
    RBn={b.name:(np.array(ra.matrix_world@b.head_local),np.array(ra.matrix_world@b.tail_local)) for b in ra.data.bones}
    rrw=gewichte(ro,'rock'); P_R=lage(ro)# ---------------------------------------------------------------- 3. Rock ausschneiden und einpassen
    KG=('hips','spine','thighR','thighL','shinR','shinL','footR','footL','brustL','brustR','chest')
    def koerper(o):
        gn=[g.name for g in o.vertex_groups]; P=lage(o); M=np.array(o.matrix_world)
        k=np.array([sum(e.weight for e in v.groups if gn[e.group] in KG) for v in o.data.vertices]); h=np.array([sum(e.weight for e in v.groups if gn[e.group].startswith('haar') or gn[e.group].startswith('rock')) for v in o.data.vertices])
        P=P@M[:3,:3].T+M[:3,3]; return P[(k>.6)&(h<.05)]
    def becken(h): # Mitte zwischen den Hueftgelenken und Drehung der Huefte in der Ruhelage
        r,l=h('thighR'),h('thighL'); d=l-r; return (r+l)/2, math.atan2(d[1],d[0])
    cR,aR=becken(lambda n:RBn[n][0]); cD,aD=becken(lambda n:np.array(ao.data.bones[n].head_local))
    NT,Z0,DZ,NZ=72,0.0,.01,130
    def winkel(P,c): return (np.arctan2(P[:,0]-c[0],-(P[:,1]-c[1])))%(2*np.pi)
    def profil(P,c): # groesster Abstand von der Beckenachse je Winkel und Hoehe
        t=(winkel(P,c)/(2*np.pi)*NT).astype(int)%NT; z=np.clip(((P[:,2]-Z0)/DZ).astype(int),0,NZ-1); r=np.hypot(P[:,0]-c[0],P[:,1]-c[1]); F=np.zeros((NT,NZ)); np.maximum.at(F,(t,z),r); return F
    KR=koerper(ro); KD=koerper(dm); FR=profil(KR,cR); FD=profil(KD,cD)
    SV=(np.linalg.norm(np.array(ao.data.bones['thighR'].head_local)-np.array(ao.data.bones['shinR'].head_local))+np.linalg.norm(np.array(ao.data.bones['thighL'].head_local)-np.array(ao.data.bones['shinL'].head_local)))/(np.linalg.norm(RBn['thighR'][0]-RBn['shinR'][0])+np.linalg.norm(RBn['thighL'][0]-RBn['shinL'][0]))
    dT=aD-aR; cs,sn=math.cos(dT),math.sin(dT)
    # Breite: Hueftprofil vergleichen (Hoehe der Hueftgelenke bis 10 cm darueber)
    q=[]
    for dz in np.arange(-.04,.11,.01):
        zr=int((cR[2]+dz-Z0)/DZ); zd=int((cD[2]+dz*SV-Z0)/DZ); sh=int(round(dT/(2*np.pi)*NT))
        a=FR[:,zr]; b=np.roll(FD[:,zd],-sh); m=(a>.05)&(b>.05); q+=list(b[m]/a[m])
    SH=float(np.median(q)); print('ROCK Becken Ritterin',np.round(cR,3),round(math.degrees(aR),1),'Daemonin',np.round(cD,3),round(math.degrees(aD),1),'Massstab quer',round(SH,3),'hoch',round(SV,3))
    def setzen(P): # Ritterin -> Daemonin
        d=P-cR; x=(cs*d[:,0]-sn*d[:,1])*SH; y=(sn*d[:,0]+cs*d[:,1])*SH; return np.stack([cD[0]+x,cD[1]+y,cD[2]+d[:,2]*SV],-1)
    # Ausschneiden: alle Flaechen mit Rockgewicht, oben gerade abgeschnitten
    OBEN_R=1.035
    bm=bmesh.new(); bm.from_mesh(ro.data); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not all(rrw[v.index]>0 for v in f.verts)],context='FACES')
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
    r_=bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,OBEN_R),plane_no=(0,0,1),clear_outer=True)
    bm.verts.ensure_lookup_table(); print('ROCK ausgeschnitten',len(bm.verts),'Punkte',len(bm.faces),'Flaechen')
    rme=bpy.data.meshes.new('Rock'); bm.to_mesh(rme); bm.free()
    rk=bpy.data.objects.new('Rock',rme); bpy.context.scene.collection.objects.link(rk)
    # Gewichte der Ritterin mitnehmen (Gruppen nach Namen)
    for g in ro.vertex_groups: rk.vertex_groups.new(name=g.name)
    P=setzen(lage(rk))
    # Seitenteile laenger: unterhalb der Ruesche wird alles um LANG gestreckt (weicher Uebergang ueber H_)
    Z_CUT=cD[2]+(.80-cR[2])*SV; LANG=float(A_[A_.index('lang')+1]) if 'lang' in A_ else 1.5; H_=.06
    def strecken(z):
        d=np.maximum(Z_CUT-z,0); t=np.minimum(d/H_,1); g=np.where(d<H_,d+(LANG-1)*H_*(t**3-t**4/2),d+(LANG-1)*(d-H_/2)); return np.where(z<Z_CUT,Z_CUT-g,z)
    P[:,2]=strecken(P[:,2])
    OBEN_D=float(P[:,2].max()); print('ROCK oben',round(OBEN_D,3),'Ruesche bis',round(Z_CUT,3),'unten',round(float(P[:,2].min()),3))
    # Vorne ist der Rock der Ritterin sehr kurz; darunter haengt bei der Daemonin der Ansatz ihres Body-Vorderteils (mit dem Koerper verbunden,
    # nicht sauber zu entfernen). Die Rueschen vorne werden deshalb nach unten verlaengert, bis der Saum etwa gleich hoch umlaeuft.
    SAUM,VORN_MITTE,VORN_BREITE=.855,20.0,48.0
    def vorn_w(a): # 1 vorne (um VORN_MITTE), weich auf 0 bis vor die Seitenteile
        d=np.abs((np.degrees(a)-VORN_MITTE+180)%360-180); return ss((VORN_BREITE+28-d)/28)
    aV=winkel(P,cD); ob=(P[:,2]>Z_CUT); tb=(aV/(2*np.pi)*NT).astype(int)%NT; ZB=np.full(NT,9.0); np.minimum.at(ZB,tb[ob],P[ob,2])
    ZB=np.where(ZB>5,np.nan,ZB); ZB=np.where(np.isnan(ZB),np.nanmax(ZB),ZB)
    for _ in range(3): ZB=np.minimum(ZB,(np.roll(ZB,1)+ZB+np.roll(ZB,-1))/3)
    def vorn_s(a):
        i=(a/(2*np.pi)*NT).astype(int)%NT; zb=ZB[i]; zt=zb+(np.minimum(zb,SAUM)-zb)*vorn_w(a); return (OBEN_D-zt)/np.maximum(OBEN_D-zb,1e-3)
    def vorn(Q):
        Q=Q.copy(); a=winkel(Q,cD); f=vorn_s(a); m=Q[:,2]>Z_CUT-.02; Q[m,2]=OBEN_D-(OBEN_D-Q[m,2])*f[m]; return Q
    P=vorn(P); print('ROCK vorn verlaengert bis',round(float(P[vorn_w(winkel(P,cD))>.9,2].min()),3))    # Nicht in Koerper und Beine: Feld der noetigen Verschiebung nach aussen (je Winkel und Hoehe), oben eng anliegend
    LUFT,LUFT_OBEN=.014,.005
    def bins(P):
        return (winkel(P,cD)/(2*np.pi)*NT).astype(int)%NT, np.clip(((P[:,2]-Z0)/DZ).astype(int),0,NZ-1)
    def glatt(F,n,max_=True):
        for _ in range(n):
            G=F.copy()
            if max_: G=np.maximum.reduce([F,np.roll(F,1,0),np.roll(F,-1,0)]); G[:,1:-1]=np.maximum.reduce([G[:,1:-1],G[:,:-2],G[:,2:]])
            F=(np.roll(G,1,0)+2*G+np.roll(G,-1,0))/4; F[:,1:-1]=(F[:,:-2]+2*F[:,1:-1]+F[:,2:])/4
        return F
    def schieben(P,oben):
        t,z=bins(P); r=np.hypot(P[:,0]-cD[0],P[:,1]-cD[1]); IN=np.full((NT,NZ),9.0); np.minimum.at(IN,(t,z),r); ok=(IN<9)&(FD>0)
        F=glatt(np.where(ok,np.maximum(FD+LUFT-IN,0),0),3)
        if oben: # oberstes Band liegt eng an (auch nach innen), je Winkel gemittelt
            zt=Z0+DZ*(np.arange(NZ)+.5); wt=ss((zt-(OBEN_D-.07))/.05)[None,:]; band=(zt>OBEN_D-.05)[None,:]
            tb=np.nanmedian(np.where(ok&band,FD+LUFT_OBEN-IN,np.nan),axis=1); tb=np.where(np.isnan(tb),0,tb)
            for _ in range(4): tb=(np.roll(tb,1)+2*tb+np.roll(tb,-1))/4
            F=F*(1-wt)+wt*np.maximum(tb[:,None],glatt(np.where(ok,np.maximum(FD+LUFT_OBEN-IN,0),0),2))
        f=F[t,z]; d=np.stack([P[:,0]-cD[0],P[:,1]-cD[1]],-1)/np.maximum(r,1e-6)[:,None]; Q=P.copy(); Q[:,:2]+=d*f[:,None]; return Q
    def zu_nah(P):
        t,z=bins(P); r=np.hypot(P[:,0]-cD[0],P[:,1]-cD[1]); IN=np.full((NT,NZ),9.0); np.minimum.at(IN,(t,z),r); return int(((IN<9)&(FD>0)&(IN<FD+.003)).sum())
    P1=P.copy(); P2=schieben(P,True)
    for it in range(4): # Nachkontrolle, nur noch nach aussen
        n_=zu_nah(P2); print('ROCK zu nah (Felder)',n_)
        if n_==0: break
        P2=schieben(P2,False)
    rk.data.vertices.foreach_set('co',P2.ravel()); rk.data.update()
    # ---------------------------------------------------------------- 4. Knochenketten (wie bei der Ritterin, Seitenteile feiner unterteilt) und Gewichte
    from mathutils.kdtree import KDTree
    kt=KDTree(len(P1))
    for i,c in enumerate(P1): kt.insert(c,i)
    kt.balance()
    def mitziehen(q): # Knochenpunkte wandern mit dem Stoff um sie herum
        q=np.array(q,float); n=kt.find_range(q,.04)
        if not n: n=kt.find_n(q,8)
        w=np.array([1/(d+.01) for _,_,d in n]); i=np.array([j for _,j,_ in n]); return q+((P2[i]-P1[i])*w[:,None]).sum(0)/w.sum()
    GL=.13 # Gliedlaenge der Ritterin
    KET={}
    NR=len([n for n in RBn if n.startswith('rock') and n.endswith('_0')])
    for k in range(NR):
        n=0
        while f'rock{k}_{n}' in RBn: n+=1
        pts=[RBn[f'rock{k}_{j}'][0] for j in range(n)]+[RBn[f'rock{k}_{n-1}'][1]]
        Q=setzen(np.array(pts)); Q[:,2]=strecken(Q[:,2]); Q=vorn(Q); Q=np.array([mitziehen(q) for q in Q])
        j0=next((j for j in range(len(Q)) if Q[j,2]<Z_CUT-.01),None)
        if j0 is not None: # ab dem Glied, das unter die Ruesche reicht, neu und gleichmaessig unterteilen
            T_=Q[j0-1:]; sl=np.r_[0,np.cumsum(np.linalg.norm(np.diff(T_,axis=0),axis=1))]; m=max(len(T_)-1,int(round(sl[-1]/GL)))
            u=np.linspace(0,sl[-1],m+1); R_=np.stack([np.interp(u,sl,T_[:,a]) for a in range(3)],-1); Q=np.r_[Q[:j0-1],R_]
        KET[k]=dict(Q=Q,alt=n,j0=(j0-1 if j0 is not None else None))
        print('ROCK Kette',k,'Glieder',n,'->',len(Q)-1,'unten',round(float(Q[-1,2]),3))
    bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
    for k,K_ in KET.items():
        Q=K_['Q']
        for j in range(len(Q)-1):
            eb=ao.data.edit_bones.new(f'rock{k}_{j}'); eb.head=Vector(Q[j]); eb.tail=Vector(Q[j+1]); eb.roll=0.0
            eb.parent=ao.data.edit_bones['hips' if j==0 else f'rock{k}_{j-1}']; eb.use_connect=False; eb.use_deform=True
    bpy.ops.object.mode_set(mode='OBJECT')
    # Gewichte: wie bei der Ritterin; in neu unterteilten Ketten wird der Anteil ab j0 nach der Hoehe verteilt (wie in ihrem Rig: weiche Baender)
    me=rk.data; gid={g.name:g.index for g in rk.vertex_groups}; zv=P2[:,2]
    for k,K_ in KET.items():
        if K_['j0'] is None: continue
        j0=K_['j0']; alt_=[gid[f'rock{k}_{j}'] for j in range(j0,K_['alt'])]; W=np.zeros(len(me.vertices))
        for v in me.vertices:
            for e in v.groups:
                if e.group in alt_: W[v.index]+=e.weight
        for j in range(j0,K_['alt']): rk.vertex_groups.remove(rk.vertex_groups[f'rock{k}_{j}'])
        zb=K_['Q'][:,2]; rem=W.copy(); nb=len(zb)-1; h=.05
        for j in range(j0,nb):
            if j<nb-1: w=ss((zb[j+1]+h-zv)/(2*h)); g_=rem*(1-w); rem=rem*w
            else: g_=rem
            vg=rk.vertex_groups.new(name=f'rock{k}_{j}'); i_=np.nonzero(g_>.003)[0]
            for i in i_: vg.add([int(i)],float(g_[i]),'REPLACE')
    # nur Gruppen behalten, die es im Skelett gibt (glTF-Import legt alle Gelenke an)
    for g in list(rk.vertex_groups):
        if g.name not in ao.data.bones: rk.vertex_groups.remove(g)
    gn=[g.name for g in rk.vertex_groups]
    leer=[i for i,v in enumerate(me.vertices) if sum(e.weight for e in v.groups)<1e-4]; print('ROCK ohne Gewicht',len(leer))
    for i in leer: rk.vertex_groups['hips'].add([i],1.0,'REPLACE')
    for v in me.vertices: # auf 4 Knochen kuerzen und normieren
        gs=sorted(((e.weight,e.group) for e in v.groups),reverse=True); keep=gs[:4]; s_=sum(w for w,_ in keep) or 1
        for w,g in gs[4:]: rk.vertex_groups[g].remove([v.index])
        for w,g in keep: rk.vertex_groups[g].add([v.index],w/s_,'REPLACE')
    rk.parent=ao; md=rk.modifiers.new('Skelett','ARMATURE'); md.object=ao
    # ---------------------------------------------------------------- 5. Animationen: rock<k>_0 folgt den Oberschenkeln teilweise (wie bei der Ritterin, anim_neu.py)
    ROCK_ANTEIL=.85 # P['skirt'] der Ritterin, die meisten Bewegungen liegen bei 0,8..0,9
    B3={b.name:b.matrix_local.to_3x3() for b in ao.data.bones}; PAR={b.name:(b.parent.name if b.parent else None) for b in ao.data.bones}
    HDD={s:(ao.data.bones['shin'+s].head_local-ao.data.bones['thigh'+s].head_local).normalized() for s in 'RL'}
    def quat(cb,b,fr):
        fc=[cb.fcurves.find(f'pose.bones["{b}"].rotation_quaternion',index=i) for i in range(4)]
        if fc[0] is None: return Quaternion()
        return Quaternion([f.evaluate(fr) for f in fc]).normalized()
    n_keys=0
    for t_ in ao.animation_data.nla_tracks:
        for st in t_.strips:
            a=st.action; cbs=kurven(a)
            if not cbs: continue
            cb=cbs[0]; f0,f1=int(a.frame_range[0]),int(a.frame_range[1]); werte={k:[] for k in KET}
            for fr in range(f0,f1+1):
                R={}
                for b in ('root','hips','thighR','thighL'):
                    Rb=B3[b]@quat(cb,b,fr).to_matrix()@B3[b].transposed(); p_=PAR[b]; R[b]=(R[p_]@Rb) if p_ in R else Rb
                qh=R['hips'].to_quaternion(); q=[]
                for s in 'RL':
                    cur=R['thigh'+s]@HDD[s]; hd2=Vector((cur.x*.4,cur.y,cur.z)).normalized(); q.append(Vector((0,0,-1)).rotation_difference(hd2))
                for k in KET:
                    phi=k*2*math.pi/NR; side=math.sin(phi); wl=.5+.5*max(-1,min(1,side*1.6)); amt=(.62 if math.cos(phi)>.3 else .42)*ROCK_ANTEIL
                    dq=q[0].slerp(q[1],wl); fw=dq@Vector((0,0,-1)); a_=amt if (-fw.y)*math.cos(phi)>0 else amt*.25
                    Rr=(Quaternion().slerp(dq,a_)@qh).to_matrix(); Rl=R['hips'].transposed()@Rr; B=B3[f'rock{k}_0']; bq=(B.transposed()@Rl@B).to_quaternion()
                    if werte[k] and werte[k][-1][1].dot(bq)<0: bq.negate()
                    werte[k].append((fr,bq))
            for k,l in werte.items():
                for i in range(4):
                    fc=cb.fcurves.new(f'pose.bones["rock{k}_0"].rotation_quaternion',index=i)
                    fc.keyframe_points.add(len(l)); fc.keyframe_points.foreach_set('co',np.array([(fr,q_[i]) for fr,q_ in l],np.float32).ravel())
                    for kp in fc.keyframe_points: kp.interpolation='LINEAR'
                    fc.update(); n_keys+=len(l)
    print('ROCK Animationsschluessel',n_keys)
    # ---------------------------------------------------------------- 6. Material: Stoff des Ritterin-Rocks, umgefaerbt (dunkles Violett, altgoldene Kanten, feines Stoffmuster)
    mat_r=ro.data.materials[0]; nt_r=mat_r.node_tree
    bs_r=[n for n in nt_r.nodes if n.type=='BSDF_PRINCIPLED'][0]
    def bild_an(eingang):
        l=bs_r.inputs[eingang].links
        if not l: return None
        n=l[0].from_node
        while n.type!='TEX_IMAGE':
            n=[i.links[0].from_node for i in n.inputs if i.links][0]
        return n.image
    FARBE_R=bild_an('Base Color'); NORM_R=bild_an('Normal'); print('ROCK Ritterin-Bilder',FARBE_R and FARBE_R.size[:],NORM_R and NORM_R.size[:])
    W_,H_i=FARBE_R.size; px=np.empty(W_*H_i*4,np.float32); FARBE_R.pixels.foreach_get(px); px=px.reshape(H_i,W_,4)
    C_=px[...,:3]; mx=C_.max(-1); mn=C_.min(-1); sat=(mx-mn)/np.maximum(mx,1e-4); lum=C_@np.array([.299,.587,.114])
    hue=np.zeros_like(mx); r_,g_,b_=C_[...,0],C_[...,1],C_[...,2]; dd=np.maximum(mx-mn,1e-6)
    hue=np.where(mx==r_,((g_-b_)/dd)%6,np.where(mx==g_,(b_-r_)/dd+2,(r_-g_)/dd+4))*60
    gold=ss((sat-.18)/.17)*ss(1-np.abs(hue-45)/30)
    DUNKEL=np.array([.028,.010,.052]); MITTE=np.array([.19,.062,.32]); HELL=np.array([.42,.23,.62]); ALTGOLD=np.array([.70,.52,.26])
    l_=np.clip(lum/.92,0,1)[...,None]; stoff=np.where(l_<.75,DUNKEL+(MITTE-DUNKEL)*ss(l_/.75),MITTE+(HELL-MITTE)*ss((l_-.75)/.25)*.55)
    metall=ALTGOLD*np.clip(lum*1.15,0,1)[...,None]
    neu=stoff*(1-gold[...,None])+metall*gold[...,None]
    px2=np.concatenate([neu,px[...,3:]],-1).astype(np.float32)
    FQ=bpy.data.images.new('Rock_Quelle',W_,H_i,alpha=False); FQ.colorspace_settings.name=FARBE_R.colorspace_settings.name; FQ.pixels.foreach_set(px2.ravel())
    GM=bpy.data.images.new('Rock_Goldmaske',W_,H_i,alpha=False); GM.colorspace_settings.name='Non-Color'; GM.pixels.foreach_set(np.concatenate([np.repeat(gold[...,None],3,-1),np.ones((H_i,W_,1))],-1).astype(np.float32).ravel())
    del px,px2,C_,neu,stoff,metall
    # neue UV-Abwicklung, Bilder backen
    uv_alt=me.uv_layers[0]; uv_alt.name='alt'; uv_neu=me.uv_layers.new(name='UVMap'); me.uv_layers.active=uv_neu
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=rk; rk.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.004,area_weight=0.0); bpy.ops.object.mode_set(mode='OBJECT')
    me=rk.data; me.uv_layers.active=me.uv_layers['UVMap']
    GR=2048
    def neues(n,farbe=True):
        im=bpy.data.images.new(n,GR,GR,alpha=False); im.colorspace_settings.name='sRGB' if farbe else 'Non-Color'; return im
    B_F,B_O,B_N=neues('Rock_Stoff'),neues('Rock_ORM',False),neues('Rock_Normal',False)
    mb=bpy.data.materials.new('Rock_Backen'); mb.use_nodes=True; nt=mb.node_tree; nt.nodes.clear()
    uvn=nt.nodes.new('ShaderNodeUVMap'); uvn.uv_map='alt'
    def tex(im):
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; nt.links.new(uvn.outputs['UV'],t.inputs['Vector']); return t
    tq,tg=tex(FQ),tex(GM)
    # feines Muster im Objektraum: wolkiger Schimmer und schraege Fadenlinien
    tc=nt.nodes.new('ShaderNodeTexCoord'); no=nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=38; no.inputs['Detail'].default_value=4; nt.links.new(tc.outputs['Object'],no.inputs['Vector'])
    wv=nt.nodes.new('ShaderNodeTexWave'); wv.wave_type='BANDS'; wv.bands_direction='DIAGONAL'; wv.inputs['Scale'].default_value=260; wv.inputs['Distortion'].default_value=1.5; nt.links.new(tc.outputs['Object'],wv.inputs['Vector'])
    def mathn(op,a,b):
        m=nt.nodes.new('ShaderNodeMath'); m.operation=op
        for i,x in enumerate((a,b)):
            if isinstance(x,(int,float)): m.inputs[i].default_value=x
            else: nt.links.new(x,m.inputs[i])
        return m.outputs[0]
    muster=mathn('ADD',mathn('MULTIPLY',mathn('SUBTRACT',no.outputs['Fac'],.5),.30),mathn('MULTIPLY',mathn('SUBTRACT',wv.outputs['Fac'],.5),.07))
    stoffanteil=mathn('SUBTRACT',1.0,tg.outputs['Color'])
    faktor=mathn('ADD',1.0,mathn('MULTIPLY',muster,stoffanteil))
    mul=nt.nodes.new('ShaderNodeVectorMath'); mul.operation='SCALE'; nt.links.new(tq.outputs['Color'],mul.inputs[0]); nt.links.new(faktor,mul.inputs['Scale'])
    em=nt.nodes.new('ShaderNodeEmission'); out=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(em.outputs[0],out.inputs['Surface'])
    # ORM: R=1, G=Rauheit (Stoff glaenzt satiniert, Gold glatter), B=Metall nur im Gold
    rau=mathn('ADD',mathn('MULTIPLY',tg.outputs['Color'],-.12),mathn('ADD',.46,mathn('MULTIPLY',muster,.25)))
    met=mathn('MULTIPLY',tg.outputs['Color'],.65)
    cmb=nt.nodes.new('ShaderNodeCombineColor'); cmb.inputs[0].default_value=1.0; nt.links.new(rau,cmb.inputs[1]); nt.links.new(met,cmb.inputs[2])
    ziel=nt.nodes.new('ShaderNodeTexImage')
    rk.data.materials.clear(); rk.data.materials.append(mb)
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=1; sc.render.bake.margin=8; sc.render.bake.use_clear=True
    def backen(im,quelle,art='EMIT'):
        ziel.image=im; nt.nodes.active=ziel
        if quelle is not None: nt.links.new(quelle,em.inputs['Color'])
        bpy.ops.object.bake(type=art,use_selected_to_active=False)
        print('ROCK gebacken',im.name)
    backen(B_F,mul.outputs[0]); backen(B_O,cmb.outputs[0])
    if NORM_R is not None: # Struktur der Ritterin als Normalenkarte (Tangentenraum der alten UV in den der neuen)
        tn=tex(NORM_R); nm_=nt.nodes.new('ShaderNodeNormalMap'); nm_.uv_map='alt'; nt.links.new(tn.outputs['Color'],nm_.inputs['Color'])
        df=nt.nodes.new('ShaderNodeBsdfDiffuse'); nt.links.new(nm_.outputs['Normal'],df.inputs['Normal']); nt.links.new(df.outputs[0],out.inputs['Surface'])
        me=rk.data; me.uv_layers.active=me.uv_layers['UVMap']; backen(B_N,None,'NORMAL')
    for im in (B_F,B_O,B_N): im.pack()
    # endgueltiges Material
    mt=bpy.data.materials.new('Rock'); mt.use_nodes=True; nt2=mt.node_tree; bs=[n for n in nt2.nodes if n.type=='BSDF_PRINCIPLED'][0]
    def t2(im):
        t=nt2.nodes.new('ShaderNodeTexImage'); t.image=im; return t
    f_=t2(B_F); nt2.links.new(f_.outputs['Color'],bs.inputs['Base Color'])
    o_=t2(B_O); sp=nt2.nodes.new('ShaderNodeSeparateColor'); nt2.links.new(o_.outputs['Color'],sp.inputs[0]); nt2.links.new(sp.outputs['Green'],bs.inputs['Roughness']); nt2.links.new(sp.outputs['Blue'],bs.inputs['Metallic'])
    if NORM_R is not None:
        n_=t2(B_N); nmap=nt2.nodes.new('ShaderNodeNormalMap'); nt2.links.new(n_.outputs['Color'],nmap.inputs['Color']); nt2.links.new(nmap.outputs['Normal'],bs.inputs['Normal'])
    mt.use_backface_culling=False
    me=rk.data; rk.data.materials.clear(); rk.data.materials.append(mt); me.uv_layers.remove(me.uv_layers['alt'])
    for p_ in me.polygons: p_.use_smooth=True
    # ---------------------------------------------------------------- 7. Aufraeumen: alles Importierte der Ritterin wieder weg
    for o in neu_o: bpy.data.objects.remove(o)
    for coll,alt_ in ((bpy.data.actions,alt[1]),(bpy.data.meshes,alt[4]),(bpy.data.armatures,alt[5]),(bpy.data.materials,alt[3]),(bpy.data.images,alt[2])):
        for x in [x for x in coll if x not in alt_ and x.users==0]: coll.remove(x)
    for x in (mb,FQ,GM):
        try: (bpy.data.materials if x is mb else bpy.data.images).remove(x)
        except Exception: pass
    for x in [x for x in bpy.data.images if x not in alt[2] and x.name not in ('Rock_Stoff','Rock_ORM','Rock_Normal')]: bpy.data.images.remove(x)
    print('ROCK Objekte',sorted(o.name for o in bpy.data.objects))
    bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_rock.blend',compress=True); print('ROCK gespeichert')
# ---------------------------------------------------------------- Kontrollbilder (Ruhelage): vorn, seitlich, hinten
if 'bild' in A_:
    Z=A_[A_.index('bild')+1]+'/'; sc=bpy.context.scene; ao=bpy.data.objects['Skelett']
    for t_ in ao.animation_data.nla_tracks: t_.mute=True
    ao.animation_data.action=None
    for pb in ao.pose.bones: pb.matrix_basis.identity()
    for q in bpy.data.objects:
        if q.type=='MESH': q.hide_render=q.name in ('UltKoerper','UltRest','FaustL')+(('UmhangL','UmhangR','Schild') if 'nah' in A_ else ())
    sc.render.engine='BLENDER_EEVEE'; sc.render.resolution_x=600; sc.render.resolution_y=900; sc.render.image_settings.file_format='JPEG'
    wo=bpy.data.worlds.new('w'); sc.world=wo; wo.color=(.35,.35,.38)
    for i,(x_,y_,z_) in enumerate(((2,-2,3),(-3,-1,2),(1,3,2.5))):
        ld=bpy.data.lights.new('l%d'%i,'SUN'); ld.energy=(3.0,1.6,2.0)[i]; lo=bpy.data.objects.new('l%d'%i,ld); sc.collection.objects.link(lo); lo.rotation_euler=(-Vector((x_,y_,z_))).to_track_quat('-Z','Y').to_euler()
    cam=bpy.data.cameras.new('c'); cam.lens=50; cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc
    for w_ in (0,45,90,135,180,270):
        r=math.radians(w_); d=Vector((math.sin(r),-math.cos(r),0)); cc.location=Vector((0,-.12,.62 if 'nah' in A_ else .8))+d*(1.7 if 'nah' in A_ else 2.6)+Vector((0,0,.15)); cc.rotation_euler=(-d+Vector((0,0,-.06))).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=Z+'rock_%03d.jpg'%w_; bpy.ops.render.render(write_still=True)