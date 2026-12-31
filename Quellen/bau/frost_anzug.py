# Frostschuetzin: Anzug-Kanten geometrisch (31.12. v2, ersetzt die Texel-Bemalung aus a7bb084). Kette: ... -> frost_unterrock.py -> hier -> frost_export.py.
# Aufruf: blender -b -Y --factory-startup --python frost_anzug.py -- <work/frost>
# Liest work/frost/frost_unterrock.blend, schreibt work/frost/frost_anzug.blend und anzug.json.
# Befund: Strumpfoberkanten und Body-V waren nur durch die Textur begrenzt (Haut/Blau-Grenze im 2048er-Atlas, dazu erhabene
# Silber-Dornen mit Metall-ORM und eine fleckige V-Spitze). Jede Texel- oder Flaechen-Klassifikation folgt dieser ausgefransten
# Grenze -> Zacken, Inseln, Fransen.
# Vorgehen (nur Hauptnetz Frost, Material 0; Leggings/Po aus frost_unterrock.py bleiben unangetastet):
# 1. Strumpf-Ring je Bein: Kantenpunkte per Strahl um die Beinachse (erste Haut ueber dem Strumpf, Zier ignoriert), robuste
#    Ausgleichsebene. Body-V: Kantenpunkte per Strahl von vorn, zwei Ebenen durch die Spitze T.
# 2. Silber-Dornen nahe den Kanten harmonisch eingeplattet (Spitzen schmelzen zur Bein-/Beckenflaeche ein).
# 3. Netz an den Ebenen geschnitten (bisect): Strumpfkante d=0 und Buendchen-Unterkante d=-BUND, V-Kante und Saum-Innenkante.
#    Alle Farbgrenzen liegen damit exakt auf glatten Schnittlinien.
# 4. Zonen je Flaeche nach Lage zu den Ebenen: Haut (ueber dem Ring, ausserhalb V), Strumpf (unter dem Buendchen), Anzug (im V),
#    Buendchen/Saum (eigene einfarbige Materialien, dunkler, Metall 0). Haut/Strumpf/Anzug behalten den Atlas; dort werden nur die
#    Texel ersetzt, die nicht zur Zone passen (Diffusion aus passenden Texeln derselben Zone; ORM-Metall 0; Normalen ebenso).
#    Buendchen/Saum liegen zwischen den Zonen, ihre Texel werden der naeheren Zone zugeschlagen -> keine Farbzacken an den Kanten.
import bpy, bmesh, sys, os, math, json, functools, numpy as np
print=functools.partial(print,flush=True)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0].rstrip('/')+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'frost_unterrock.blend')
ao=bpy.data.objects['Skelett']; fr=bpy.data.objects['Frost']; me=fr.data
BUND=.007        # Breite Strumpf-Buendchen (m)
SAUM=.004        # Breite V-Saum
STRUMPF_TIEF=.16 # so weit unter der Kante wird der Strumpf-Atlas bereinigt
HAUT_HOCH=.14    # so weit ueber der Kante wird der Haut-Atlas bereinigt (nur vorn)
HAUT_PHI=70.0    # 'vorn' um die Beinachse (Grad)
V_ZMAX=1.06
AUFLAGE_TIEF=.035 # so tief darf die Koerperflaeche unter einer Auflage liegen
V_RAU=.55      # Rauheit an der V-Spitze (kein Lackglanz)
RING_LUFT=.004  # Abstand des Schnitts unter der tiefsten alten Kante
RING_AZ={'R':(-90,90),'L':(-100,76)}
stat={}
mt=me.materials[0]
def bild(pref): return [n.image for n in mt.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith(pref)][0]
def px(im):
    w,h=im.size; a=np.empty(w*h*4,np.float32); im.pixels.foreach_get(a); return a.reshape(h,w,4)
imC,imO,imN=bild('Frost_Farbe'),bild('Frost_ORM'),bild('Frost_Normal')
PC,PO,PN=px(imC),px(imO),px(imN); H,W=PC.shape[:2]
# ---- 0. Leggings-Atlas: schwarzen Hintergrund aus den Inselraendern auffuellen (wie a7bb084)
def fuell(im,basis):
    A=px(im); mask=(np.max(A[...,:3],axis=2)>.01) if basis=='farbe' else (A[...,1]>.01); B=A.copy()
    for _ in range(48):
        S=np.zeros_like(B); C=np.zeros(mask.shape)
        for ax_ in (0,1):
            for sg in (-1,1):
                ms=np.roll(mask,sg,ax_); S+=np.roll(B,sg,ax_)*ms[...,None]; C+=ms
        neu=(~mask)&(C>0)
        if not neu.any(): break
        B[neu]=S[neu]/C[neu,None]; mask|=neu
    im.pixels.foreach_set(B.ravel()); im.update(); im.pack(); return int((~mask).sum())
stat['leggings_rest_schwarz']=[fuell(bpy.data.images['unterrock_leggings_farbe'],'farbe'),fuell(bpy.data.images['unterrock_leggings_orm'],'orm')]
# ---- Netzdaten
def netz():
    nv=len(me.vertices); P=np.empty(nv*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    nf=len(me.polygons); mi=np.empty(nf,np.int64); me.polygons.foreach_get('material_index',mi)
    fc=np.empty(nf*3); me.polygons.foreach_get('center',fc); fc=fc.reshape(-1,3)
    ls=np.empty(nf,np.int64); me.polygons.foreach_get('loop_start',ls); lt=np.empty(nf,np.int64); me.polygons.foreach_get('loop_total',lt)
    nl=len(me.loops); UV=np.empty(nl*2); me.uv_layers[0].data.foreach_get('uv',UV); UV=UV.reshape(-1,2)
    LV=np.empty(nl,np.int64); me.loops.foreach_get('vertex_index',LV)
    return P,mi,fc,ls,lt,UV,LV
gn=[g.name for g in fr.vertex_groups]
def gewichte():
    nv=len(me.vertices); WG={n:np.zeros(nv) for n in ('thighR','thighL','shinR','shinL','hips')}
    for v in me.vertices:
        for e in v.groups:
            n=gn[e.group]
            if n in WG: WG[n][v.index]=e.weight
    return WG
P,mi,fc,ls,lt,UV,LV=netz(); WG=gewichte()
def fmittel(x): return np.add.reduceat(x[LV],ls)/lt
wR=fmittel(WG['thighR']+WG['shinR']); wL=fmittel(WG['thighL']+WG['shinL']); wH=fmittel(WG['hips'])
fuv=np.add.reduceat(UV,ls)/lt[:,None]
def probe(img,uv): return img[np.clip((uv[:,1]*H).astype(int),0,H-1),np.clip((uv[:,0]*W).astype(int),0,W-1)]
def klassen(c,o):
    r,g,b=c[...,0],c[...,1],c[...,2]; vm=np.max(c[...,:3],-1); sat=(vm-np.min(c[...,:3],-1))/np.maximum(vm,1e-6)
    haut=(r>.45)&(r>g*1.05)&(g>b*.88)&(sat<.5)&(o[...,2]<.3)
    silber=(sat<.25)&(vm>.40)&~haut
    blau=(b>r*1.15)&(vm<.70)&(o[...,2]<.3)&~silber&~haut
    dunkel=(vm<.30)&(o[...,2]<.3)&~haut
    return haut,silber,blau,dunkel,o[...,2]>.3
fC=probe(PC,fuv); fO=probe(PO,fuv)
hautF,silbF,blauF,dunkF,metF=klassen(fC,fO)
bk=lambda n: np.array(ao.data.bones[n].head_local)
ACHSE={'R':(bk('thighR'),bk('shinR')),'L':(bk('thighL'),bk('shinL'))}
def achs_basis(s):
    a,b=ACHSE[s]; q=b-a; ax=q/np.linalg.norm(q)
    fr_=np.array([0,-1.,0]); fr_=fr_-ax*(fr_@ax); fr_/=np.linalg.norm(fr_); si=np.cross(ax,fr_); return a,q,ax,fr_,si
def achs_lage(Q,s):
    a,q,ax,fr_,si=achs_basis(s); t=((Q-a)@q)/(q@q); c=a+np.clip(t,0,1)[:,None]*q; v=Q-c
    return t,np.degrees(np.arctan2(v@si,v@fr_)),np.linalg.norm(v,axis=1)
def bvh_faces(maske):
    idx=np.nonzero(maske)[0]; return BVHTree.FromPolygons([Vector(p) for p in P],[list(me.polygons[int(i)].vertices) for i in idx]),idx
def uv_an(f,p):
    poly=me.polygons[int(f)]; lo=list(range(poly.loop_start,poly.loop_start+poly.loop_total)); vv=P[LV[lo]]; best=None
    for k in range(1,len(lo)-1):
        a,b,c=vv[0],vv[k],vv[k+1]; v0=b-a; v1=c-a; v2=p-a; d00=v0@v0; d01=v0@v1; d11=v1@v1; d20=v2@v0; d21=v2@v1; den=d00*d11-d01*d01
        if abs(den)<1e-20: continue
        y=(d11*d20-d01*d21)/den; z=(d00*d21-d01*d20)/den; x=1-y-z; e=-min(x,y,z)
        if best is None or e<best[0]: best=(e,x*UV[lo[0]]+y*UV[lo[k]]+z*UV[lo[k+1]])
    return best[1]
def strahl_klasse(bv,idx,o,d):
    h=bv.ray_cast(Vector(o),Vector(d),.6)
    if h[0] is None: return None,None
    p=np.array(h[0]); uv=uv_an(idx[h[2]],p)[None]; hk,sk,bk_,dk,mk=klassen(probe(PC,uv),probe(PO,uv))
    return ('haut' if hk[0] else ('stoff' if (bk_[0] or dk[0]) else 'zier')),p
def ebene_robust(Q,ref):
    keep=np.ones(len(Q),bool)
    for it in range(6):
        cen=Q[keep].mean(0); _,_,Vt=np.linalg.svd(Q[keep]-cen); n=Vt[2]
        if n@ref<0: n=-n
        res=(Q-cen)@n; sd=np.sqrt(np.mean(res[keep]**2)); keep=np.abs(res)<max(.006,2.0*sd)
    return cen,n,res,keep
# ---- 1a. Ring-Ebenen
RING={}
for s,wv,wo in (('R',wR,wL),('L',wL,wR)):
    a,q,ax,fr_,si=achs_basis(s)
    bv,idx=bvh_faces((mi==0)&((wv+wH)>.5)&(wo<.3)&(fc[:,2]>.6)&(fc[:,2]<1.05))
    pts=[]
    for az in range(RING_AZ[s][0],RING_AZ[s][1]+1,6):
        d=math.cos(math.radians(az))*fr_+math.sin(math.radians(az))*si; seq=[]
        for t in np.arange(.40,-.06,-.003):
            k,p=strahl_klasse(bv,idx,a+t*q+d*.35,-d); seq.append((t,k,p))
        ns=0; edge=None
        for j in range(len(seq)-1):
            if seq[j][1]=='stoff': ns+=1
            if ns>=4 and seq[j][1]=='haut' and seq[j+1][1]=='haut':
                jj=j-1
                while jj>0 and seq[jj][2] is None: jj-=1
                if seq[jj][2] is not None and seq[j][2] is not None: edge=(.5*(seq[jj][0]+seq[j][0]),.5*(seq[jj][2]+seq[j][2]))
                break
        if edge: pts.append((az,edge[0],edge[1]))
    Q=np.array([p_[2] for p_ in pts]); cen,n,res,keep=ebene_robust(Q,-ax)
    # Ebene so weit nach unten, dass sie unter (fast) allen Kantenpunkten liegt: der rohe Rand der aufgelegten Strumpfschicht
    # liegt dann ueberall ueber dem Schnitt und wird zu Haut bzw. entfernt
    ab=float(np.percentile(res,4))-RING_LUFT; cen=cen+n*ab
    print('AZ Ring',s,'nach unten verschoben mm %.1f'%(ab*1000))
    RING[s]=(cen,n)
    print('AZ Ring',s,'Kantenpunkte',len(pts),'genutzt',int(keep.sum()),'az/t',[(p_[0],round(float(p_[1]),3)) for p_ in pts],
          '\n   Ebene c',np.round(cen,3).tolist(),'n',np.round(n,3).tolist(),'Winkel zur Achse %.1f'%math.degrees(math.acos(min(1,abs(n@-ax)))),'Rest mm (genutzt)',np.round(res[keep]*1000,1).tolist())
    stat['ring_'+s]=dict(c=np.round(cen,4).tolist(),n=np.round(n,4).tolist(),punkte=len(pts),genutzt=int(keep.sum()))
# ---- 1b. V-Ebenen
bvV,idxV=bvh_faces((mi==0)&((wR+wL+wH)>.5)&(fc[:,2]>.8)&(fc[:,2]<1.1)&(fc[:,1]<0))
VP={'R':[],'L':[]}
for z0 in np.arange(.865,V_ZMAX,.005):
    for s,sg in (('R',-1),('L',1)):
        seq=[]
        for x0 in np.arange(.012,.20,.002):
            x=.008+sg*(x0-.008) if False else .01+sg*x0
            k,p=strahl_klasse(bvV,idxV,np.array([x,-.6,z0]),np.array([0,1.,0])); seq.append((x,k,p))
        ns=0
        for j in range(len(seq)-1):
            if seq[j][1]=='stoff': ns+=1
            if ns>=2 and seq[j][1]=='haut' and seq[j+1][1]=='haut':
                jj=j-1
                while jj>0 and seq[jj][2] is None: jj-=1
                if seq[jj][2] is not None: VP[s].append(.5*(seq[jj][2]+seq[j][2]))
                break
lin={}
for s in 'RL':
    Q=np.array(VP[s]); sel=(Q[:,2]<.97)
    A2=np.c_[Q[sel,2],np.ones(sel.sum())]; co=np.linalg.lstsq(A2,Q[sel,0],rcond=None)[0]
    r_=A2@co-Q[sel,0]; k_=np.abs(r_)<max(.004,2*np.std(r_)); co=np.linalg.lstsq(A2[k_],Q[sel,0][k_],rcond=None)[0]; lin[s]=co
    print('AZ V-Kante',s,'Punkte',len(Q),'x=%.3f*z%+.3f'%tuple(co),'xz',[(round(float(p_[0]),3),round(float(p_[2]),3)) for p_ in Q[::3]])
zT=(lin['L'][1]-lin['R'][1])/(lin['R'][0]-lin['L'][0]); xT=lin['R'][0]*zT+lin['R'][1]
h_=bvV.ray_cast(Vector((xT,-.6,zT)),Vector((0,1,0)),1.0); T=np.array(h_[0])
VPL={}
for s in 'RL':
    Q=np.array(VP[s])-T; w_=np.ones(len(Q),bool)
    for it in range(4):
        _,_,Vt=np.linalg.svd(Q[w_]); n=Vt[2]; r_=Q@n; w_=np.abs(r_)<max(.004,2*np.sqrt(np.mean(r_[w_]**2)))
    out=np.array([-1.,0,0]) if s=='R' else np.array([1.,0,0])
    if n@out<0: n=-n   # n zeigt nach aussen (Haut)
    VPL[s]=(T.copy(),n); print('AZ V-Ebene',s,'n',np.round(n,3).tolist(),'Rest mm',np.round(r_[w_]*1000,1).tolist()[:40])
    stat['v_'+s]=np.round(n,4).tolist()
stat['v_spitze']=np.round(T,4).tolist(); print('AZ V-Spitze',np.round(T,3).tolist())
def dist_ring(Q,s): c,n=RING[s]; return (Q-c)@n      # >0 Richtung Huefte (Haut)
def dist_v(Q,s): c,n=VPL[s]; return (Q-c)@n          # <0 im V
def bein_von(Q,gw=None):
    # Bein je Punkt/Flaeche: nach den Knochengewichten (rechts/links), nur ohne Beingewicht nach dem Abstand zur Achse
    _,_,rR=achs_lage(Q,'R'); _,_,rL=achs_lage(Q,'L'); dist=np.where(rR<=rL,'R','L')
    if gw is None: return dist
    gr,gl=gw; return np.where(gr+gl>.15,np.where(gr>=gl,'R','L'),dist)
def bereich(Q,gw=None):   # Vorderseite Beine/Becken, in der die Zonen gelten
    leg=bein_von(Q,gw); out=np.zeros(len(Q),bool)
    for s in 'RL':
        t,phi,rho=achs_lage(Q,s); out|=(leg==s)&(np.abs(phi)<135)&(rho<.2)
    return out&(Q[:,2]>.55)&(Q[:,2]<V_ZMAX+.01)
def ringdist(Q,gw=None):
    leg=bein_von(Q,gw); return np.where(leg=='R',dist_ring(Q,'R'),dist_ring(Q,'L'))
def v_innen(Q): return np.minimum(-dist_v(Q,'R'),-dist_v(Q,'L'))   # >0 im V (Abstand zur naeheren V-Kante)
# ---- 2. Dornen einplatten (Silber/Metall nahe Ring oder im V-Bereich)
dF=ringdist(fc,(wR,wL)); vF=v_innen(fc); regF=bereich(fc,(wR,wL))&(mi==0)
thorn=regF&(silbF|metF)&((np.abs(dF)<.05)|((vF>-.03)&(fc[:,2]<V_ZMAX)&(fc[:,2]>T[2]-.03)))
nv=len(P); cntA=np.bincount(LV,minlength=nv).astype(float); cntT=np.zeros(nv)
for i in np.nonzero(thorn)[0]: cntT[me.polygons[int(i)].vertices]+=1
frei=(cntT>0)&(cntT*2>=cntA)
E=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
P0=P.copy(); em=frei[E[:,0]]|frei[E[:,1]]; ea,eb=E[em,0],E[em,1]
for _ in range(300):
    S=np.zeros_like(P); C=np.zeros(nv); np.add.at(S,ea,P[eb]); np.add.at(S,eb,P[ea]); np.add.at(C,ea,1); np.add.at(C,eb,1)
    m_=frei&(C>0); P[m_]=S[m_]/C[m_,None]
D=P-P0; mag=np.linalg.norm(D,axis=1); sk=np.where(mag>.02,.02/np.maximum(mag,1e-9),1.0); P=P0+D*sk[:,None]
# Restrelief (Dornen-Wuelste, auch blau texturierte) im Band um die Ringe und an der V-Spitze: Taubin-Glaettung, weich ausgeblendet
vreg=np.zeros(nv,bool); vrand=np.zeros(nv,bool)
fband=regF&(((dF>-.11)&(dF<.06))|((vF>-.02)&(fc[:,2]<T[2]+.06)&(fc[:,2]>T[2]-.03)))
nichtband=np.zeros(nv,bool)
for i in range(len(mi)):
    vs=me.polygons[i].vertices
    if fband[i]: vreg[vs]=True
    else: nichtband[vs]=True
bmR=bmesh.new(); bmR.from_mesh(me); bmR.verts.ensure_lookup_table()
for v in bmR.verts:
    if v.is_boundary: vrand[v.index]=True
bmR.free()
wv=np.zeros(nv); dV=ringdist(P,(WG['thighR']+WG['shinR'],WG['thighL']+WG['shinL'])); wv[vreg]=1.0
wv*=np.clip((.06-np.abs(dV))/.02,0,1)*0+1   # Gewicht unten ueber Glaettung der Maske
wv[nichtband|vrand]=0.0
for _ in range(6):   # Maske weich machen (Uebergang ueber einige Kanten)
    S=np.zeros(nv); C=np.zeros(nv); np.add.at(S,E[:,0],wv[E[:,1]]); np.add.at(S,E[:,1],wv[E[:,0]]); np.add.at(C,E[:,0],1); np.add.at(C,E[:,1],1)
    wv=np.where(vreg&~vrand&~nichtband,np.minimum(wv,(wv+S)/(1+C)),0.0)
em2=vreg[E[:,0]]&vreg[E[:,1]]; e2a,e2b=E[em2,0],E[em2,1]; Ps=P.copy()
for _ in range(40):
    for lam in (.5,-.53):
        S=np.zeros_like(Ps); C=np.zeros(nv); np.add.at(S,e2a,Ps[e2b]); np.add.at(S,e2b,Ps[e2a]); np.add.at(C,e2a,1); np.add.at(C,e2b,1)
        L_=np.where(C[:,None]>0,S/np.maximum(C,1)[:,None]-Ps,0); Ps=Ps+lam*L_*wv[:,None]
mag2=np.linalg.norm(Ps-P,axis=1); print('AZ Band geglaettet: Punkte',int((wv>0).sum()),'Versatz mm max %.1f p95 %.1f'%(mag2.max()*1000,np.percentile(mag2[wv>0],95)*1000))
P=Ps
me.vertices.foreach_set('co',P.ravel()); me.update()
print('AZ Dornen: Flaechen',int(thorn.sum()),'freie Punkte',int(frei.sum()),'Versatz mm max %.1f median %.1f'%(mag[frei].max()*1000 if frei.any() else 0,np.median(mag[frei])*1000 if frei.any() else 0))
stat['dornen']=dict(flaechen=int(thorn.sum()),punkte=int(frei.sum()))
# ---- 3. Schneiden
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
def fz(f): return np.array(f.calc_center_median())
def schneide(faces,cen,nor):
    if not faces: return 0
    geom=list(faces)+list({e for f in faces for e in f.edges})+list({v for f in faces for v in f.verts})
    bmesh.ops.bisect_plane(bm,geom=geom,dist=1e-7,plane_co=Vector(cen),plane_no=Vector(nor)); return len(faces)
dl=bm.verts.layers.deform.active
GI={n:gn.index(n) for n in ('thighR','shinR','thighL','shinL')}
def fgew(f):
    r=l=0.0
    for v in f.verts:
        dv=v[dl]; r+=dv.get(GI['thighR'],0)+dv.get(GI['shinR'],0); l+=dv.get(GI['thighL'],0)+dv.get(GI['shinL'],0)
    n=len(f.verts); return np.array([r/n]),np.array([l/n])
def kandidaten(test):
    out=[]
    for f in bm.faces:
        if f.material_index!=0: continue
        vs=np.array([v.co[:] for v in f.verts])
        if test(vs,fgew(f)): out.append(f)
    return out
for s in 'RL':
    c,n=RING[s]
    for off in (0.0,-BUND):
        cc=c+n*off
        def tst(vs,gw,s=s,cc=cc,n=n):
            d=(vs-cc)@n
            if d.min()>0 or d.max()<0: return False
            m=vs.mean(0)[None]; return bool(bein_von(m,gw)[0]==s and bereich(m,gw)[0])
        k=schneide(kandidaten(tst),cc,n); print('AZ Schnitt Ring',s,off,'Flaechen',k)
for s in 'RL':
    c,n=VPL[s]
    for off in (0.0,-SAUM):
        cc=c+n*off
        def tst(vs,gw,cc=cc,n=n):
            d=(vs-cc)@n
            if d.min()>0 or d.max()<0: return False
            m=vs.mean(0)[None]; return bool(bereich(m,gw)[0] and m[0,2]>T[2]-.01 and m[0,1]<T[1]+.06 and ringdist(m,gw)[0]>-BUND-.002)
        k=schneide(kandidaten(tst),cc,n); print('AZ Schnitt V',s,off,'Flaechen',k)
# ---- 4. Zonen + Materialien
def mat_neu(name,col,rau):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True
    b=[nd for nd in m.node_tree.nodes if nd.type=='BSDF_PRINCIPLED'][0]
    b.inputs['Base Color'].default_value=(*[float(x) for x in col],1.0); b.inputs['Roughness'].default_value=rau; b.inputs['Metallic'].default_value=0.0
    if name not in [x.name for x in me.materials]: me.materials.append(m)
    return [x.name for x in me.materials].index(name)
bm.faces.ensure_lookup_table()
FC=np.array([f.calc_center_median()[:] for f in bm.faces]); MI=np.array([f.material_index for f in bm.faces])
GWr=np.zeros(len(FC)); GWl=np.zeros(len(FC))
for k_,f in enumerate(bm.faces): a_,b_=fgew(f); GWr[k_]=a_[0]; GWl[k_]=b_[0]
reg=bereich(FC,(GWr,GWl))&(MI==0); d=ringdist(FC,(GWr,GWl)); vi=v_innen(FC)
ZONE=np.zeros(len(FC),np.int8)   # 1 Haut, 2 Strumpf, 3 Anzug, 4 Buendchen, 5 Saum
stz=reg&(d<-BUND)&(d>-STRUMPF_TIEF); ZONE[stz]=2
ZONE[reg&(d<0)&(d>=-BUND)]=4
ob=reg&(d>=0)
inv=ob&(vi>0)&(FC[:,2]>T[2]-.004)&(FC[:,2]<V_ZMAX)&(FC[:,1]<T[1]+.06)
ZONE[inv&(vi<=SAUM)]=5; ZONE[inv&(vi>SAUM)]=3
# Haut nur vorn (|phi|<HAUT_PHI um die Beinachse): seitlich ueber dem Strumpf und an der Huefte liegt das Seitenteil des
# Anzugs, das darf nicht zu Haut werden (Regression f0318fe: hautfarbener Streifen/Flecken an der Hueftseite)
legF=bein_von(FC,(GWr,GWl)); phiF=np.zeros(len(FC))
for s_ in 'RL':
    _,ph_,_=achs_lage(FC,s_); phiF=np.where(legF==s_,ph_,phiF)
vorn_=np.abs(phiF)<HAUT_PHI
ZONE[ob&~inv&(FC[:,2]<V_ZMAX)&vorn_&(d<HAUT_HOCH)]=1
# Aufgelegte Strumpf-/Zierschicht oberhalb der Kante entfernen: Flaechen der Hautzone, unter denen (gegen die Normale, 0,3-9 mm)
# eine gleich gerichtete Koerperflaeche liegt; die Schicht endet damit genau an der Schnittlinie (Strumpfkante mit Buendchen),
# darunter liegt die Haut des Koerpers (ebenfalls Hautzone).
bvB=BVHTree.FromBMesh(bm); weg=[]
for i in np.nonzero((ZONE==1)&(d>.0005)&(d<.08)&vorn_)[0]:
    f=bm.faces[int(i)]; n=f.normal; o=f.calc_center_median()-n*.0003
    h=bvB.ray_cast(o,-n,AUFLAGE_TIEF)
    if h[0] is not None and h[2]!=f.index and bm.faces[h[2]].normal.dot(n)>.3 and MI[h[2]]==0 and ZONE[h[2]]!=2: weg.append(int(i))
weg=np.array(weg,int)
print('AZ Auflage ueber der Kante entfernt: Flaechen',len(weg)); stat['auflage_weg']=int(len(weg))
ZONE[weg]=0
# Farben Buendchen/Saum aus den Zonenfarben (Median der passenden Flaechen vor der Bearbeitung)
stoffC=np.median(fC[(mi==0)&blauF&regF&(dF<-.02)&(dF>-.12),:3],0); anzC=np.median(fC[(mi==0)&(dunkF|blauF)&regF&(vF>.01)&(fc[:,2]>T[2]+.03),:3],0)
MI_B=mat_neu('Frost_Buendchen',stoffC*.55,.62); MI_S=mat_neu('Frost_Saum',anzC*.6,.6)
for i in np.nonzero(ZONE==4)[0]: bm.faces[int(i)].material_index=MI_B
for i in np.nonzero(ZONE==5)[0]: bm.faces[int(i)].material_index=MI_S
print('AZ Zonen Flaechen: Haut',int((ZONE==1).sum()),'Strumpf',int((ZONE==2).sum()),'Anzug',int((ZONE==3).sum()),'Buendchen',int((ZONE==4).sum()),'Saum',int((ZONE==5).sum()),
      '| Farben Strumpf',np.round(stoffC,3).tolist(),'Anzug',np.round(anzC,3).tolist())
# Texel-Zonen: UV-Dreiecke rastern
uvl=bm.loops.layers.uv[0]
LAB=np.zeros((H,W),np.int8); LAD=np.zeros((H,W),np.float32); LAZ=np.zeros((H,W),np.float32)   # LAD: Abstand zur Ringkante je Texel
konf=0
for i in np.nonzero(ZONE>0)[0]:
    f=bm.faces[int(i)]; uv=np.array([l[uvl].uv[:] for l in f.loops])*[W,H]-.5; z=ZONE[i]
    for k in range(1,len(uv)-1):
        U=uv[[0,k,k+1]]; xa=max(int(np.floor(U[:,0].min())),0); xb=min(int(np.ceil(U[:,0].max())),W-1); ya=max(int(np.floor(U[:,1].min())),0); yb=min(int(np.ceil(U[:,1].max())),H-1)
        if xb<xa or yb<ya: continue
        gx,gy=np.meshgrid(np.arange(xa,xb+1),np.arange(ya,yb+1))
        den=(U[1,1]-U[2,1])*(U[0,0]-U[2,0])+(U[2,0]-U[1,0])*(U[0,1]-U[2,1])
        if abs(den)<1e-12: continue
        l0=((U[1,1]-U[2,1])*(gx-U[2,0])+(U[2,0]-U[1,0])*(gy-U[2,1]))/den; l1=((U[2,1]-U[0,1])*(gx-U[2,0])+(U[0,0]-U[2,0])*(gy-U[2,1]))/den; l2=1-l0-l1
        e_=.6/max(abs(den),1e-9)**.5   # etwas ueber den Rand (konservativ, ~1 Texel)
        mm=(l0>=-e_)&(l1>=-e_)&(l2>=-e_)
        cur=LAB[gy[mm],gx[mm]]; konf+=int(((cur>0)&(cur!=z)&((cur<4)&(z<4))).sum())
        # Prioritaet: Zonen 1-3 schlagen 4/5 nicht; bei 1-3-Konflikt gewinnt die zuerst gesetzte
        neu=(cur==0)|((cur>=4)&(z<4)); LAB[gy[mm][neu],gx[mm][neu]]=z; LAD[gy[mm][neu],gx[mm][neu]]=d[i]; LAZ[gy[mm][neu],gx[mm][neu]]=FC[i,2]
print('AZ Texel je Zone',{k:int((LAB==k).sum()) for k in range(1,6)},'Konflikte Haut/Strumpf/Anzug',konf)
# Buendchen-/Saum-Texel der naeheren Zone zuschlagen (Haut oder Strumpf bzw. Haut oder Anzug)
for _ in range(40):
    off=(LAB>=4)
    if not off.any(): break
    for ax_ in (0,1):
        for sg in (-1,1):
            nb=np.roll(LAB,sg,ax_); m_=(LAB>=4)&(nb>0)&(nb<4); LAB[m_]=nb[m_]
LAB[LAB>=4]=0
# ---- 5. Atlas je Zone bereinigen
# passend = nah am Median der Zone (Farbabstand), sonst wird der Texel ersetzt (Zier, Spitze, Dornen, Flecken, Metall)
hK,sK,bK,dK,mK=klassen(PC[...,:3],PO)
MED={}; TOL={1:.13,2:.09,3:.08}
for z in (1,2,3):
    m_=(LAB==z)&[hK,bK,dK|bK][z-1]&~mK; MED[z]=np.median(PC[m_][:,:3],0)
GUT={z:(LAB==z)&(np.linalg.norm(PC[...,:3]-MED[z],axis=-1)<TOL[z])&~mK for z in (1,2,3)}
GUT[2]|=(LAB==2)&(LAD<-.10)&~mK   # tief im Strumpf die Originaltextur behalten (sonst Naht am Zonenende)
_m2=GUT[2]&(LAD<-.06)
MED_C2=np.median(PC[_m2],0); MED_O2=np.median(PO[_m2],0); MED_C2[3]=1.0
_m3=GUT[3]&(LAZ>T[2]+.02)&(LAZ<T[2]+.10)
MED_C3=np.median(PC[_m3],0); MED_C3[3]=1.0
print('AZ Anzug-Konstantfarbe Spitze',np.round(MED_C3,3).tolist(),'Rauheit Original (Median)',round(float(np.median(PO[_m3][:,1])),3))
print('AZ Strumpf-Konstantfarbe',np.round(MED_C2,3).tolist())
print('AZ Zonen-Median',{z:np.round(MED[z],3).tolist() for z in MED})
def fuellen(img,ziel,quelle,n_it=400):
    B=img.copy(); ok=quelle.copy(); rest=ziel&~ok
    for _ in range(n_it):
        if not rest.any(): break
        S=np.zeros_like(B); C=np.zeros(ok.shape)
        for ax_ in (0,1):
            for sg in (-1,1):
                ms=np.roll(ok,sg,ax_); S+=np.roll(B,sg,ax_)*ms[...,None]; C+=ms
        neu=rest&(C>0); B[neu]=S[neu]/C[neu,None]; ok|=neu; rest&=~neu
    return B,rest
def glaetten(img,maske,n_it):
    B=img.copy()
    for _ in range(n_it):
        S=B*maske[...,None]; C=maske.astype(np.float32)
        for ax_ in (0,1):
            for sg in (-1,1):
                ms=np.roll(maske,sg,ax_); S=S+np.roll(B,sg,ax_)*ms[...,None]; C=C+ms
        B=np.where(maske[...,None],S/np.maximum(C,1)[...,None],B)
    return B
NC,NO,NN=PC.copy(),PO.copy(),PN.copy(); info={}
# je Zone und UV-Insel-Ausschnitt (Bounding-Box der Zonen-Texel, in Kacheln) rechnen, sonst dauert die Diffusion ueber 2048x2048 zu lange
KA=128
for z in (1,2,3):
    Zg=LAB==z
    if Zg.sum()==0: continue
    nbad=0
    for ky in range(0,H,KA):
        for kx in range(0,W,KA):
            if not Zg[ky:ky+KA,kx:kx+KA].any(): continue
            y0,y1,x0,x1=max(ky-48,0),min(ky+KA+48,H),max(kx-48,0),min(kx+KA+48,W)
            Z=Zg[y0:y1,x0:x1]; G=Z&GUT[z][y0:y1,x0:x1]; nbad+=int((Z&~G)[ky-y0:ky-y0+KA,kx-x0:kx-x0+KA].sum())
            for arr,src in ((NC,PC),(NO,PO),(NN,PN)):
                sub=src[y0:y1,x0:x1]; Bq,rest=fuellen(sub,Z,G,150)
                Gg=GUT[z]&Zg
                Bq[rest]=np.median(src[Gg],0) if Gg.sum() else sub[rest]
                inner=np.zeros_like(Z); inner[ky-y0:ky-y0+KA,kx-x0:kx-x0+KA]=True; w_=Z&inner
                arr[y0:y1,x0:x1][w_]=Bq[w_]
    if z==2:   # Strumpf nahe der Kante einheitlich: Konstantfarbe -> Originaltextur (3..11 cm unter der Kante)
        u=np.clip((-LAD-.03)/.08,0,1); u=(u*u*(3-2*u))[...,None]
        NC[Zg]=(MED_C2*(1-u)+NC*u)[Zg]; NN[Zg]=(np.array([.5,.5,1.,1.],np.float32)*(1-u)+NN*u)[Zg]
        NO[Zg,1]=(MED_O2[1]*(1-u[...,0])+NO[...,1]*u[...,0])[Zg]
    if z==3:   # V-Spitze einheitlich matt: Konstantfarbe/-rauheit an der Spitze -> Original 8..18 cm darueber
        u=np.clip((LAZ-T[2]-.08)/.10,0,1); u=(u*u*(3-2*u))[...,None]
        NC[Zg]=(MED_C3*(1-u)+NC*u)[Zg]; NN[Zg]=(np.array([.5,.5,1.,1.],np.float32)*(1-u)+NN*u)[Zg]
        NO[Zg,1]=(V_RAU*(1-u[...,0])+NO[...,1]*u[...,0])[Zg]
    NO[Zg,2]=0.0
    info[z]=dict(texel=int(Zg.sum()),ersetzt=nbad)
print('AZ Atlas bereinigt',info)
stat['atlas']=info
for im,arr in ((imC,NC),(imO,NO),(imN,NN)):
    im.pixels.foreach_set(arr.ravel()); im.update(); im.pack()
if 'debug' in A_:
    for z,col in ((1,(1,.6,.5)),(2,(0,0,1)),(3,(0,1,0))):
        k=mat_neu('DBG%d'%z,col,.5)
        for i in np.nonzero(ZONE==z)[0]: bm.faces[int(i)].material_index=k
bmesh.ops.delete(bm,geom=[bm.faces[int(i)] for i in weg],context='FACES_ONLY')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.to_mesh(me); bm.free(); me.update()
cnt=np.bincount(np.array([p.material_index for p in me.polygons]),minlength=len(me.materials))
print('AZ Flaechen je Material',{me.materials[k].name:int(cnt[k]) for k in range(len(cnt))})
stat['flaechen_je_material']={me.materials[k].name:int(cnt[k]) for k in range(len(cnt))}
json.dump(stat,open(WORK+'anzug.json','w'),indent=1)
bpy.ops.wm.save_as_mainfile(filepath=(WORK+'frost_anzug_debug.blend') if 'debug' in A_ else (WORK+'frost_anzug.blend'),compress=True); print('AZ gespeichert')