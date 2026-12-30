# Schritt 3b (Frostschuetzin, nach flamme_aermel.py): neue Aermel. Je Seite ein enger Unteraermel um den Unterarm (an den Armknochen) und ein doppeltes Stofftuch
# darunter (Knochen wing<S><i>_<j>, i = 0 am Kordelring .. CU-1 am Handgelenk, j = 0 oben am Arm .. CV-1 Saum), Textur vom alten Aermel projiziert.
# Aufruf: blender -b -Y --python frost_aermel.py -- <work/frost>   (liest frost_rig.blend + frost_umbau.blend, schreibt frost_aermel.blend, frost_stoff.json)
# Frost: Ring = dunkles Armband (Ruesche) am Oberarm statt rotem Kordelring, Futter hell eisblau.
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
W=sys.argv[sys.argv.index('--')+1:][0]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_masse import J,L,K
bpy.ops.wm.open_mainfile(filepath=W+'frost_rig.blend'); sc=bpy.context.scene; ao=bpy.data.objects['Skelett']
with bpy.data.libraries.load(W+'frost_umbau.blend') as (src,dst): dst.meshes=[n for n in src.meshes if n.startswith('Frost')][:1]
bme=dst.meshes[0]; lab0=np.load(W+'rig.npz')['lab0']
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
nv=len(bme.vertices); CO=np.empty(nv*3); bme.vertices.foreach_get('co',CO); CO=CO.reshape(-1,3)
bme.calc_loop_triangles(); nt=len(bme.loop_triangles); TL=np.empty(nt*3,np.int64); bme.loop_triangles.foreach_get('loops',TL); TL=TL.reshape(-1,3)
TV=np.empty(nt*3,np.int64); bme.loop_triangles.foreach_get('vertices',TV); TV=TV.reshape(-1,3)
UV=np.empty(len(bme.loops)*2); bme.uv_layers[0].data.foreach_get('uv',UV); UV=UV.reshape(-1,2)
img=next(n.image for m in bme.materials for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image and 'Farbe' in n.image.name)
bw,bh=img.size; PX=np.empty(bw*bh*4,np.float32); img.pixels.foreach_get(PX); PX=PX.reshape(bh,bw,4)[:,:,:3].astype(np.float64)
def farbe(uv):
    u=(uv[:,0]%1.0)*bw-.5; v=(uv[:,1]%1.0)*bh-.5; x0=np.floor(u).astype(int); y0=np.floor(v).astype(int); fx=(u-x0)[:,None]; fy=(v-y0)[:,None]
    x0c,x1c=np.clip(x0,0,bw-1),np.clip(x0+1,0,bw-1); y0c,y1c=np.clip(y0,0,bh-1),np.clip(y0+1,0,bh-1)
    return PX[y0c,x0c]*(1-fx)*(1-fy)+PX[y0c,x1c]*fx*(1-fy)+PX[y1c,x0c]*(1-fx)*fy+PX[y1c,x1c]*fx*fy
a_,b_,c_=lab0[TV].T; TLAB=np.where(b_==c_,b_,a_)
R0,G0,B0=np.zeros(nv),np.zeros(nv),np.zeros(nv); col0=np.load(W+'farbe.npy').astype(float); R0,G0,B0=col0.T
rot0=col0.max(1)<.42  # Frost: dunkles Armband
def kreis(P,n):
    # Kreis in der Ebene mit Normale n durch Punkte P: Mitte, Radius
    u1=np.cross(n,[0,0,1.]); u1=u1/np.linalg.norm(u1) if np.linalg.norm(u1)>1e-6 else np.array([1.,0,0]); u2=np.cross(n,u1); m=P.mean(0); q=P-m; X,Y=q@u1,q@u2
    A=np.c_[2*X,2*Y,np.ones(len(X))]; s,*_=np.linalg.lstsq(A,X*X+Y*Y,rcond=None); c=m+s[0]*u1+s[1]*u2; r=math.sqrt(max(s[2]+s[0]**2+s[1]**2,1e-8)); return c,r
def pfad(K_,n):  # Catmull-Rom durch die Punkte, gleichmaessig nach Bogenlaenge
    K_=np.array(K_,float); P=np.r_[[2*K_[0]-K_[1]],K_,[2*K_[-1]-K_[-2]]]; out=[]
    for i in range(1,len(P)-2):
        for t in np.linspace(0,1,40,endpoint=False):
            p0,p1,p2,p3=P[i-1],P[i],P[i+1],P[i+2]; out.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
    out.append(K_[-1]); out=np.array(out); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(out,axis=0),axis=1))]
    tt=np.linspace(0,s[-1],n); return np.stack([np.interp(tt,s,out[:,k]) for k in range(3)],1), s[-1]
# Sehnenlinie des Bogens als Hilfe nicht noetig; Aermel je Seite
SEITE={}; SG={'R':-1,'L':1}
for S in 'RL':
    sg=SG[S]
    # Armband: dichtestes dunkles Band am Oberarm
    ia=np.where((lab0==K['arm'+S])&rot0)[0]; zs=CO[ia,2]; hb=np.arange(1.15,1.40,.005); dich=np.array([((zs>h)&(zs<h+.05)).sum() for h in hb]); h0=hb[dich.argmax()]
    rp=CO[ia][(zs>h0)&(zs<h0+.05)]; ax=J['el'+S]-J['sh'+S]; ax/=np.linalg.norm(ax)
    m_=rp.mean(0); u_,s_,vt=np.linalg.svd(rp-m_); nr=vt[2]*np.sign(vt[2]@ax)
    if abs(nr@ax)<.6: nr=ax
    rc,rr=kreis(rp,nr); tt=(rp-rc)@nr; t_lo,t_hi=np.quantile(tt,[.05,.95])
    # Handgelenk: Naht zwischen Hand und altem Aermel
    e=np.empty(len(bme.edges)*2,np.int64); bme.edges.foreach_get('vertices',e); e=e.reshape(-1,2); la,lb=lab0[e[:,0]],lab0[e[:,1]]
    g=((la==K['hand'+S])&(lb==K['aermel'+S]))|((lb==K['hand'+S])&(la==K['aermel'+S])); hp=(CO[e[g,0]]+CO[e[g,1]])/2
    hd=J['ha'+S]-J['wr'+S]; hd/=np.linalg.norm(hd); hc,hr=kreis(hp,hd); hr=float(np.median(np.linalg.norm(hp-hc,axis=1)))
    print('ARM',S,'Ring Mitte',rc.round(3),'r',round(rr,3),'Achse',nr.round(2),'Band',round(t_lo,3),round(t_hi,3),'| Handgelenk',hc.round(3),'r',round(hr,3))
    K0=rc-nr*.012; K1=rc+nr*(t_hi+.008); K2=J['el'+S].copy(); K3=hc.copy(); K4=hc+hd*.014
    rad=[rr-.004,max(rr-.003,.040),.042,hr+.005,hr+.004]; KP=[K0,K1,K2,K3,K4]
    SEITE[S]=dict(KP=KP,rad=rad,ring=(rc,rr,nr,t_lo,t_hi),hand=(hc,hr,hd))
# --- Altes Aermelnetz je Seite als BVH (nur Aermeldreiecke)
BV={}
for S in 'RL':
    ti=np.where(TLAB==K['aermel'+S])[0]; vs=np.unique(TV[ti]); mp=-np.ones(nv,np.int64); mp[vs]=np.arange(len(vs))
    bv=BVHTree.FromPolygons([Vector(p) for p in CO[vs]],[tuple(int(q) for q in t) for t in mp[TV[ti]]],all_triangles=True); BV[S]=(bv,ti,vs)
    print('AERMEL alt',S,'Dreiecke',len(ti),'Punkte',len(vs))
def treffer(S,orig,rich,maxd=1.0,naechst=None):
    bv,ti,vs=BV[S]; n=len(orig); loc=np.zeros((n,3)); idx=-np.ones(n,np.int64)
    for k in range(n):
        h=bv.ray_cast(Vector(orig[k]),Vector(rich[k]),maxd) if rich is not None else (None,None,None,None)
        if h[0] is None: h=bv.find_nearest(Vector(naechst[k] if naechst is not None else orig[k]))
        if h[0] is not None: loc[k]=h[0][:]; idx[k]=h[2]
    t=ti[np.maximum(idx,0)]; A,B_,C=CO[TV[t,0]],CO[TV[t,1]],CO[TV[t,2]]
    v0,v1,v2=B_-A,C-A,loc-A; d00=(v0*v0).sum(1); d01=(v0*v1).sum(1); d11=(v1*v1).sum(1); d20=(v2*v0).sum(1); d21=(v2*v1).sum(1); den=np.maximum(d00*d11-d01*d01,1e-14)
    bb=(d11*d20-d01*d21)/den; cc=(d00*d21-d01*d20)/den; aa=1-bb-cc; bar=np.clip(np.stack([aa,bb,cc],1),0,1); bar/=bar.sum(1,keepdims=True)
    uv=UV[TL[t,0]]*bar[:,:1]+UV[TL[t,1]]*bar[:,1:2]+UV[TL[t,2]]*bar[:,2:]; return farbe(uv)
def strahl_oder_naechst(S,P3,RA):
    bv,ti,vs=BV[S]; n=len(P3); loc=np.zeros((n,3)); idx=np.zeros(n,np.int64)
    for k in range(n):
        h=(None,)
        if RA[k,2]>-.45: h=bv.ray_cast(Vector(P3[k]+RA[k]*.25),Vector(-RA[k]),.3)
        if h[0] is None: h=bv.find_nearest(Vector(P3[k]))
        loc[k]=h[0][:]; idx[k]=h[2]
    t=ti[idx]; A,B_,C=CO[TV[t,0]],CO[TV[t,1]],CO[TV[t,2]]
    v0,v1,v2=B_-A,C-A,loc-A; d00=(v0*v0).sum(1); d01=(v0*v1).sum(1); d11=(v1*v1).sum(1); d20=(v2*v0).sum(1); d21=(v2*v1).sum(1); den=np.maximum(d00*d11-d01*d01,1e-14)
    bb=(d11*d20-d01*d21)/den; cc=(d00*d21-d01*d20)/den; aa=1-bb-cc; bar=np.clip(np.stack([aa,bb,cc],1),0,1); bar/=bar.sum(1,keepdims=True)
    uv=UV[TL[t,0]]*bar[:,:1]+UV[TL[t,1]]*bar[:,1:2]+UV[TL[t,2]]*bar[:,2:]; return farbe(uv)
# --- Atlas 2048 x 1024: oben je Seite Tuch vorn/hinten (512 x 768), unten Unteraermel (960 x 256), Futterfelder rot
AW,AH=2048,1024; ATL=np.ones((AH,AW,3))*.9
TUCH_X={('R',0):0,('R',1):512,('L',0):1024,('L',1):1536}; TUCH_Y0=256; ROHR_X={'R':0,'L':1024}; FUT_X={'R':960,'L':1984}
CU,CV=8,10; MU,MV=7*5+1,9*6+1
OBJ={}; STOFF={}
for S in 'RL':
    sg=SG[S]; D_=SEITE[S]; KP=D_['KP']; rad=D_['rad']
    # Unteraermel: Pfad und Radius
    PF,lang=pfad(KP,56); sK=[0]+[float(np.linalg.norm(np.diff(pfad(KP[:k+1],200)[0],axis=0),axis=1).sum()) for k in range(1,len(KP))]
    sP=np.r_[0,np.cumsum(np.linalg.norm(np.diff(PF,axis=0),axis=1))]; RP=np.interp(sP,np.array(sK)*sP[-1]/sK[-1],rad)
    TG=np.gradient(PF,axis=0); TG/=np.linalg.norm(TG,axis=1,keepdims=True)
    n0=np.cross(TG[0],[0,1.,0]); n0/=np.linalg.norm(n0); FR=[n0]
    for k in range(1,len(PF)): q=FR[-1]-TG[k]*(FR[-1]@TG[k]); FR.append(q/np.linalg.norm(q))
    FR=np.array(FR); FB=np.cross(TG,FR); NS=24; phi=np.linspace(0,2*np.pi,NS,endpoint=False)
    # Tuch: Ebene des alten Aermels
    bv,ti,vs=BV[S]; AP=CO[vs]; m_=AP.mean(0); u_,s_,vt=np.linalg.svd(AP-m_); nn=vt[2]*(1 if vt[2][1]<0 else -1)
    ed=np.array([0,0,-1.])-nn*(-nn[2]); ed/=np.linalg.norm(ed); eo=np.cross(nn,ed); eo*=np.sign(eo[0]*sg)
    i1=int(np.argmin(np.linalg.norm(PF-KP[1],axis=1))); i3=int(np.argmin(np.linalg.norm(PF-KP[3],axis=1)))
    sT=sP[i1:i3+1]-sP[i1]; TOP=lambda a: np.stack([np.interp(np.asarray(a)*sT[-1],sT,PF[i1:i3+1,k]) for k in range(3)],-1)
    O=KP[1]; uvw=lambda P: np.stack([(P-O)@eo,(P-O)@ed,(P-O)@nn],-1); Q=uvw(AP)
    ub=np.arange(Q[:,0].min(),Q[:,0].max()+.01,.01); vh=np.array([Q[np.abs(Q[:,0]-u)<.008,1].max() if (np.abs(Q[:,0]-u)<.008).sum()>3 else np.nan for u in ub]); ok=~np.isnan(vh); vh=np.interp(ub,ub[ok],vh[ok])
    for _ in range(4): vh[1:-1]=(vh[:-2]+2*vh[1:-1]+vh[2:])/4
    vm_=Q[:,1].max(); unten=(Q[:,1]>.6*vm_)&(Q[:,1]<.9*vm_); u_in,u_out=np.quantile(Q[unten,0],[.03,.97]); HEM=lambda u: np.interp(u,ub,vh)-.006
    A_,B2=np.meshgrid(np.linspace(0,1,MU),np.linspace(0,1,MV),indexing='ij'); Tq=uvw(TOP(A_)); ubt=u_in+(u_out-u_in)*A_; vbt=HEM(ubt)
    UU=Tq[...,0]+(ubt-Tq[...,0])*B2; VV=Tq[...,1]+(vbt-Tq[...,1])*B2
    # Tiefe: Mitte des alten Aermels an dieser Stelle (oben = Armachse)
    wm=np.zeros_like(UU)
    for i in range(MU):
        for j in range(MV):
            d=np.hypot(Q[:,0]-UU[i,j],Q[:,1]-VV[i,j]); r_=.025; m=d<r_
            while m.sum()<12 and r_<.2: r_*=1.5; m=d<r_
            wm[i,j]=.5*(Q[m,2].min()+Q[m,2].max()) if m.any() else 0
    # glatte Mittelflaeche: quadratische Flaeche w(u,v) durch die Mitten
    Aq=np.stack([np.ones(UU.size),UU.ravel(),VV.ravel(),UU.ravel()**2,UU.ravel()*VV.ravel(),VV.ravel()**2],1); cq,*_=np.linalg.lstsq(Aq,wm.ravel(),rcond=None); wm=(Aq@cq).reshape(UU.shape)
    print('TIEFE',S,'w Bereich',round(float(wm.min()),3),round(float(wm.max()),3))
    WW=Tq[...,2]+(wm-Tq[...,2])*ss(B2*(CV-1)/2.2)
    GP=O+UU[...,None]*eo+VV[...,None]*ed+WW[...,None]*nn; GP[:,0]=TOP(np.linspace(0,1,MU))
    ki=np.arange(CU)*5; kj=np.arange(CV)*6; KN=GP[np.ix_(ki,kj)]
    DIAG_UV=dict(Q=Q[::7,:2].round(4).tolist(),UU=UU.round(4).tolist(),VV=VV.round(4).tolist(),ub=ub.round(4).tolist(),vh=vh.round(4).tolist(),u_in=float(u_in),u_out=float(u_out)); json.dump(DIAG_UV,open(W+'diag_'+S+'.json','w'))
    # Normalen des Tuchs
    du_=np.gradient(GP,axis=0); dv_=np.gradient(GP,axis=1); NG=np.cross(dv_,du_); NG/=np.linalg.norm(NG,axis=2,keepdims=True); NG*=np.sign((NG*nn).sum(2))[...,None]
    print('TUCH',S,'Breite oben',round(float(sT[-1]),3),'Saum u',round(u_in,3),round(u_out,3),'Laengen',[round(float(np.linalg.norm(np.diff(KN[i],axis=0),axis=1).sum()),3) for i in range(CU)])
    # --- Textur: Tuch vorn/hinten per Strahl vom alten Aermel
    for t_ in (0,1):
        X0=TUCH_X[(S,t_)]; tx,ty=np.meshgrid(np.arange(512),np.arange(768),indexing='xy'); aa=(tx+.5)/512; bb=1-(ty+.5)/768
        fi=aa*(MU-1); fj=bb*(MV-1); i0=np.minimum(fi.astype(int),MU-2); j0=np.minimum(fj.astype(int),MV-2); fx=(fi-i0)[...,None]; fy=(fj-j0)[...,None]
        bil=lambda G: G[i0,j0]*(1-fx)*(1-fy)+G[i0+1,j0]*fx*(1-fy)+G[i0,j0+1]*(1-fx)*fy+G[i0+1,j0+1]*fx*fy
        P3=bil(GP).reshape(-1,3); N3=bil(NG).reshape(-1,3); N3/=np.linalg.norm(N3,axis=1,keepdims=True); sgn=1 if t_==0 else -1
        c=treffer(S,P3+N3*.35*sgn,-N3*sgn,.7,P3); ATL[TUCH_Y0+ty.ravel(),X0+tx.ravel()]=c
    # --- Textur: Unteraermel (naechster Punkt des alten Aermels), Futterfeld
    X0=ROHR_X[S]; tx,ty=np.meshgrid(np.arange(960),np.arange(256),indexing='xy'); tq=(tx.ravel()+.5)/960; pq=(ty.ravel()+.5)/256*2*np.pi
    kk=tq*(len(PF)-1); k0=np.minimum(kk.astype(int),len(PF)-2); fk=(kk-k0)[:,None]; C_=PF[k0]*(1-fk)+PF[k0+1]*fk; F_=FR[k0]*(1-fk)+FR[k0+1]*fk; B_=FB[k0]*(1-fk)+FB[k0+1]*fk; R_=(RP[k0]*(1-fk[:,0])+RP[k0+1]*fk[:,0])[:,None]
    RA=np.cos(pq)[:,None]*F_+np.sin(pq)[:,None]*B_; P3=C_+RA*R_; c=strahl_oder_naechst(S,P3,RA); ATL[ty.ravel(),X0+tx.ravel()]=c
    fut=col0[vs]; hell=fut.max(1); futc=np.array([.62,.74,.88])  # Frost: helles Eisblau; ATL[0:256,FUT_X[S]:FUT_X[S]+64]=futc
    print('FARBE',S,'Futter',futc.round(3),'Tuch vorn Mittel',ATL[TUCH_Y0:,TUCH_X[(S,0)]:TUCH_X[(S,0)]+512].reshape(-1,3).mean(0).round(3))
    # --- Netz: Unteraermel (aussen, Saum mit Futter innen) + Tuch (zwei Lagen + Rand)
    vs_=[]; fc=[]; uvs=[]; gw=[]  # gw: (art, daten) je Punkt
    def pt(p,g): vs_.append(np.asarray(p,float)); gw.append(g); return len(vs_)-1
    U_=lambda x,y: (x/AW,y/AH)
    nR=len(PF); ring=[]
    for k in range(nR):
        ring.append([pt(PF[k]+(np.cos(f)*FR[k]+np.sin(f)*FB[k])*RP[k],('arm',PF[k])) for f in phi])
    for k in range(nR-1):
        for q in range(NS):
            a,b,c,d=ring[k][q],ring[k][(q+1)%NS],ring[k+1][(q+1)%NS],ring[k+1][q]
            fc.append([a,d,c,b]); x0=ROHR_X[S]+960*k/(nR-1); x1=ROHR_X[S]+960*(k+1)/(nR-1); y0=256*q/NS; y1=256*(q+1)/NS
            uvs+= [U_(x0,y0),U_(x1,y0),U_(x1,y1),U_(x0,y1)]
    # Saum innen (Futter) und Deckel oben
    inner=[pt(PF[-1]+(np.cos(f)*FR[-1]+np.sin(f)*FB[-1])*(RP[-1]-.003)-TG[-1]*.025,('arm',PF[-1]-TG[-1]*.025)) for f in phi]
    fu=U_(FUT_X[S]+32,128)
    for q in range(NS):
        a,b=ring[-1][q],ring[-1][(q+1)%NS]; c,d=inner[(q+1)%NS],inner[q]; fc.append([a,b,c,d]); uvs+=[fu]*4
    ci=pt(PF[-1]-TG[-1]*.025,('arm',PF[-1]-TG[-1]*.025))
    for q in range(NS): fc.append([inner[(q+1)%NS],inner[q],ci][::-1]); uvs+=[fu]*3
    c0=pt(PF[0]-TG[0]*.004,('arm',PF[0])); tu=U_(ROHR_X[S]+4,128)
    for q in range(NS): fc.append([ring[0][q],ring[0][(q+1)%NS],c0]); uvs+=[tu]*3
    nrohr=len(vs_)
    # Tuch
    dick=.0028; lag=[]
    for t_ in (0,1):
        sgn=1 if t_==0 else -1; idx=np.zeros((MU,MV),int)
        for i in range(MU):
            for j in range(MV): idx[i,j]=pt(GP[i,j]+NG[i,j]*dick*sgn,('tuch',i/(MU-1),j/(MV-1)))
        lag.append(idx)
    TU=lambda i,j,t_: U_(TUCH_X[(S,t_)]+512*i/(MU-1),TUCH_Y0+768*(1-j/(MV-1)))
    for t_ in (0,1):
        idx=lag[t_]
        for i in range(MU-1):
            for j in range(MV-1):
                q=[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]
                # Vorderlage zeigt nach +nn: Reihenfolge so, dass die Normale zu nn zeigt
                o_=q if t_==1 else q[::-1]; fc.append([idx[c] for c in o_]); uvs+=[TU(*c,t_) for c in o_]
    rd=[(i,0) for i in range(MU)]+[(MU-1,j) for j in range(1,MV)]+[(i,MV-1) for i in range(MU-2,-1,-1)]+[(0,j) for j in range(MV-2,0,-1)]
    for a,b in zip(rd,rd[1:]+rd[:1]): fc.append([lag[0][a],lag[1][a],lag[1][b],lag[0][b]]); uvs+=[TU(*a,0)]*4
    mname='Aermel'+S; mm=bpy.data.meshes.new(mname); mm.from_pydata([v.tolist() for v in vs_],[],fc)
    ul=mm.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv',np.array(uvs,np.float32).ravel()); mm.validate()
    # Windung: beide Teile sind geschlossene Huellen, Normalen nach aussen
    bm=bmesh.new(); bm.from_mesh(mm); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.faces.ensure_lookup_table(); bm.normal_update()
    vorn=[f for f in bm.faces if all(nrohr<=v.index<nrohr+MU*MV for v in f.verts)]; sv=np.mean([np.array(f.normal[:])@nn for f in vorn])
    if sv<0: bmesh.ops.reverse_faces(bm,faces=[f for f in bm.faces if any(v.index>=nrohr for v in f.verts)])
    rohr=[f for f in bm.faces if all(v.index<nrohr for v in f.verts)]; srr=0.0
    for f in rohr[::5]:
        c=np.array(f.calc_center_median()[:]); k=int(np.argmin(np.linalg.norm(PF-c,axis=1))); srr+=float(np.array(f.normal[:])@(c-PF[k]))
    if srr<0: bmesh.ops.reverse_faces(bm,faces=rohr)
    bm.normal_update(); sv2=np.mean([np.array(f.normal[:])@nn for f in bm.faces if all(nrohr<=v.index<nrohr+MU*MV for v in f.verts)])
    print('WINDUNG',S,'Tuch vorn zu nn',round(float(sv),2),'->',round(float(sv2),2),'Rohr aussen',round(srr,3),'->',('gedreht' if srr<0 else 'ok')); bm.to_mesh(mm); bm.free()
    for p in mm.polygons: p.use_smooth=True
    ob=bpy.data.objects.new(mname,mm); sc.collection.objects.link(ob); OBJ[S]=(ob,gw,KN,PF,i1,i3,sP)
    STOFF[S]=dict(nn=nn,eo=eo,ed=ed)
# --- Material mit Atlas
im=bpy.data.images.new('Aermel_Stoff',AW,AH); rgba=np.concatenate([np.clip(ATL,0,1),np.ones((AH,AW,1))],2).astype(np.float32); im.pixels.foreach_set(rgba.ravel()); im.pack()
mt=bpy.data.materials.new('Aermel'); mt.use_nodes=True; ntr=mt.node_tree; bs=[n for n in ntr.nodes if n.type=='BSDF_PRINCIPLED'][0]; tx=ntr.nodes.new('ShaderNodeTexImage'); tx.image=im; ntr.nodes.active=tx
ntr.links.new(tx.outputs['Color'],bs.inputs['Base Color']); bs.inputs['Roughness'].default_value=.55; bs.inputs['Metallic'].default_value=0; mt.use_backface_culling=True
# --- Knochen wing<S><i>_<j> (am Wurzelknochen), wing<S>1 am Oberarm, wing<S>2 darunter
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT'); eb=ao.data.edit_bones
for S in 'RL':
    ob,gw,KN,PF,i1,i3,sP=OBJ[S]
    for i in range(CU):
        for j in range(CV): b=eb.new(f'wing{S}{i}_{j}'); b.head=KN[i,j]; b.tail=KN[i,j]+np.array([0,0,-.05]); b.parent=eb['root']
    om=KN[:,0].mean(0); b=eb.new(f'wing{S}1'); b.head=om; b.tail=om+np.array([0,0,.08]); b.parent=eb['upperarm'+S]
    b2=eb.new(f'wing{S}2'); b2.head=om; b2.tail=om-np.array([0,0,.4]); b2.parent=b
bpy.ops.object.mode_set(mode='OBJECT')
# --- Gewichte: Unteraermel an Ober-/Unterarm/Hand, Tuch bilinear an den Stoffknochen
def kette(P,S):
    pts=[J['sh'+S],J['el'+S],J['wr'+S],J['ha'+S]]; names=['upperarm'+S,'forearm'+S,'hand'+S]; bl=[.045,.018]
    best=np.full(len(P),1e9); Sx=np.zeros(len(P)); acc=0; brk=[]
    for i in range(3):
        a,b=pts[i],pts[i+1]; d=b-a; ln=np.linalg.norm(d); t=(P-a)@d/ln; tt=np.clip(t,0 if i else -9,ln if i<2 else 9); di=np.linalg.norm(P-a-tt[:,None]*d/ln,axis=1); m=di<best; best[m]=di[m]; Sx[m]=acc+tt[m]; acc+=ln; brk.append(acc)
    out={}; rem=np.ones(len(P))
    for i,n in enumerate(names):
        if i<2: w=ss((Sx-brk[i]+bl[i])/(2*bl[i])); out[n]=rem*(1-w); rem=rem*w
        else: out[n]=rem
    return out
JSONS={}
for S in 'RL':
    ob,gw,KN,PF,i1,i3,sP=OBJ[S]; mm=ob.data; mm.materials.append(mt); n=len(mm.vertices)
    arm=[k for k,g in enumerate(gw) if g[0]=='arm']; AP_=np.array([gw[k][1] for k in arm]); kw=kette(AP_,S)
    for bn_,w in kw.items():
        g=ob.vertex_groups.new(name=bn_)
        for k,wk in zip(arm,w):
            if wk>.003: g.add([k],float(wk),'REPLACE')
    tu=[k for k,g in enumerate(gw) if g[0]=='tuch']; fu=np.array([gw[k][1] for k in tu])*(CU-1); fv=np.array([gw[k][2] for k in tu])*(CV-1)
    i0=np.minimum(fu.astype(int),CU-2); j0=np.minimum(fv.astype(int),CV-2); du,dv=fu-i0,fv-j0; du=du*du*(3-2*du)*.35+du*.65; dv=dv*dv*(3-2*dv)*.35+dv*.65
    WG={}
    for a in (0,1):
        for b in (0,1):
            w=(du if a else 1-du)*(dv if b else 1-dv)
            for k,ii,jj,wk in zip(tu,i0+a,j0+b,w):
                if wk>.004: WG.setdefault((ii,jj),[]).append((k,wk))
    for (ii,jj),l_ in WG.items():
        g=ob.vertex_groups.get(f'wing{S}{ii}_{jj}') or ob.vertex_groups.new(name=f'wing{S}{ii}_{jj}')
        for k,wk in l_: g.add([k],float(wk),'REPLACE')
    ob.parent=ao; md=ob.modifiers.new('Skelett','ARMATURE'); md.object=ao
    # Befestigung je Spalte: Oberarm bis zum Ellbogen, dann Unterarm
    el=J['el'+S]; ie=int(np.argmin(np.linalg.norm(PF-el,axis=1))); halt=[]; halt_t=[]
    for i in range(CU):
        k=int(np.argmin(np.linalg.norm(PF-KN[i,0],axis=1))); oben=k<=ie; b0,b1=(J['sh'+S],J['el'+S]) if oben else (J['el'+S],J['wr'+S]); d=b1-b0
        halt.append(('upperarm' if oben else 'forearm')+S); halt_t.append(round(float((KN[i,0]-b0)@d/(d@d)),3))
    gd=lambda p: [round(float(p[0]),4),round(float(p[2]),4),round(float(-p[1]),4)]
    lj=[[round(float(np.linalg.norm(KN[i,j+1]-KN[i,j])),4) for j in range(CV-1)] for i in range(CU)]
    JSONS[S]=dict(knochen=f'wing{S}%d_%d',CU=CU,CV=CV,oben=[gd(KN[i,0]) for i in range(CU)],oben_blender=[[round(float(c),4) for c in KN[i,0]] for i in range(CU)],
        halt=halt,halt_t=halt_t,laenge=[round(float(sum(l)),4) for l in lj],abstaende=lj,
        richtung=[gd((KN[i,-1]-KN[i,0])/np.linalg.norm(KN[i,-1]-KN[i,0])) for i in range(CU)],
        ebene_normale_vorn=gd(STOFF[S]['nn']),nach_aussen=gd(STOFF[S]['eo']),netz=mm.name,punkte=n)
    print('STOFF',S,'halt',halt,'t',halt_t,'Laengen',JSONS[S]['laenge'])
info=dict(beschreibung='Aermel der Frostschuetzin als Stoff: je Seite ein Netz CU x CV (Spalte i quer: 0 am Kordelring .. CU-1 am Handgelenk, Zeile j abwaerts: 0 = am Arm befestigt .. CV-1 Saum). '
    'Koordinaten in "oben", "richtung" usw. sind Godot-Modellkoordinaten (x, z_blender, -y_blender), "oben_blender" Blender. Die Reihe j=0 bewegt sich starr mit dem Knochen in "halt" (Pose mal Ruhelage^-1, wie OBEN beim Umhang). '
    '"laenge" = Ruhelaenge je Spalte von oben bis zum Saum, "abstaende" = Laengen der Abschnitte.',
    steuerknochen={'wing<S>1':'am Oberarm (Ruhelage = Mitte der oberen Reihe). Skalierung 1 -> 1.3 oeffnet die Aermel (auf 0 -> 1, Flug), seine Drehung ist die Basis fl wie beim Umhang.',
                   'wing<S>2':'Kind von wing<S>1, zeigt in der Ruhelage nach unten; seine Basis.y ist d0 (Richtung der ersten Spalte beim Oeffnen).'},
    objekte={'AermelR':'Unteraermel rechts (an upperarmR/forearmR/handR) + Tuch rechts (wingR*)','AermelL':'Unteraermel links + Tuch links (wingL*)'},
    material='Aermel', aermel=JSONS,
    kapseln_vorschlag=[['upperarm<S>','forearm<S>',0.045],['forearm<S>','hand<S>',0.042],['thighR','shinR',0.085],['thighL','shinL',0.085],['hips','chest',0.13],['chest','neck',0.12]])
json.dump(info,open(W+'frost_stoff.json.neu','w'),indent=1,ensure_ascii=False); os.replace(W+'frost_stoff.json.neu',W+'frost_stoff.json')
bpy.data.meshes.remove(bme)
bpy.ops.wm.save_as_mainfile(filepath=W+'frost_aermel.blend',compress=True); print('FERTIG')