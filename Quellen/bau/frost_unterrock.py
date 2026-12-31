# Frostschuetzin: unter dem Rock (Auftrag 30.12. abends). Kette: ... -> frost_unterleib.py -> hier -> frost_export.py.
# Aufruf: blender -b -Y --factory-startup --python frost_unterrock.py -- <work/frost>
# Liest work/frost/frost_unterleib.blend und rig.npz (Teil je Punkt von Frost), schreibt work/frost/frost_unterrock.blend, unterrock.json und die
# Bilder unterrock_leggings_farbe.png, unterrock_leggings_orm.png, unterrock_rock_innen.png (in die .blend gepackt).
# Problem: unter dem Rock (rock*-Ketten, hinten und seitlich) lag die alte Bild-zu-3D-Form: ein Klumpen ohne Pofalte, der den Raum zwischen den
# Beinen und unter dem Po fuellt (bis 4-5 cm ueber dem natuerlichen Po), oben mit hellen Stellen. Sie traegt Leggings: der dunkelblaue Stoff
# der Beine laeuft jetzt nahtlos ueber Po und Huefte (ohne Slip, ohne Saum am Oberschenkel), mit dezentem Glanz und leichter Pofalte.
# Vorgehen (wie daemon_unterleib.py, aber als Stoff):
# 1. Leggings-Flaeche L = Flaechen des UltKoerper (MakeHuman, schon an ihren Anzug angepasst) hinten von der Taille (Z_TOP) bis auf die
#    Oberschenkel (Z_BOT) samt Schritt, sauber entlang einer glatten Grenze (Feld f = 0) geschnitten. Seitenraender hinter den Hueftfenstern
#    (Haut bis ~110 Grad), alle Raender liegen im alten Blau.
# 2. Altes Netz Frost: alle Koerperflaechen, die tiefer als MARGE_R unter L liegen, fallen weg (Klumpen, Strumpfzier hinten, Deckel).
#    Zierstuecke (Silber) fallen nur als Ganzes weg oder bleiben ganz.
# 3. Form von L: innen die Form des UltKoerper; am Rand (MARGE) liegt L genau UEBER mm ueber der alten Flaeche (oben an der Taille UNTER mm darunter),
#    dahinter (BLEND) weicher Uebergang. Pofalte und Falte unter dem Po werden wie von Stoff ueberspannt (nur nach aussen geglaettet).
#    Ueberall mindestens ROCK_ABST innerhalb der Innenseite des Rocks (Ruhelage), damit der liegende Rock gleich bleibt.
# 4. Gewichte: UltKoerper (hips/thigh/spine), zum Rand hin die der alten Flaeche (ohne rock/haar/Arme). Die Rock-Knochen bleiben unveraendert.
# 5. Material Frost_Leggings: Farbe am Rand aus der alten Textur, innen der Farbverlauf der Struempfe nach oben fortgesetzt, dazu eine leichte
#    Schattierung (Umgebungsverdeckung, Pofalte), Rauheit am Rand wie alt, auf dem Po 0,55 (dezenter Glanz). Bild ueber eigene UV (Smart UV).
# 6. Rock-Innenseite: Flaechen der Rockbahnen, deren Normale zum Koerper zeigt, bekommen Material Frost_RockInnen: die weich gemittelte Farbe
#    der Aussenseite, etwas dunkler (statt Haut-/Klumpenfarbe).
import bpy, bmesh, sys, os, math, json, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0].rstrip('/')+'/'
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_masse import K
bpy.ops.wm.open_mainfile(filepath=WORK+'frost_unterleib.blend')
ao=bpy.data.objects['Skelett']; fr=bpy.data.objects['Frost']; me=fr.data; uk=bpy.data.objects['UltKoerper']; ukm=uk.data
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
bk=lambda n: np.array(ao.data.bones[n].head_local)
C0=np.array([0.0,-0.10])        # Mitte fuer Winkel (wie die Rock-Ketten in frost_rig.py), 0 Grad = vorn (-Y), 90 = ihre linke Seite (+X)
TH_L,TH_R=121.0,249.0           # Seitenraender von L am Becken (Haut der Hueftfenster reicht links bis ~110, rechts ist dort Blau); 31.12.: 6 Grad Ueberlappung, damit die Kante im Sprint nicht vom Hautfenster abreisst
PSI_E=100.0                     # an den Oberschenkeln: L bis 100 Grad von hinten um die Beinachse
Z_TOP,Z_BOT=1.00,0.71           # oben unter den Rockansaetzen (rock*_0 bei 0,98), unten auf den Oberschenkeln
Y_SCH=-0.165                    # Schritt: vorn davon bleibt der Body (Schrittpunkt bei y -0,162)
MARGE,MARGE_R,BLEND=.015,.009,.055  # BLEND 31.12. breiter: Gewichts-Uebergang zur alten Flaeche sanfter (keine Naht im Sprint)
Z_FEST=.93                      # darueber liegen die Rockansaetze fest auf dem Koerper (Gewichte rock* erst ab 0,90-0,98)
UEBER,UNTER,ROCK_ABST=.0008,.0018,.004
RAU_PO=.55; DUNKEL_INNEN=.80
ERLAUBT={'root','hips','spine','chest','thighR','thighL','shinR','shinL'}
stat={}
# ---------------------------------------------------------------- 0. Feld f (Meter, < 0 innen)
# Becken: Winkel um C0 zwischen TH_L und TH_R. Beine: Rueckseite (bis PSI_E von hinten um die Beinachse) oder, wo sich die Oberschenkel beruehren
# (ab Z_M), zum anderen Bein hin (bis PSI_M), damit beide Innenseiten dort ganz neu sind. Welches Bein: Gewichte thigh/shin (sel), sonst Abstand.
# Schritt: zwischen den Beinachsen hinter Y_SCH; vorn im Schritt (ab Z_MID) bleibt der Body.
D_K=.006; Z_M=(.745,.775); W_SCH=.05; Z_SCH=(.78,.93); Z_MID=.82  # D_K 31.12.: L reicht innen bis 6 mm ans andere Bein (sonst alte Hautflaechen am Innenschenkel sichtbar)
A_R,B_R=bk('thighR'),bk('shinR'); A_L,B_L=bk('thighL'),bk('shinL')
def feld(P,sel=None):
    x,y,z=P.T
    th=np.degrees(np.arctan2(x-C0[0],-(y-C0[1])))%360; r=np.maximum(np.hypot(x-C0[0],y-C0[1]),.05)
    g_p=np.maximum(TH_L-th,th-TH_R)*np.pi/180*r
    def achse(A,B):
        t=np.clip((z-A[2])/(B[2]-A[2]),0,1); return A+t[:,None]*(B-A)
    wm=ss((z-Z_M[0])/(Z_M[1]-Z_M[0]))
    def bein(A,B,A2,B2):
        ax=B-A; L2=ax@ax; t=np.clip(((P-A)@ax)/L2,0,1); c=A+t[:,None]*ax; q=P-c; rho=np.linalg.norm(q,axis=1)
        b=np.array([0,1.0,0])-ax*(ax[1]/L2); b/=np.linalg.norm(b)
        psi=np.degrees(np.arccos(np.clip((q@b)/np.maximum(rho,1e-9),-1,1)))
        g_b=(psi-PSI_E)*np.pi/180*np.maximum(rho,.03)
        return g_b,rho
    gR,rR=bein(A_R,B_R,A_L,B_L); gL,rL=bein(A_L,B_L,A_R,B_R)
    # wo sich die Oberschenkel beruehren: jede Seite bis D_K Abstand zum anderen Bein (UltKoerper) neu
    dzuL=np.array([bvUL.find_nearest(Vector(p),.2)[3] or .2 for p in P]); dzuR=np.array([bvUR.find_nearest(Vector(p),.2)[3] or .2 for p in P])
    gR=np.minimum(gR,dzuL-D_K+(1-wm)*1.0); gL=np.minimum(gL,dzuR-D_K+(1-wm)*1.0)
    wR=ss((rL-rR)/.03+.5) if sel is None else np.where(np.isnan(sel),ss((rL-rR)/.03+.5),sel)
    g_t=wR*gR+(1-wR)*gL
    s=ss((z-.84)/.08); g=s*g_p+(1-s)*g_t
    cR=achse(A_R,B_R); cL=achse(A_L,B_L); xm=.5*(cR[:,0]+cL[:,0])
    wz=ss((z-Z_SCH[0])/.03)*ss((Z_SCH[1]-z)/.03)
    g=np.minimum(g,np.maximum(Y_SCH-y,np.abs(x-xm)-W_SCH)+(1-wz)*.2)
    w_mid=ss((.06-np.abs(x))/.03)*ss((.93-z)/.04)*ss((z-Z_MID)/.015)
    g=(1-w_mid)*g+w_mid*np.maximum(g,Y_SCH-y)
    f_top=z-Z_TOP; f_bot=Z_BOT-z
    f=np.maximum.reduce([g,f_top,f_bot]); art=(f_top>=np.maximum(g,f_bot)).astype(int)  # 1 = Taille: L unter der alten Flaeche
    return f,art
def beinwahl(obj):
    # Anteil rechtes Bein je Punkt aus den Gewichten thighR/shinR gegen thighL/shinL, NaN wo kaum Beingewicht
    gi={g.name:g.index for g in obj.vertex_groups}
    R_={gi[n] for n in ('thighR','shinR') if n in gi}; L_={gi[n] for n in ('thighL','shinL') if n in gi}
    s=np.full(len(obj.data.vertices),np.nan)
    for v in obj.data.vertices:
        wr=sum(e.weight for e in v.groups if e.group in R_); wl=sum(e.weight for e in v.groups if e.group in L_)
        if wr+wl>.15: s[v.index]=wr/(wr+wl)
    return s
selU0=beinwahl(uk)
_PU0=np.empty(len(ukm.vertices)*3); ukm.vertices.foreach_get('co',_PU0); _PU0=_PU0.reshape(-1,3)
_FU=[list(p.vertices) for p in ukm.polygons]
def _bein_bvh(rechts):
    fl=[f for f in _FU if _PU0[f,2].mean()<.95 and not np.isnan(selU0[f]).any() and ((selU0[f].mean()>.7) if rechts else (selU0[f].mean()<.3))]
    return BVHTree.FromPolygons([Vector(p) for p in _PU0],fl),len(fl)
(bvUR,nUR),(bvUL,nUL)=_bein_bvh(True),_bein_bvh(False)
print('UR Ult-Beine fuer den Beruehrungsbereich: Flaechen rechts',nUR,'links',nUL)
# ---------------------------------------------------------------- 1. altes Netz Frost
vl=np.load(WORK+'rig.npz')['vl']; nv=len(me.vertices); assert len(vl)==nv
P=np.empty(nv*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
npo=len(me.polygons); nl=len(me.loops)
LS=np.empty(npo,np.int64); LT=np.empty(npo,np.int64); me.polygons.foreach_get('loop_start',LS); me.polygons.foreach_get('loop_total',LT)
LV=np.empty(nl,np.int64); me.loops.foreach_get('vertex_index',LV)
F=[LV[s:s+t] for s,t in zip(LS,LT)]
NLAB=int(vl.max())+1
FLAB=np.array([np.bincount(vl[f],minlength=NLAB).argmax() for f in F]); FC=np.array([P[f].mean(0) for f in F])
FN=np.empty(npo*3); me.polygons.foreach_get('normal',FN); FN=FN.reshape(-1,3)
KOERPER=[K['rumpf'],K['beinR'],K['beinL']]; ROCK=K['rock']
fbody=np.isin(FLAB,KOERPER); frock=FLAB==ROCK
mt=me.materials[0]
def bildpx(pref):
    im=[n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith(pref)][0]
    w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); return a.reshape(h,w,4)[...,:3].copy()
UV=np.empty(nl*2); me.uv_layers[0].data.foreach_get('uv',UV); UV=UV.reshape(-1,2)
def proben(px):  # Mittel 3x3 Pixel je Ecke, dann je Punkt
    h,w=px.shape[:2]; x=(UV[:,0]%1)*w; y=(UV[:,1]%1)*h; acc=np.zeros((nl,3))
    for dx in (-1,0,1):
        for dy in (-1,0,1): acc+=px[np.clip((y+dy).astype(int),0,h-1),np.clip((x+dx).astype(int),0,w-1)]
    V=np.zeros((nv,3)); c=np.zeros(nv); np.add.at(V,LV,acc/9); np.add.at(c,LV,1); return V/np.maximum(c,1)[:,None]
VC=proben(bildpx('Frost_Farbe')); VO=proben(bildpx('Frost_ORM'))
s_=np.clip(VC,0,1)**(1/2.2); Vm=s_.max(1); Sat=(Vm-s_.min(1))/np.maximum(Vm,1e-6); R_,G_,B_=s_.T
haut=(R_>.55)&(R_>G_*1.05)&(G_>B_*.9)&(Sat<.45); silber=(Sat<.2)&(Vm>.6)&~haut; blau=~haut&~silber
# Nachbarn (Punkte) des alten Netzes
E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
def glatt(Wv,maske,n_it):  # Mittel ueber Nachbarn, nur innerhalb maske
    Wv=Wv.copy(); m=maske.astype(float)
    for _ in range(n_it):
        S=np.zeros_like(Wv); c=np.zeros(len(Wv)); Em=E[maske[E[:,0]]&maske[E[:,1]]]
        np.add.at(S,Em[:,0],Wv[Em[:,1]]); np.add.at(S,Em[:,1],Wv[Em[:,0]]); np.add.at(c,Em[:,0],1); np.add.at(c,Em[:,1],1)
        Wv=np.where((c>0)[:,None]&maske[:,None],(Wv+S)/(1+c)[:,None],Wv)
    return Wv
vbody=np.zeros(nv,bool)
for i in np.nonzero(fbody)[0]: vbody[F[i]]=True
VCg=glatt(VC,vbody&blau,8); VOg=glatt(VO,vbody&blau,8)
gn=[g.name for g in fr.vertex_groups]
selA=beinwahl(fr); fA,_=feld(P,selA)
bmK=bmesh.new(); bmK.from_mesh(ukm); bvK=BVHTree.FromBMesh(bmK); bmK.free()
dU=np.full(nv,np.nan)
for i in np.nonzero(vbody&(P[:,2]>.6)&(P[:,2]<1.1))[0]:
    loc,nor,idx,dist=bvK.find_nearest(Vector(P[i]),.10)
    if loc is not None: dU[i]=(Vector(P[i])-loc).dot(nor)
# ---------------------------------------------------------------- 2. Leggings-Flaeche L aus dem UltKoerper
ugn=[g.name for g in uk.vertex_groups]
bmU=bmesh.new(); bmU.from_mesh(ukm); dlU=bmU.verts.layers.deform.verify(); fz=bmU.verts.layers.float.new('f')
bmU.verts.ensure_lookup_table()
PU=np.array([v.co[:] for v in bmU.verts]); fU,_=feld(PU,selU0); fU=np.where(np.abs(fU)<1e-7,1e-7,fU)
ARMG={i for i,n in enumerate(ugn) if n.startswith(('clav','upperarm','forearm','hand','zug','bogen','pfeil'))}
armw=np.array([sum(w for g,w in v[dlU].items() if g in ARMG) for v in bmU.verts])
for v,x in zip(bmU.verts,fU): v[fz]=float(x)
kand=lambda fa: max(v[fz] for v in fa.verts)<.04 and all(.55<v.co.z<1.12 for v in fa.verts) and max(armw[v.index] for v in fa.verts)<.3
bmesh.ops.delete(bmU,geom=[fa for fa in bmU.faces if not kand(fa)],context='FACES')
bmesh.ops.delete(bmU,geom=[v for v in bmU.verts if not v.link_faces],context='VERTS')
kanten=[e for e in bmU.edges if (e.verts[0][fz]<0)!=(e.verts[1][fz]<0)]; neu=set()
for e in kanten:
    a,b=e.verts; fa_,fb_=a[fz],b[fz]; ne_,nvt=bmesh.utils.edge_split(e,a,fa_/(fa_-fb_)); nvt[fz]=0.0; neu.add(nvt)
mehr=0
for fa in list(bmU.faces):
    vs=[v for v in fa.verts if v in neu]
    if len(vs)==2:
        try: bmesh.utils.face_split(fa,vs[0],vs[1])
        except Exception: mehr+=1
    elif len(vs)>2: mehr+=1
bmesh.ops.delete(bmU,geom=[fa for fa in bmU.faces if sum(v[fz] for v in fa.verts)/len(fa.verts)>0],context='FACES')
bmesh.ops.delete(bmU,geom=[v for v in bmU.verts if not v.link_faces],context='VERTS')
bmesh.ops.triangulate(bmU,faces=bmU.faces[:],quad_method='BEAUTY',ngon_method='BEAUTY')
# nur das grosse zusammenhaengende Stueck
bmU.faces.ensure_lookup_table(); seen=set(); stuecke=[]
for f0 in bmU.faces:
    if f0.index in seen: continue
    st=[f0]; seen.add(f0.index); g=[]
    while st:
        fa=st.pop(); g.append(fa)
        for e in fa.edges:
            for f2 in e.link_faces:
                if f2.index not in seen: seen.add(f2.index); st.append(f2)
    stuecke.append(g)
stuecke.sort(key=len,reverse=True)
klein=[fa for g in stuecke[1:] for fa in g]
print('UR L Stuecke',[len(g) for g in stuecke[:6]],'Schnitt: Kanten',len(kanten),'Sonderflaechen',mehr)
bmesh.ops.delete(bmU,geom=klein,context='FACES'); bmesh.ops.delete(bmU,geom=[v for v in bmU.verts if not v.link_faces],context='VERTS')
# einmal verfeinern (UltKoerper hat dort ~8 mm Kanten; so folgt L am Rand der alten Flaeche genauer)
bmesh.ops.subdivide_edges(bmU,edges=bmU.edges[:],cuts=1,use_grid_fill=True)
bmesh.ops.triangulate(bmU,faces=bmU.faces[:],quad_method='BEAUTY',ngon_method='BEAUTY')
for v in bmU.verts:
    if v.is_boundary: v[fz]=0.0
bmU.verts.index_update(); bmU.faces.ensure_lookup_table(); bmU.verts.ensure_lookup_table()
PL=np.array([v.co[:] for v in bmU.verts]); fL=np.array([v[fz] for v in bmU.verts]); TL=np.array([[v.index for v in fa.verts] for fa in bmU.faces])
WU=[{ugn[g]:w for g,w in v[dlU].items() if w>1e-5} for v in bmU.verts]
_,artL=feld(PL); nL=len(PL)
EL=np.unique(np.sort(np.r_[TL[:,[0,1]],TL[:,[1,2]],TL[:,[2,0]]],1),axis=0)
nb=[[] for _ in range(nL)]
for a,b in EL: nb[a].append(b); nb[b].append(a)
deg=np.array([len(x) for x in nb],float)
def lnorm(Pp):
    fn=np.cross(Pp[TL[:,1]]-Pp[TL[:,0]],Pp[TL[:,2]]-Pp[TL[:,0]]); Nn=np.zeros_like(Pp)
    for k in range(3): np.add.at(Nn,TL[:,k],fn)
    return Nn/np.maximum(np.linalg.norm(Nn,axis=1,keepdims=True),1e-12)
def lmittel(X):
    S=np.zeros_like(X); np.add.at(S,EL[:,0],X[EL[:,1]]); np.add.at(S,EL[:,1],X[EL[:,0]]); return S/np.maximum(deg,1)[:,None] if X.ndim>1 else S/np.maximum(deg,1)
def lglatt(X,n_it,maske=None):
    X=X.copy()
    for _ in range(n_it):
        Y=lmittel(X); X=Y if maske is None else np.where(maske if X.ndim==1 else maske[:,None],Y,X)
    return X
# Taubin-Glaettung innen (die linear verfeinerten Punkte liegen sonst auf den alten Facetten), Rand fest
fest_=np.array([v.is_boundary for v in bmU.verts])
for _ in range(4):
    for lam in (.5,-.53):
        D_=lmittel(PL)-PL; PL=PL+lam*D_*(~fest_)[:,None]
NL=lnorm(PL); NLs=NL.copy()
for _ in range(4): NLs=lmittel(NLs); NLs/=np.maximum(np.linalg.norm(NLs,axis=1,keepdims=True),1e-12)
rand=fest_.copy()
print('UR L: Punkte',nL,'Dreiecke',len(TL),'Randpunkte',int(rand.sum()),'davon Taille',int((rand&(artL==1)).sum()),'z',round(float(PL[:,2].min()),3),round(float(PL[:,2].max()),3))
stat['L_punkte_roh']=int(nL)
# ---------------------------------------------------------------- 3. altes Netz: was unter L liegt, faellt weg
def bary(p,a,b,c):
    v0=b-a; v1=c-a; v2=p-a; d00=v0@v0; d01=v0@v1; d11=v1@v1; d20=v2@v0; d21=v2@v1; den=d00*d11-d01*d01
    if abs(den)<1e-20: return np.array([1/3,1/3,1/3])
    v=(d11*d20-d01*d21)/den; w=(d00*d21-d01*d20)/den; return np.array([1-v-w,v,w])
def projektion(Pp,Tt,fv,punkte):
    global dP
    bv=BVHTree.FromPolygons([Vector(p) for p in Pp],Tt.tolist()); fP=np.full(len(punkte),9.0); sP=np.full(len(punkte),9.0); iP=np.full(len(punkte),-1); dP=np.full(len(punkte),9.0)
    for k,p in enumerate(punkte):
        loc,nor,idx,dist=bv.find_nearest(Vector(p),.25)
        if loc is None: continue
        a,b,c=Tt[idx]; w=bary(np.array(loc),Pp[a],Pp[b],Pp[c]); fP[k]=w@fv[[a,b,c]]; sP[k]=(Vector(p)-loc).dot(nor); iP[k]=idx; dP[k]=dist
    return fP,sP,iP
reg=np.nonzero(vbody&(P[:,2]>.55)&(P[:,2]<1.15))[0]
fPr,sPr,_=projektion(PL,TL,fL,P[reg]); fP=np.full(nv,9.0); sP=np.full(nv,9.0); fP[reg]=fPr; sP[reg]=sPr
R=np.zeros(npo,bool)
for i in np.nonzero(fbody)[0]:
    f=F[i]
    if (fP[f]<-MARGE_R).all() and (fA[f]<-MARGE_R).all() and (np.abs(sP[f])<.07).all(): R[i]=True
# Zierstuecke (Silber): nur ganz oder gar nicht
fsil=np.array([silber[f].mean()>.5 for f in F])&fbody
ekante={}
for i in np.nonzero(fsil)[0]:
    f=F[i]
    for k in range(len(f)):
        key=(min(f[k],f[k-1]),max(f[k],f[k-1])); ekante.setdefault(key,[]).append(i)
par={i:i for i in np.nonzero(fsil)[0]}
def fi(a):
    while par[a]!=a: par[a]=par[par[a]]; a=par[a]
    return a
for l in ekante.values():
    for j in l[1:]: par[fi(j)]=fi(l[0])
grp={}
for i in par: grp.setdefault(fi(i),[]).append(i)
zier_weg=zier_bleib=0
for g in grp.values():   # nur zaehlen: Zier-Flaechen werden wie alle anderen behandelt (tief unter L -> weg, der Schnitt liegt unter dem Rand von L)
    a=R[g].mean()
    if a>.5: zier_weg+=1
    else: zier_bleib+=1
print('UR alt: Koerperflaechen',int(fbody.sum()),'fallen weg',int(R.sum()),'Zierstuecke weg/bleiben',zier_weg,zier_bleib,
      '| Abstand alt->L der wegfallenden Punkte mm (5/50/95)',np.round(np.percentile(sP[np.unique(np.concatenate([F[i] for i in np.nonzero(R)[0]]))],[5,50,95])*1000,1).tolist())
stat['alt_weg_flaechen']=int(R.sum())
vweg=np.zeros(nv,bool)
for i in np.nonzero(R)[0]: vweg[F[i]]=True
vbleib=np.zeros(nv,bool)
for i in np.nonzero(fbody&~R)[0]: vbleib[F[i]]=True
vweg&=~vbleib
# ---------------------------------------------------------------- 4. Form von L
# 4a. Rand: auf die verbleibende alte Flaeche (ohne Zier), UEBER mm darueber (Taille: UNTER mm darunter), weicher Uebergang nach innen
basis=[i for i in np.nonzero(fbody&~R&~fsil)[0]]
bvA=BVHTree.FromPolygons([Vector(p) for p in P],[F[i].tolist() for i in basis]); basis=np.array(basis)
zone=np.nonzero(fL>-(MARGE+BLEND))[0]
# verbleibende alte Punkte im Randring geben ihren Abstand zu L (am Projektionspunkt) baryzentrisch an die Ecken weiter
klumpen_rand=vbleib&~silber&(fP>-(MARGE+.012))&(fP<.012)&(np.abs(sP)<.045)&(np.nan_to_num(dU,nan=0)>.010)
ring=np.nonzero(vbleib&~silber&(fP>-(MARGE+.012))&(fP<.012)&(np.abs(sP)<.045)&(fA<.015)&(np.nan_to_num(dU,nan=0)<=.010))[0]
bvL0=BVHTree.FromPolygons([Vector(p) for p in PL],TL.tolist()); acc=np.zeros(nL); wsum=np.zeros(nL); n_seit=0
for i in ring:
    loc,nor,idx,dist=bvL0.find_nearest(Vector(P[i]),.05)
    if loc is None: continue
    tri=TL[idx]; b=bary(np.array(loc),PL[tri[0]],PL[tri[1]],PL[tri[2]]); s=(Vector(P[i])-loc).dot(nor)
    if dist>1.3*abs(s)+.002: n_seit+=1; continue   # seitlich neben L (z. B. Knoten am Schrittpunkt): zaehlt nicht
    acc[tri]+=b*s; wsum[tri]+=b
dA=np.where(wsum>.05,acc/np.maximum(wsum,1e-9),np.nan); ok=~np.isnan(dA)
# Luecken in der Zone von bekannten Nachbarn auffuellen
zm=np.zeros(nL,bool); zm[zone]=True
for _ in range(25):
    if not (zm&~ok).any(): break
    X=np.where(ok,dA,0.0); c=lmittel(ok.astype(float)); S=lmittel(X)
    neu_=zm&~ok&(c>0); dA=np.where(neu_,S/np.maximum(c,1e-9),dA); ok=ok|neu_
# robust: Median ueber Nachbarn (Zier/Kanten), dann glatt
d2=dA.copy()
for k in zone:
    if not ok[k]: continue
    q=[dA[j] for j in nb[k]+[k] if ok[j]]
    for j in nb[k]:
        q+=[dA[i] for i in nb[j] if ok[i]]
    d2[k]=np.median(q)
d3=np.where(ok,d2,0.0); m_=ok.astype(float)
for _ in range(6):
    S=lmittel(d3*m_[:,None] if False else d3*m_); c=lmittel(m_); d3=np.where(ok,np.where(c>0,.5*d3+.5*S/np.maximum(c,1e-9),d3),d3)
wR=ss((fL+MARGE+BLEND)/BLEND)*ok
off=np.clip(np.where(artL==1,d3-UNTER,d3+UEBER),-.012,.012)
gross=rand&ok&(np.abs(dA)>.012)
if gross.any():
    thg=np.degrees(np.arctan2(PL[gross,0]-C0[0],-(PL[gross,1]-C0[1])))%360
    print('UR Rand: grosse Abstaende (> 12 mm) an',int(gross.sum()),'Randpunkten | Winkel-Hist (0..360/30)',np.histogram(thg,bins=12,range=(0,360))[0].tolist(),'| z-Hist (.70..1.0/.03)',np.histogram(PL[gross,2],bins=10,range=(.70,1.0))[0].tolist())
PL=PL+NLs*(wR*off)[:,None]
print('UR Rand: Punkte in der Zone',len(zone),'mit alter Flaeche',int(ok[zone].sum()),'Ringpunkte alt',len(ring),'davon seitlich',n_seit,'(ohne Klumpen > 10 mm:',int(klumpen_rand.sum()),')','| Abstand alt mm am Rand (5/50/95)',np.round(np.percentile(dA[rand&ok],[5,50,95])*1000,1).tolist() if (rand&ok).any() else '-')
stat['rand_abstand_mm']=np.round(np.percentile(dA[rand&ok],[5,50,95])*1000,1).tolist() if (rand&ok).any() else None
# 4b. Pofalte und Falte unter dem Po: Stoff ueberspannt (nur nach aussen glaetten), hoechstens 12 mm
thL=np.degrees(np.arctan2(PL[:,0]-C0[0],-(PL[:,1]-C0[1])))%360
mP=(1-wR)*ss((PL[:,2]-.77)/.03)*ss((Z_FEST-PL[:,2])/.03)*ss((thL-125)/20)*ss((235-thL)/20)
weg_=np.zeros(nL)
for it in range(80):
    if it%10==0: NL=lnorm(PL)
    lap=lmittel(PL)-PL; dn=(lap*NL).sum(1); mv=np.clip(np.maximum(dn,0)*.6*mP,0,np.maximum(.012-weg_,0))
    PL=PL+NL*mv[:,None]; weg_+=mv
print('UR Pofalte ueberspannt: Punkte bewegt',int((weg_>.0005).sum()),'max mm',round(float(weg_.max())*1000,1),'Mittel mm (bewegt)',round(float(weg_[weg_>.0005].mean())*1000,1) if (weg_>.0005).any() else 0)
stat['pofalte_max_mm']=round(float(weg_.max())*1000,1)
# 4d. Kontrolle: alte Punkte, die durch L stechen (unter L, aber aussen) -> L dort nach aussen
NL=lnorm(PL)
for durch in range(3):
    NL=lnorm(PL)
    pr=np.nonzero(vbleib&~silber&(P[:,2]>.6)&(P[:,2]<1.1))[0]
    fq,sq,iq=projektion(PL,TL,fL,P[pr]); bad=(fq<-.001)&(fA[pr]<-.001)&(sq>-UEBER*.4)&(sq<.02)&(iq>=0)&(dP<1.3*np.abs(sq)+.002)
    if durch==0: stat['durchstich_vorher']=int(bad.sum())
    if not bad.any(): print('UR alte Punkte durch L: keine (Durchgang',durch,')'); break
    if durch==2:  # was dann noch sticht und ganz unter L liegt, faellt weg (L deckt die Stelle)
        bp=set(pr[bad].tolist()); fq_all=np.full(nv,9.0); fq_all[pr]=fq; n_w=0
        for i in np.nonzero(fbody&~R)[0]:
            f=F[i]
            if any(int(j) in bp for j in f) and (fq_all[f]<0).all() and (fA[f]<0).all(): R[i]=True; n_w+=1
        print('UR alte Punkte durch L (letzter Durchgang):',int(bad.sum()),'max mm',round(float(sq[bad].max())*1000,2),'-> Flaechen entfernt',n_w); break
    push=np.zeros(nL)
    for k in np.nonzero(bad)[0]:
        for j in TL[iq[k]]: push[j]=max(push[j],min(sq[k]+UEBER,.01))
    for _ in range(3): push=np.maximum(push,.6*lmittel(push))
    PL=PL+NL*push[:,None]
    print('UR alte Punkte durch L (Durchgang',durch,'):',int(bad.sum()),'max mm',round(float(sq[bad].max())*1000,2))
# 4c. Abstand zur Innenseite des Rocks (Ruhelage)
rockF=[F[i].tolist() for i in np.nonzero(frock)[0]]; bvR=BVHTree.FromPolygons([Vector(p) for p in P],rockF)
rockV=np.unique(np.concatenate([F[i] for i in np.nonzero(frock)[0]]))
grk={g.index for g in fr.vertex_groups if g.name.startswith('rock')}
wrock=np.zeros(nv)
for i in rockV: wrock[i]=sum(e.weight for e in me.vertices[int(i)].groups if e.group in grk)
beweg=rockV[(wrock[rockV]>.05)&(P[rockV,2]>.55)&(P[rockV,2]<1.06)]; starr=rockV[(wrock[rockV]<=.05)&(P[rockV,2]>.85)]
fbew=[F[i].tolist() for i in np.nonzero(frock)[0] if wrock[F[i]].max()>.05]; fsta=[F[i].tolist() for i in np.nonzero(frock)[0] if wrock[F[i]].max()<=.05]
bvRb=BVHTree.FromPolygons([Vector(p) for p in P],fbew) if fbew else None; bvRs=BVHTree.FromPolygons([Vector(p) for p in P],fsta) if fsta else None
print('UR Rock: bewegliche Punkte',len(beweg),'feste Ansatzpunkte',len(starr))
bvRa=BVHTree.FromPolygons([Vector(p) for p in P],rockF)
bvAlt=BVHTree.FromPolygons([Vector(p) for p in P],[F[i].tolist() for i in np.nonzero(fbody)[0]])   # alter Koerper (vor dem Entfernen)
def im_alten_koerper(q,tief=.002):
    loc,nor,idx,dist=bvAlt.find_nearest(q,.05)
    return loc is not None and (q-loc).dot(nor)<-tief
beweg=beweg[P[beweg,2]<Z_FEST]
schub_ges=np.zeros(nL); tief_n=0
for durch in range(2):
    NL=lnorm(PL); bvL=BVHTree.FromPolygons([Vector(p) for p in PL],TL.tolist()); pk=[]; pv=[]; innen_n=0; ueber_n=0; fest_n=0; tief_n=0; ueber_p=[]
    for i in beweg:   # bewegliche Bahn knapp ueber/in L: L mindestens ROCK_ABST innerhalb ihrer Innenseite (sonst schneidet sie beim Hochwehen ein)
        loc,nor,idx,dist=bvL.find_nearest(Vector(P[i]),.03)
        if loc is None: continue
        s=(Vector(P[i])-loc).dot(nor)
        if s<-.006: tief_n+=1; continue   # tief im Koerper (Ansatz der Bahn, lag schon im alten Koerper): nicht nachjagen
        if s<ROCK_ABST: pk.append(np.array(loc)); pv.append(ROCK_ABST-s); innen_n+=s<0
    for k in range(nL):
        p=Vector(PL[k]); n=Vector(NL[k])
        if PL[k,2]<Z_FEST and bvRb is not None:
            h=bvRb.ray_cast(p,n,ROCK_ABST)
            if h[0] is not None and h[1].dot(n)<0: pk.append(PL[k].copy()); pv.append(ROCK_ABST-h[3])
        if bvRa.ray_cast(p+n*.0005,n,.03)[0] is None:   # nichts vom Rock ueber L: liegt darunter die sichtbare Aussenseite einer Bahn? -> L darunter
            h=bvRa.ray_cast(p,-n,.02)
            if h[0] is not None and h[1].dot(n)>.2 and not im_alten_koerper(h[0]): pk.append(PL[k].copy()); pv.append(h[3]+.0015); ueber_n+=1; ueber_p.append(PL[k].round(3).tolist())
    if not pk: print('UR Rock-Abstand: frei (Durchgang',durch,')'); break
    pk=np.array(pk); pv=np.array(pv); kd=KDTree(len(pk))
    for j,q in enumerate(pk): kd.insert(q,j)
    kd.balance(); push=np.zeros(nL)
    for k in range(nL):
        for q,j,d in kd.find_range(PL[k],.01): push[k]=max(push[k],pv[j]*float(ss(1-d/.01)))
    push=np.minimum(np.maximum(push,lglatt(push,1)),.008)
    if ueber_p: print('UR   L ueber Bahn-Aussenseite bei',ueber_p[:6])
    PL=PL-NL*push[:,None]; schub_ges+=push
    print('UR Rock-Abstand Durchgang',durch,': Stellen',len(pk),'bewegl. Rockpunkte innerhalb L',innen_n,'(tief',tief_n,') L ueber Bahn-Aussenseite',ueber_n,'max Schub mm',round(float(push.max())*1000,1))
stat['rock_schub_max_mm']=round(float(schub_ges.max())*1000,1); stat['rock_ansatz_tief_punkte']=int(tief_n)
stat['L_punkte']=int(nL); stat['L_dreiecke']=int(len(TL))
# Kontrolle: verbleibende alte Flaechen, die weit ausserhalb des natuerlichen Koerpers (UltKoerper) liegen (Reste des Klumpens)
vb_=np.zeros(nv,bool)
for i in np.nonzero(fbody&~R)[0]: vb_[F[i]]=True
kq=np.nonzero(vb_&(P[:,2]>.62)&(P[:,2]<1.05)&(fA<.02)&~silber)[0]
rest_=kq[np.nan_to_num(dU[kq],nan=-1)>.012]
th_r=np.degrees(np.arctan2(P[rest_,0]-C0[0],-(P[rest_,1]-C0[1])))%360
print('UR Klumpenreste (alt > 12 mm ausserhalb UltKoerper):',len(rest_),'| Winkel-Hist (0..360/30)',np.histogram(th_r,bins=12,range=(0,360))[0].tolist(),'| z-Hist (.62..1.05/.043)',np.histogram(P[rest_,2],bins=10,range=(.62,1.05))[0].tolist())
stat['klumpenreste_punkte']=int(len(rest_))
# ---------------------------------------------------------------- 5. Gewichte
vbleib=np.zeros(nv,bool)
for i in np.nonzero(fbody&~R)[0]: vbleib[F[i]]=True
stat['alt_weg_flaechen']=int(R.sum())
gw_alt=[None]*nv
def altgew(i):
    if gw_alt[i] is None:
        d={gn[e.group]:e.weight for e in me.vertices[i].groups if e.weight>1e-5 and gn[e.group] in ERLAUBT}; s=sum(d.values()) or 1; gw_alt[i]={a:b/s for a,b in d.items()}
    return gw_alt[i]
kA=KDTree(int(vbleib.sum()))
for i in np.nonzero(vbleib)[0]: kA.insert(P[i],int(i))
kA.balance()
GW=[]; wG=wR.copy(); n_fremd=0
# Schritt-Bruecke: bei Frost NICHT umgewichtet (31.12. geprueft: Becken-Unterseite und Schenkelwurzeln der
# gekreuzten Beine lassen sich in Ruhelage nicht sauber trennen; falsche Zuordnung reisst die Schenkel auf).
# Stattdessen greifen hier D_K (L reicht innen weiter), TH-Ueberlappung und der breitere BLEND-Uebergang.
fb=np.zeros(nL)
print('UR Schritt-Bruecke: Punkte Faktor>0',int((fb>0).sum()),'voll',int((fb>=.99).sum()))
def _selw(w):
    r_=w.get('thighR',0)+w.get('shinR',0); l_=w.get('thighL',0)+w.get('shinL',0)
    return r_/(r_+l_) if r_+l_>.15 else np.nan
for k in range(nL):
    w={a:b for a,b in WU[k].items() if a in ERLAUBT}; s=sum(w.values()) or 1; w={a:b/s for a,b in w.items()}
    a=float(wG[k]); sk=_selw(w)
    if a>0:
        nn=[(co,i,d) for co,i,d in kA.find_n(PL[k],8) if np.isnan(sk) or np.isnan(selA[i]) or abs(selA[i]-sk)<.35][:4]; wd={}; ws=0
        if not nn: n_fremd+=1; a=0.0
        for co,i,d in nn:
            q=1/(d+.002); ws+=q
            for g,x in altgew(i).items(): wd[g]=wd.get(g,0)+x*q
        sd=sum(wd.values()) or 1; wd={g:x/sd for g,x in wd.items()}
        w={g:(1-a)*w.get(g,0)+a*wd.get(g,0) for g in set(w)|set(wd)}
    if fb[k]>0:
        pel={g:WU[k].get(g,0.0) for g in ('hips','spine','chest')}; sp_=sum(pel.values())
        pel={g:(x/sp_ if sp_>.05 else 0.0) for g,x in pel.items()}
        if sp_<=.05: pel={'hips':.55,'spine':.45}
        w={g:(1-fb[k])*w.get(g,0)+fb[k]*pel.get(g,0) for g in set(w)|set(pel)}
    gs=sorted(((x,g) for g,x in w.items() if x>1e-4),reverse=True)[:4]; s=sum(x for x,_ in gs) or 1
    GW.append({g:x/s for x,g in gs})
print('UR Gewichte: Randpunkte mit alten Gewichten',int((wG>0).sum()),'ohne passenden alten Nachbarn (anderes Bein)',n_fremd)
# ---------------------------------------------------------------- 6. Farbe, Rauheit, Schattierung von L
# Innenfarbe: Farbverlauf der Struempfe/des alten Stoffs hinten je Hoehe (nur Blau), nach oben fortgesetzt
th_alt=np.degrees(np.arctan2(P[:,0]-C0[0],-(P[:,1]-C0[1])))%360
qm=vbody&blau&(th_alt>125)&(th_alt<240)
ZB=np.arange(.60,1.06,.02); CZ=[]
for z in ZB:
    m=qm&(np.abs(P[:,2]-z)<.02)
    CZ.append(np.median(VC[m],0) if m.sum()>20 else np.full(3,np.nan))
CZ=np.array(CZ)
for c in range(3):
    ok_=~np.isnan(CZ[:,c]); CZ[:,c]=np.interp(ZB,ZB[ok_],CZ[ok_,c])
CZs=CZ.copy()
for _ in range(3): CZs[1:-1]=(CZs[:-2]+2*CZs[1:-1]+CZs[2:])/4
print('UR Farbverlauf (Rohwerte sRGB) z',[round(float(z),2) for z in ZB[::4]],[np.round(c,3).tolist() for c in CZs[::4]])
cin=np.stack([np.interp(PL[:,2],ZB,CZs[:,c]) for c in range(3)],1)
# Randfarbe: weich gemittelte alte Farbe (nur Blau) an der Trefferstelle
kB=KDTree(int((vbleib&blau).sum()))
for i in np.nonzero(vbleib&blau)[0]: kB.insert(P[i],int(i))
kB.balance()
crand=cin.copy(); rrand=np.full(nL,RAU_PO)
for k in np.nonzero(wR>0)[0]:
    nn=kB.find_n(PL[k],6)
    if not nn: continue
    q=np.array([1/(d+.003) for _,_,d in nn]); ii=[i for _,i,_ in nn]
    crand[k]=(VCg[ii]*q[:,None]).sum(0)/q.sum(); rrand[k]=(VOg[ii,1]*q).sum()/q.sum()
wc=ss((fL+MARGE+.05)/.05)
col=wc[:,None]*crand+(1-wc[:,None])*cin; rau=wc*rrand+(1-wc)*RAU_PO
# Umgebungsverdeckung in Ruhe (L + verbleibende alte Koerperflaechen), 32 Richtungen, 12 cm
NL=lnorm(PL)
selL=np.array([_selw(g) for g in GW]); sel_alle=np.r_[selA,selL]
occF=[F[i].tolist() for i in np.nonzero(fbody&~R)[0]]+(TL+nv).tolist()
occS=np.array([np.nanmean(sel_alle[f]) if not np.isnan(sel_alle[f]).all() else .5 for f in occF])
PPo=[Vector(p) for p in np.r_[P,PL]]
occ_alle=BVHTree.FromPolygons(PPo,occF)
occ_ohneL=BVHTree.FromPolygons(PPo,[f for f,s in zip(occF,occS) if s>=.3])   # fuer Punkte am rechten Bein: linkes Bein beschattet nicht
occ_ohneR=BVHTree.FromPolygons(PPo,[f for f,s in zip(occF,occS) if s<=.7])
rng=np.random.default_rng(3); DIRS=rng.normal(size=(32,3)); DIRS/=np.linalg.norm(DIRS,axis=1,keepdims=True)
AO=np.ones(nL)
for k in range(nL):
    n=NL[k]; d=DIRS*np.sign(DIRS@n)[:,None]; d=d+n*.35; d/=np.linalg.norm(d,axis=1,keepdims=True); p=Vector(PL[k]+n*.0015); frei=0
    sk_=selL[k]; occ=occ_alle if np.isnan(sk_) else (occ_ohneL if sk_>.6 else (occ_ohneR if sk_<.4 else occ_alle))
    for dd in d:
        if occ.ray_cast(p,Vector(dd),.12)[0] is None: frei+=1
    AO[k]=frei/len(d)
AO=lglatt(AO,3)
schatten=1-.42*(1-AO)**1.2
col=col*(wc[:,None]*1.0+(1-wc[:,None])*schatten[:,None])
print('UR Umgebungsverdeckung (5/50/95)',np.round(np.percentile(AO,[5,50,95]),3).tolist(),'| Rauheit (5/50/95)',np.round(np.percentile(rau,[5,50,95]),3).tolist())
# ---------------------------------------------------------------- 7. Rock-Innenseite
fr_i=np.nonzero(frock)[0]
rad=FC[fr_i,:2]-C0; rad/=np.maximum(np.linalg.norm(rad,axis=1,keepdims=True),1e-9)
dn=(FN[fr_i,:2]*rad).sum(1); lab=np.where(dn<-.1,-1.0,np.where(dn>.1,1.0,0.0))
pos={int(i):k for k,i in enumerate(fr_i)}; ek={}
for k,i in enumerate(fr_i):
    f=F[i]
    for j in range(len(f)): ek.setdefault((min(f[j],f[j-1]),max(f[j],f[j-1])),[]).append(k)
nbF=[[] for _ in fr_i]
for l in ek.values():
    for a in l:
        for b in l:
            if a!=b: nbF[a].append(b)
for _ in range(6):
    lab=np.array([np.sign(2*lab[k]+sum(lab[j] for j in nbF[k])) for k in range(len(fr_i))])
innen=fr_i[lab<0]; aussen=fr_i[lab>=0]
va=np.zeros(nv,bool)
for i in aussen: va[F[i]]=True
vi=np.zeros(nv,bool)
for i in innen: vi[F[i]]=True
VCa=glatt(VC,va,12)
kO=KDTree(int(va.sum()))
for i in np.nonzero(va)[0]: kO.insert(P[i],int(i))
kO.balance()
colI=np.zeros((nv,3))
for i in np.nonzero(vi)[0]:
    nn=kO.find_n(P[i],8); q=np.array([1/(d+.01) for _,_,d in nn]); ii=[j for _,j,_ in nn]
    colI[i]=(VCa[ii]*q[:,None]).sum(0)/q.sum()*DUNKEL_INNEN
print('UR Rock: Flaechen',len(fr_i),'innen',len(innen),'aussen',len(aussen),'| Innenfarbe (Rohwerte, 5/50/95)',np.round(np.percentile(colI[vi],[5,50,95],axis=0),3).tolist())
stat['rock_innen_flaechen']=int(len(innen))
# ---------------------------------------------------------------- 8. Netz zusammensetzen
def bild_neu(name,size,daten,farbraum):
    img=bpy.data.images.new(name,size,size,alpha=False); img.colorspace_settings.name=farbraum
    px=np.ones((size,size,4),np.float32); px[...,:3]=np.clip(daten,0,1); img.pixels.foreach_set(px.ravel())
    img.filepath_raw=WORK+name+'.png'; img.file_format='PNG'; img.save(); img.pack(); return img
def mat_neu(name,farbe,orm=None,rau_=.75):
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=farbe; nt.links.new(t.outputs['Color'],b.inputs['Base Color'])
    if orm is not None:
        t2=nt.nodes.new('ShaderNodeTexImage'); t2.image=orm; sp_=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(t2.outputs['Color'],sp_.inputs['Color'])
        nt.links.new(sp_.outputs['Green'],b.inputs['Roughness']); nt.links.new(sp_.outputs['Blue'],b.inputs['Metallic'])
    else: b.inputs['Roughness'].default_value=rau_; b.inputs['Metallic'].default_value=0.0
    m.use_backface_culling=mt.use_backface_culling; return m
bm=bmesh.new(); bm.from_mesh(me); dl=bm.verts.layers.deform.verify(); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
li=bm.verts.layers.int.new('lidx'); ai=bm.verts.layers.int.new('aidx')
for v in bm.verts: v[li]=-1; v[ai]=v.index
for i in innen: bm.faces[int(i)].material_index=2
bmesh.ops.delete(bm,geom=[bm.faces[int(i)] for i in np.nonzero(R)[0]],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
for n_ in ERLAUBT:
    if n_ not in fr.vertex_groups: fr.vertex_groups.new(name=n_)
gidx={g.name:g.index for g in fr.vertex_groups}
nvs=[]
for k in range(nL):
    v=bm.verts.new(PL[k]); v[li]=k; v[ai]=-1; nvs.append(v)
    for g,x in GW[k].items(): v[dl][gidx[g]]=x
nf=0
for t in TL:
    try: fa=bm.faces.new([nvs[j] for j in t]); fa.material_index=1; fa.smooth=True; nf+=1
    except ValueError: pass
bm.to_mesh(me); bm.free(); me.update()
mleg_f=None
# UV fuer die neuen Materialien (Smart UV je Material)
bpy.context.view_layer.objects.active=fr
for o in bpy.context.view_layer.objects: o.select_set(o==fr)
bpy.ops.object.mode_set(mode='EDIT'); bme=bmesh.from_edit_mesh(me)
for mi in (1,2):
    for fa in bme.faces: fa.select_set(False)
    for fa in bme.faces:
        if fa.material_index==mi: fa.select_set(True)
    bme.select_flush_mode(); bmesh.update_edit_mesh(me)
    bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.004,area_weight=0.0,correct_aspect=True,scale_to_bounds=False)
bpy.ops.object.mode_set(mode='OBJECT')
# Bilder rastern (Farbe/Rauheit je Punkt, baryzentrisch je Dreieck), Raender 10 px aufgefuellt
def rastern(tri_uv,tri_w,size):
    C=tri_w.shape[2]; img=np.zeros((size,size,C),np.float32); hit=np.zeros((size,size),bool); U=tri_uv*size-.5
    for t in range(len(U)):
        (x0,y0),(x1,y1),(x2,y2)=U[t]
        xa=max(int(np.floor(min(x0,x1,x2))),0); xb=min(int(np.ceil(max(x0,x1,x2))),size-1); ya=max(int(np.floor(min(y0,y1,y2))),0); yb=min(int(np.ceil(max(y0,y1,y2))),size-1)
        if xb<xa or yb<ya: continue
        gx,gy=np.meshgrid(np.arange(xa,xb+1),np.arange(ya,yb+1)); den=(y1-y2)*(x0-x2)+(x2-x1)*(y0-y2)
        if abs(den)<1e-12: continue
        l0=((y1-y2)*(gx-x2)+(x2-x1)*(gy-y2))/den; l1=((y2-y0)*(gx-x2)+(x0-x2)*(gy-y2))/den; l2=1-l0-l1
        m=(l0>-.02)&(l1>-.02)&(l2>-.02)
        if not m.any(): continue
        img[gy[m],gx[m]]=l0[m,None]*tri_w[t,0]+l1[m,None]*tri_w[t,1]+l2[m,None]*tri_w[t,2]; hit[gy[m],gx[m]]=True
    for _ in range(10):
        S=np.zeros_like(img); c=np.zeros((size,size))
        for ax_ in (0,1):
            for sg in (-1,1):
                hs=np.roll(hit,sg,ax_); S+=np.roll(img,sg,ax_)*hs[...,None]; c+=hs
        neu_=(~hit)&(c>0); img[neu_]=S[neu_]/c[neu_,None]; hit|=neu_
    return img
n2=len(me.loops); UV2=np.empty(n2*2); me.uv_layers[0].data.foreach_get('uv',UV2); UV2=UV2.reshape(-1,2)
LV2=np.empty(n2,np.int64); me.loops.foreach_get('vertex_index',LV2)
LI=np.empty(len(me.vertices),np.int64); me.attributes['lidx'].data.foreach_get('value',LI)
AI=np.empty(len(me.vertices),np.int64); me.attributes['aidx'].data.foreach_get('value',AI)
def dreiecke(mi):
    tu=[];tv=[]
    for p in me.polygons:
        if p.material_index!=mi: continue
        ls=list(range(p.loop_start,p.loop_start+p.loop_total))
        for j in range(1,len(ls)-1):
            q=[ls[0],ls[j],ls[j+1]]; tu.append(UV2[q]); tv.append(LV2[q])
    return np.array(tu),np.array(tv)
tuL,tvL=dreiecke(1); attL=np.c_[col,rau][LI[tvL]]
imgL=rastern(tuL,attL,1024)
im_lf=bild_neu('unterrock_leggings_farbe',1024,imgL[...,:3],'sRGB')
orm=np.zeros((1024,1024,3)); orm[...,0]=1.0; orm[...,1]=imgL[...,3]; orm[...,2]=0.0
im_lo=bild_neu('unterrock_leggings_orm',1024,orm,'Non-Color')
tuI,tvI=dreiecke(2); attI=colI[AI[tvI]]
imgI=rastern(tuI,attI,1024); im_ri=bild_neu('unterrock_rock_innen',1024,imgI,'sRGB')
m_leg=mat_neu('Frost_Leggings',im_lf,im_lo); m_inn=mat_neu('Frost_RockInnen',im_ri,None,.78)
me.materials.append(m_leg); me.materials.append(m_inn)
for a in ('lidx','aidx'):
    if a in me.attributes: me.attributes.remove(me.attributes[a])
me.update()
mi_=np.empty(len(me.polygons),np.int64); me.polygons.foreach_get('material_index',mi_)
print('UR Netz Frost: Punkte',len(me.vertices),'Flaechen',len(me.polygons),'je Material',np.bincount(mi_,minlength=3).tolist(),'Materialien',[m.name for m in me.materials])
stat.update(frost_punkte=len(me.vertices),frost_flaechen=len(me.polygons),flaechen_je_material=np.bincount(mi_,minlength=3).tolist(),
            parameter=dict(TH_L=TH_L,TH_R=TH_R,PSI_E=PSI_E,Z_TOP=Z_TOP,Z_BOT=Z_BOT,Y_SCH=Y_SCH,MARGE=MARGE,BLEND=BLEND,UEBER=UEBER,UNTER=UNTER,ROCK_ABST=ROCK_ABST,RAU_PO=RAU_PO,DUNKEL_INNEN=DUNKEL_INNEN))
# ---------------------------------------------------------------- 9. Anzug-Kanten (31.12.): Silber-Dornen an den Strumpfoberkanten und
# Metall-Platten/-Streifen an den Aussenschenkeln und unter der Body-V-Spitze entfernen.
# Befund: die Dornen/Platten sind erhabene Geometrie (Zweige/Platten mit Spitzen ueber der Strumpfkante, in
# die Haut hinein) mit Metall-Textur (ORM-B ~0,6); der graue Streifen unter der V-Spitze sind Metall-Flaechen
# im Schritt. Vorgehen nur in diesen Bereichen (Strumpfband rundum + V vorn), Rest des Modells unveraendert:
# - Dornen-Flaechen (Silber/Metall) werden per Flutung begrenzt ausgeweitet (Nachbarn mit sat<0,18
#   ohne Haut, bis 6 Ringe), ihre Punkte harmonisch eingeplattet (nur Komponenten mit festem Rand, max 30 mm):
#   Spitzen/Platten schmelzen zur Bein-/Beckenoberflaeche ein, der Schlitz an der Platte schliesst sich.
# - Atlas-Texel (Frost_Farbe + Frost_ORM) auf TEXELEBENE neu bemalen: jeder Texel bekommt die Farbe der
#   naechsten Nicht-Dornen-Flaeche (3D) - die Haut/Blau-Grenze schneidet als glatte Linie durch die Flaechen
#   (Voronoi-Kante auf Texel-Ebene statt Zacken je Flaeche).
# - Schwarzer Hintergrund des Leggings-Atlas (ungefuellte Texel = glanzende Flecken an kleinen UV-Inseln) wird
#   aus den Inselraendern aufgefuellt.
nF=len(me.vertices); Pf=np.empty(nF*3); me.vertices.foreach_get('co',Pf); Pf=Pf.reshape(-1,3)
nfF=len(me.polygons); miF=np.empty(nfF,np.int64); me.polygons.foreach_get('material_index',miF)
fcF=np.empty(nfF*3); me.polygons.foreach_get('center',fcF); fcF=fcF.reshape(-1,3)
lsF=np.empty(nfF,np.int64); me.polygons.foreach_get('loop_start',lsF); ltF=np.empty(nfF,np.int64); me.polygons.foreach_get('loop_total',ltF)
FPf=[np.array(p.vertices) for p in me.polygons]
gnF=[g.name for g in fr.vertex_groups]; WF=np.zeros((nF,len(gnF)),np.float32)
for v in me.vertices:
    for e in v.groups: WF[v.index,e.group]=e.weight
def _fmF(namen):
    idx=[gnF.index(x) for x in namen if x in gnF]; wv=WF[:,idx].sum(1) if idx else np.zeros(nF)
    return np.array([wv[f].mean() if len(f) else 0.0 for f in FPf])
w_beinF=np.maximum(_fmF(['thighR']),_fmF(['thighL'])); w_hipsF=_fmF(['hips'])
CI_F=bildpx('Frost_Farbe'); ORM_F=bildpx('Frost_ORM'); hF,wF=CI_F.shape[:2]
fuvF=np.add.reduceat(UV2,lsF)/ltF[:,None]
fcolF=CI_F[np.clip((fuvF[:,1]*hF).astype(int),0,hF-1),np.clip((fuvF[:,0]*wF).astype(int),0,wF-1)]
formF=ORM_F[np.clip((fuvF[:,1]*hF).astype(int),0,hF-1),np.clip((fuvF[:,0]*wF).astype(int),0,wF-1)]
_sF=np.clip(fcolF,0,1)**(1/2.2); _VmF=_sF.max(1); _SatF=(_VmF-_sF.min(1))/np.maximum(_VmF,1e-6)
hautF=(_sF[:,0]>.55)&(_sF[:,0]>_sF[:,1]*1.05)&(_sF[:,1]>_sF[:,2]*.9)&(_SatF<.45)
silbF=(_SatF<.22)&(_VmF>.45)&~hautF
seed=((miF==0)&(w_beinF>.45)&(fcF[:,2]>.66)&(fcF[:,2]<.94)&(silbF|(formF[:,2]>.35)))
seed |= ((miF==0)&(np.abs(fcF[:,0])<.095)&(fcF[:,1]<-.07)&(fcF[:,2]>.76)&(fcF[:,2]<.99)&(formF[:,2]>.4)&(_SatF<.4)&((w_beinF>.25)|(w_hipsF>.25)))
_inband=((miF==0)&(w_beinF>.35)&(fcF[:,2]>.64)&(fcF[:,2]<.96))|((miF==0)&(np.abs(fcF[:,0])<.11)&(fcF[:,1]<-.05)&(fcF[:,2]>.74)&(fcF[:,2]<1.0)&((w_beinF>.2)|(w_hipsF>.2)))
_kand=_inband&(_SatF<.18)&~hautF
thorn=seed.copy()
for _it in range(6):
    _vz=np.zeros(nF,bool)
    for i in np.nonzero(thorn)[0]: _vz[FPf[i]]=True
    _neu=np.array([_vz[f].any() for f in FPf])&_kand&~thorn
    if not _neu.any(): break
    thorn|=_neu
print('AZ3 Dornen-Flaechen Samen',int(seed.sum()),'mit Flutung gesamt',int(thorn.sum()))
cntA=np.bincount(LV2,minlength=nF).astype(float); cntT=np.zeros(nF)
for i in np.nonzero(thorn)[0]: cntT[FPf[i]]+=1
frei=(cntT>0)&(cntT*2>=cntA)
evF=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',evF); evF=evF.reshape(-1,2)
_adj={}
for a_,b_ in evF[(frei[evF[:,0]]|frei[evF[:,1]])]:
    if frei[a_]: _adj.setdefault(int(a_),[]).append(int(b_))
    if frei[b_]: _adj.setdefault(int(b_),[]).append(int(a_))
_seen=np.zeros(nF,bool); _keep=np.zeros(nF,bool)
for v0 in np.nonzero(frei)[0]:
    if _seen[v0]: continue
    st=[int(v0)]; _seen[v0]=True; comp=[]; hatrand=False
    while st:
        k=st.pop(); comp.append(k)
        for nb_ in _adj.get(k,[]):
            if not frei[nb_]: hatrand=True
            elif not _seen[nb_]: _seen[nb_]=True; st.append(nb_)
    if hatrand: _keep[comp]=True
frei=_keep; _Pold=Pf.copy()
print('AZ3 freie Punkte (mit Rand)',int(frei.sum()))
if frei.any():
    _em=frei[evF[:,0]]|frei[evF[:,1]]; eaF,ebF=evF[_em,0],evF[_em,1]
    for _it in range(80):
        S=np.zeros_like(Pf); C=np.zeros(nF)
        np.add.at(S,eaF,Pf[ebF]); np.add.at(S,ebF,Pf[eaF]); np.add.at(C,eaF,1); np.add.at(C,ebF,1)
        _m=frei&(C>0); Pf[_m]=S[_m]/C[_m,None]
    _D=Pf-_Pold; _mag=np.linalg.norm(_D,axis=1); _sk=np.where(_mag>.03,.03/np.maximum(_mag,1e-9),1.0); Pf=_Pold+_D*_sk[:,None]
    me.vertices.foreach_set('co',Pf.ravel())
    try:
        if me.has_custom_normals: me.free_normals_split()
    except Exception as e: print('AZ3 Normale:',e)
    me.update()
    print('AZ3 eingeplattet: Versatz mm max %.1f median(frei) %.1f'%(float(_mag[frei].max()*1000),float(np.median(_mag[frei]))*1000))
fcF2=np.empty(nfF*3); me.polygons.foreach_get('center',fcF2); fcF2=fcF2.reshape(-1,3)
_src=np.nonzero((miF==0)&~thorn)[0]
kdAZ=KDTree(len(_src))
for j,i in enumerate(_src): kdAZ.insert(fcF2[i],j)
kdAZ.balance()
def _px(im):
    a=np.empty(im.size[0]*im.size[1]*4,np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1],im.size[0],4)
_nF=[nd.image for nd in me.materials[0].node_tree.nodes if nd.type=='TEX_IMAGE' and nd.image and nd.image.name.startswith('Frost_Farbe')][0]
_nO=[nd.image for nd in me.materials[0].node_tree.nodes if nd.type=='TEX_IMAGE' and nd.image and nd.image.name.startswith('Frost_ORM')][0]
PXF=_px(_nF); PXO=_px(_nO); _npaint=0
for i in np.nonzero(thorn)[0]:
    loops=list(range(int(lsF[i]),int(lsF[i]+ltF[i]))); puv=UV2[loops]; pv=Pf[FPf[i]]
    for a_ in range(1,len(puv)-1):
        tri=puv[[0,a_,a_+1]]; U=tri*np.array([wF,hF])-.5; V3=pv[[0,a_,a_+1]]
        xa=max(int(np.floor(U[:,0].min())),0); xb=min(int(np.ceil(U[:,0].max())),wF-1); ya=max(int(np.floor(U[:,1].min())),0); yb=min(int(np.ceil(U[:,1].max())),hF-1)
        if xb<xa or yb<ya: continue
        gx,gy=np.meshgrid(np.arange(xa,xb+1),np.arange(ya,yb+1)); den=(U[1,1]-U[2,1])*(U[0,0]-U[2,0])+(U[2,0]-U[1,0])*(U[0,1]-U[2,1])
        if abs(den)<1e-12: continue
        l0=((U[1,1]-U[2,1])*(gx-U[2,0])+(U[2,0]-U[1,0])*(gy-U[2,1]))/den; l1=((U[2,1]-U[0,1])*(gx-U[2,0])+(U[0,0]-U[2,0])*(gy-U[2,1]))/den; l2=1-l0-l1
        mm=(l0>=0)&(l1>=0)&(l2>=0)
        if not mm.any(): continue
        P3=(l0[...,None]*V3[0]+l1[...,None]*V3[1]+l2[...,None]*V3[2]).reshape(-1,3)
        xs=gx[mm]; ys=gy[mm]; pts=P3[mm.ravel()]
        co,jf,ddf=kdAZ.find(fcF2[i]); cf_=fcolF[_src[jf]]; of_=formF[_src[jf]]
        for k in range(len(pts)):
            co,jj,dd=kdAZ.find(pts[k])
            if dd>.035: jj=jf
            cc_,oo_=fcolF[_src[jj]],formF[_src[jj]]
            PXF[ys[k],xs[k],:3]=cc_; PXF[ys[k],xs[k],3]=1.0; PXO[ys[k],xs[k],:3]=oo_; PXO[ys[k],xs[k],3]=1.0
        _npaint+=len(pts)
_nF.pixels.foreach_set(PXF.ravel()); _nF.update(); _nO.pixels.foreach_set(PXO.ravel()); _nO.update()
for _im in (_nF,_nO):
    try: _im.pack()
    except Exception: pass
print('AZ3 Atlas bemalt: Texel',_npaint,'Flaechen',int(thorn.sum()))
def _fuell(im,basis):
    A=_px(im); mask=(np.max(A[...,:3],axis=2)>.01) if basis=='farbe' else (A[...,1]>.01)
    B=A.copy()
    for _ in range(48):
        S=np.zeros_like(B); C=np.zeros(mask.shape)
        for ax_ in (0,1):
            for sg in (-1,1):
                ms=np.roll(mask,sg,ax_); S+=np.roll(B,sg,ax_)*ms[...,None]; C+=ms
        neu=(~mask)&(C>0)
        if not neu.any(): break
        B[neu]=S[neu]/C[neu,None]; mask|=neu
    im.pixels.foreach_set(B.ravel()); im.update()
    try: im.pack()
    except Exception: pass
    return int((~mask).sum())
_r1=_fuell(im_lf,'farbe'); _r2=_fuell(im_lo,'orm')
print('AZ3 Leggings-Atlas aufgefuellt, Rest schwarz farbe/orm',_r1,_r2)
stat['anzug']={'dornen_samen':int(seed.sum()),'dornen_gesamt':int(thorn.sum()),'freie_punkte':int(frei.sum()),'texel':int(_npaint),'leggings_rest_schwarz':int(_r1+_r2)}
json.dump(stat,open(WORK+'unterrock.json.neu','w'),indent=1); os.replace(WORK+'unterrock.json.neu',WORK+'unterrock.json')
bpy.ops.wm.save_as_mainfile(filepath=WORK+'frost_unterrock.blend',compress=True); print('UR gespeichert')
