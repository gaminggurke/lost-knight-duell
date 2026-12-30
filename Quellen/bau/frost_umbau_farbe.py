# Umfaerben der Frostschuetzin (Schritt umbau, Teil 4: Farben und Frostmuster)
#   als Modul:  from frost_umbau_farbe import umfaerben;  C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log)
#   Testlauf:   blender -b -Y --python frost_umbau_farbe.py -- <vorschauordner> [seg|seg2|farbe|klassen|saum|probe|probe2]
#               liest <vorschauordner>/nachgeo.npz (frost_umbau.py Stufe cache) und schreibt Vorschaubilder dorthin.
# Bereiche statt nur Farbklassen: Haare (gewichteter Dijkstra vom Scheitel), Haut (Flutung von Haut-Keimen),
# Netzstoff der Brust gegen Haut (Dijkstra), Augen (Kasten + Farbe). Wolkenmotive werden ausgefuellt und durch
# Schneeflocken ersetzt.
import os, sys, math, heapq, time, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import abtasten, hsv, raster, zeichnen, ppm
from mathutils import kdtree

KOPF=np.array([-.013,-.08,1.63])

def hsv2rgb(h,s,v):
    h=(np.asarray(h,float)%360)/60; i=np.floor(h).astype(int)%6; f=h-np.floor(h); s=np.broadcast_to(s,h.shape); v=np.broadcast_to(v,h.shape)
    p=v*(1-s); q=v*(1-s*f); t=v*(1-s*(1-f))
    r=np.choose(i,[v,q,p,p,t,v]); g=np.choose(i,[t,v,v,q,p,p]); b=np.choose(i,[p,p,t,v,v,q]); return np.stack([r,g,b],-1)

def mix(a,b,t):
    t=np.asarray(t,float)
    if t.ndim: t=t[...,None]
    return a*(1-t)+b*t

def glatt(t): t=np.clip(t,0,1); return t*t*(3-2*t)

def punktfarben(F,UVt,C,O,nv):
    uvi=.7*UVt+.3*UVt.mean(1,keepdims=True); vc=np.zeros((nv,3)); vo=np.zeros((nv,3)); n_=np.zeros(nv)
    np.add.at(vc,F.ravel(),abtasten(C,uvi)[...,:3].reshape(-1,3)); np.add.at(vo,F.ravel(),abtasten(O,uvi)[...,:3].reshape(-1,3)); np.add.at(n_,F.ravel(),1)
    return vc/np.maximum(n_[:,None],1), vo/np.maximum(n_[:,None],1)

def graph(F,nv):
    E=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0)
    a=np.concatenate([E[:,0],E[:,1]]); b=np.concatenate([E[:,1],E[:,0]]); ei=np.concatenate([np.arange(len(E))]*2)
    o=np.argsort(a,kind='stable'); a,b,ei=a[o],b[o],ei[o]
    ptr=np.zeros(nv+1,np.int64); np.add.at(ptr,a+1,1); ptr=np.cumsum(ptr)
    return E,ptr,b,ei

def gegenfarbe(c):
    L=c@np.array([.299,.587,.114]); A=c[:,0]-c[:,1]; B=.5*(c[:,0]+c[:,1])-c[:,2]
    return np.stack([L,1.2*A,1.2*B],1)

def dijkstra(ptr,nb,wd,quellen,erlaubt=None):
    """Mehrfach-Quellen-Dijkstra; quellen = [(etikett, punkte), ...] (frueher genannte haben Vorrang)."""
    nv=len(ptr)-1; dist=[math.inf]*nv; lab=[-1]*nv; h=[]
    for l,ids in quellen:
        for i in np.asarray(ids,np.int64).tolist():
            if dist[i]>0: dist[i]=0.; lab[i]=l; h.append((0.,i))
    heapq.heapify(h); P=ptr.tolist(); N=nb.tolist(); Wd=wd.tolist(); erl=None if erlaubt is None else erlaubt.tolist()
    while h:
        d,i=heapq.heappop(h)
        if d>dist[i]: continue
        li=lab[i]
        for k in range(P[i],P[i+1]):
            j=N[k]
            if erl is not None and not erl[j]: continue
            nd=d+Wd[k]
            if nd<dist[j]: dist[j]=nd; lab[j]=li; heapq.heappush(h,(nd,j))
    return np.array(lab),np.array(dist)

def bereiche(co,F,vc,vo,log):
    """Punktbereiche: haar, haut (ohne Netzstoff), netz (Netzstoff ueber der Brust), tuch (Seitentuecher)."""
    nv=len(co); x,y,z=co.T; H,S,V=hsv(vc); met=vo[:,2]
    E,ptr,nb,ei=graph(F,nv)
    lg=np.linalg.norm(co[E[:,0]]-co[E[:,1]],axis=1); g=gegenfarbe(vc); cd=np.linalg.norm(g[E[:,0]]-g[E[:,1]],axis=1)
    eins=lg[ei]; wd=(lg*(1+40*cd))[ei]
    # Haare: Flutung vom Scheitel und vom Hinterkopf durch haarfarbene Punkte (blau/violett, kuehle Glanzlichter)
    hl=((H>=185)&(H<=300)&(S>=.06)&(V>=.10))|((S<.25)&(V>=.65)&(vc[:,2]>=vc[:,0]))
    augen=(z>1.57)&(z<1.625)&(y<-.15)&(np.abs(x+.013)<.095)
    hl&=~(augen&~((H>=185)&(H<235)&(S>=.20)))
    hals=(z>1.43)&(z<1.505)&(np.abs(x+.01)<.08)&(y<0)
    hl&=~(hals&~((H>=200)&(H<240)&(S>=.30)))
    q1=np.where(hl&(z>1.69))[0]; q2=np.where(hl&(y>.14)&(z>.95)&(z<1.55)&(np.abs(x)<.25))[0]
    lab,_=dijkstra(ptr,nb,eins,[(1,q1),(1,q2)],erlaubt=hl); haar=lab==1
    log('BEREICH Haare',int(haar.sum()),'unter z .7:',int((haar&(z<.7)).sum()))
    # Haut samt Netzstoff: Flutung von Haut-Keimen durch hautfarbene Punkte (auch blaeuliche Schatten am Ruecken)
    hautf=((((H<28)|(H>=335))&(S>=.05)&(S<=.55))|((H>=290)&(H<335)&(S>=.05)&(S<=.45)&(y>-.03)))&(V>=.30)&(met<.35)&~haar&(z>=.84)
    hautf&=~((z<1.0)&(V<.55)); hautf&=~((np.abs(x)<.09)&(y<-.12)&(z>.95)&(z<1.24)&(V<.5))
    hell=hautf&(V>=.78)&(S<=.40)
    zonen=(hell&(z>1.36)&(z<1.62)&(np.abs(x)>.13))|(hell&(z>1.53)&(z<1.62))|(hautf&(z>.84)&(z<1.20)&(np.abs(x)>.06)&(np.abs(x)<.24)&(y<-.04)&(V>=.70))|(hautf&(y>.04)&(z>1.0)&(z<1.42)&(np.abs(x)<.16))
    lh,_=dijkstra(ptr,nb,eins,[(1,np.where(zonen)[0])],erlaubt=hautf); hautall=lh==1
    br=(z>1.24)&(z<1.42)&(np.abs(x)<.2)&hautall; sp=[]
    for s_ in (1,-1):
        m=br&(x*s_>.02)
        if m.any(): i=np.where(m)[0][np.argmin(y[m])]; sp.append(co[i])
    nah=np.zeros(nv,bool)
    for p in sp: nah|=np.linalg.norm(co-p,axis=1)<.025
    q_netz=np.where(hautall&nah)[0]; q_haut=np.where(hautall&zonen&~nah)[0]
    # Netzstoff gegen Haut: Kosten vor allem aus dem Helligkeitssprung
    dV=np.abs(V[E[:,0]]-V[E[:,1]]); wn=(lg*(1+40*cd+120*dV))[ei]
    ln,_=dijkstra(ptr,nb,wn,[(1,q_netz),(0,q_haut)],erlaubt=hautall)
    nz=(ln==1).astype(float); m_=hautall.astype(float)
    for _ in range(6):
        acc=np.zeros(nv); cnt=np.zeros(nv)
        w_=m_[E[:,1]]; np.add.at(acc,E[:,0],nz[E[:,1]]*w_); np.add.at(cnt,E[:,0],w_)
        w_=m_[E[:,0]]; np.add.at(acc,E[:,1],nz[E[:,0]]*w_); np.add.at(cnt,E[:,1],w_)
        nz=np.where(hautall,((nz+acc)/(1+cnt)>.5).astype(float),0.)
    netz=nz>.5; haut=hautall&~netz
    log('BEREICH Haut',int(haut.sum()),'Netzstoff',int(netz.sum()),'Brustspitzen',[np.round(p,3).tolist() for p in sp])
    # Seitentuecher: Flutung von blauen Punkten unten durch blau/lavendel/weiss (kein Gold, kein Dunkel, keine Haut)
    tf=~haar&~hautall&(V>=.20)&(((H>=185)&(H<=300)&(S>=.06))|(S<.25)&(V>=.45))&~((met>.4)&(S>=.08))
    qt=np.where(tf&(z<.70)&(z>.30)&(np.abs(x)>.08))[0]
    lt,_=dijkstra(ptr,nb,eins,[(1,qt)],erlaubt=tf&(z<1.08)); tuch=lt==1
    log('BEREICH Tuch',int(tuch.sum()),'Keime',len(qt))
    zone=(np.abs(x)>.12)&(np.abs(x)<.5)&(z>.35)&(z<1.05)&~haar&~hautall
    farbe_ok=(((H>=185)&(H<=300)&(S>=.06))|(S<.25)&(V>=.45)); metall=(met>.4)&(S>=.08)
    print('ZONE',int(zone.sum()),'tf',int((zone&tf).sum()),'tuch',int((zone&tuch).sum()),'V<.2',int((zone&(V<.2)).sum()),'farbe nein',int((zone&~farbe_ok&(V>=.2)).sum()),'metall',int((zone&metall&farbe_ok).sum()))
    m=zone&~farbe_ok&(V>=.2)
    print('FARBE-NEIN H',np.histogram(H[m],bins=[0,20,30,40,50,60,90,185,300,361])[0].tolist(),'S med %.2f V med %.2f'%(np.median(S[m]),np.median(V[m])))
    m2=zone&tf&~tuch
    print('TF ohne Tuch',int(m2.sum()),'z',np.percentile(z[m2],[5,50,95]).round(2).tolist() if m2.any() else '-','x',np.percentile(x[m2],[5,50,95]).round(2).tolist() if m2.any() else '-')
    for sx in (1,-1):
        mm=zone&(x*sx>0)&(z>.42)&(z<.75)&(S<.25)&(V>.6)
        if mm.any(): print('HELL seite',sx,int(mm.sum()),'mitte',co[mm].mean(0).round(3).tolist(),'tf',int(tf[mm].sum()),'tuch',int(tuch[mm].sum()),'H med %.0f S %.2f V %.2f met %.2f'%(np.median(H[mm]),np.median(S[mm]),np.median(V[mm]),np.median(met[mm])))
    return haar,haut,netz,tuch,dict(E=E,ptr=ptr,nb=nb,ei=ei,wd=wd)

def rahmen(n):
    n=np.asarray(n,float); n=n/np.linalg.norm(n); a=np.array([0,0,1.]) if abs(n[2])<.9 else np.array([1.,0,0])
    t1=np.cross(n,a); t1/=np.linalg.norm(t1); t2=np.cross(n,t1); return t1,t2

def voxel_box(P,vox,werte):
    """3x3x3-Kastensummen je Punkt in einem duenn besetzten Gitter (Kantenlaenge vox)."""
    g=np.floor(P/vox).astype(np.int64); g-=g.min(0)-1; dims=g.max(0)+2
    key=(g[:,0]*dims[1]+g[:,1])*dims[2]+g[:,2]
    uk,inv=np.unique(key,return_inverse=True); n=len(uk)
    S=[np.bincount(inv,weights=w,minlength=n) for w in werte]; T=[np.zeros(n) for _ in werte]
    for a in (-1,0,1):
        for b in (-1,0,1):
            for c in (-1,0,1):
                nk=uk+(a*dims[1]+b)*dims[2]+c; pos=np.minimum(np.searchsorted(uk,nk),n-1); ok=uk[pos]==nk
                for t,s_ in zip(T,S): t[ok]+=s_[pos[ok]]
    return [t[inv] for t in T]

def schiebe_fuellen(P,A,gueltig,vox0=.002,stufen=6,wmin=4.):
    """Push-Pull-Fuellung im Raum: ungueltige Punkte bekommen das Mittel gueltiger Nachbarn, feine Wuerfel vor groben."""
    A=np.asarray(A,float); w=gueltig.astype(float); res=None
    for l in range(stufen-1,-1,-1):
        out=voxel_box(P,vox0*2**l,[w]+[A[:,k]*w for k in range(A.shape[1])])
        W=out[0]; avg=np.stack(out[1:],1)/np.maximum(W[:,None],1e-9)
        if res is None: res=np.where(W[:,None]>0,avg,A[gueltig].mean(0) if gueltig.any() else A.mean(0))
        else: a=np.clip(W/wmin,0,1)[:,None]; res=a*avg+(1-a)*res
    return np.where(gueltig[:,None],A,res)

def teile_voxel(P,maske,vox=.004):
    """Zusammenhaengende Teile einer Texelmaske (Nachbarschaft ueber Voxel), als Indexlisten."""
    ids=np.where(maske)[0]
    if not len(ids): return []
    g=np.floor(P[ids]/vox).astype(np.int64); g-=g.min(0)-1; dims=g.max(0)+2
    key=(g[:,0]*dims[1]+g[:,1])*dims[2]+g[:,2]; uk,inv=np.unique(key,return_inverse=True); n=len(uk)
    par=np.arange(n)
    def find(a):
        r=a
        while par[r]!=r: r=par[r]
        while par[a]!=r: par[a],a=r,par[a]
        return r
    for a in (0,1):
        for b in (-1,0,1):
            for c in (-1,0,1):
                if (a,b,c)<=(0,0,0): continue
                nk=uk+(a*dims[1]+b)*dims[2]+c; pos=np.minimum(np.searchsorted(uk,nk),n-1); ok=np.where(uk[pos]==nk)[0]
                for i,j in zip(ok.tolist(),pos[ok].tolist()):
                    ri,rj=find(i),find(j)
                    if ri!=rj: par[ri]=rj
    wur=np.array([find(i) for i in range(n)])[inv]
    o=np.argsort(wur,kind='stable'); grenzen=np.flatnonzero(np.diff(wur[o]))+1
    return [ids[t] for t in np.split(o,grenzen)]

def box2(A,r=2):
    c_=np.cumsum(np.cumsum(np.pad(A,((r+1,r),(r+1,r))),0),1); return c_[2*r+1:,2*r+1:]-c_[:-2*r-1,2*r+1:]-c_[2*r+1:,:-2*r-1]+c_[:-2*r-1,:-2*r-1]

def seg_d(px,py,ax,ay,bx,by):
    dx,dy=bx-ax,by-ay; t=np.clip(((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy+1e-12),0,1); return np.hypot(px-ax-t*dx,py-ay-t*dy)

def umfaerben(co,no,F,UVt,C1,O1,N1,log,nur_bereiche=False,info_aus=None):
    nv=len(co); TH,TW=C1.shape[:2]; rng=np.random.default_rng(7)
    vc,vo=punktfarben(F,UVt,C1,O1,nv)
    haar,haut,netz,tuch,info=bereiche(co,F,vc,vo,log)
    if nur_bereiche: return haar,haut,netz,tuch,vc
    ry,rx,rt,rb=raster(UVt,TW,TH)
    key=ry.astype(np.int64)*TW+rx; _,first=np.unique(key,return_index=True); ry,rx,rt,rb=ry[first],rx[first],rt[first],rb[first]
    Pt=(rb[:,:,None]*co[F[rt]]).sum(1); Nt=(rb[:,:,None]*no[F[rt]]).sum(1); Nt/=np.maximum(np.linalg.norm(Nt,axis=1,keepdims=True),1e-9)
    cT=C1[ry,rx,:3].astype(np.float64); oT=O1[ry,rx,:3].astype(np.float64); nT=N1[ry,rx,:3].astype(np.float64)
    xt,yt,zt=Pt.T; n=len(cT); log('TEXEL',n)
    def bw(m): return (rb*m[F[rt]].astype(float)).sum(1)
    wH,wS,wN,wT=bw(haar),bw(haut),bw(netz),bw(tuch); wR=np.clip(1-wH-wS-wN-wT,0,1)
    def klassen():
        H,S,V=hsv(cT); Y=cT@np.array([.299,.587,.114]); met=oT[:,2]
        gold=((H>=22)&(H<=62)&(S>=.22)&(V>=.50))|((met>.4)&(H>=15)&(H<=70)&(S>=.15)&(V>=.35))
        dunkel=((V<.30)|((V<.55)&(S>=.25)&((H<40)|(H>300))))&~gold
        rot=((H<15)|(H>335))&(S>=.45)&(V>=.30)&~dunkel
        blau=(H>=185)&(H<265)&(S>=.15)&~dunkel&~gold
        viol=(H>=265)&(H<=335)&(S>=.12)&~dunkel&~gold&~rot
        lab=np.full(n,5,np.int8); lab[viol]=4; lab[blau]=2; lab[rot]=3; lab[dunkel]=6; lab[gold]=1
        return lab,H,S,V,Y,met
    lab,H,S,V,Y,met=klassen()
    rest=wR>.5
    # --- Wolke auf dem Mittelteil des Anzugs ausfuellen ---
    panel=rest&(np.abs(xt)<.11)&(yt<-.08)&(zt>.92)&(zt<1.30)&(lab!=1)
    pv=voxel_box(Pt[panel],.015,[np.ones(panel.sum()),V[panel]]); mV=pv[1]/np.maximum(pv[0],1)
    motiv_p=np.zeros(n,bool); motiv_p[np.where(panel)[0][(V[panel]>mV+.04)&(S[panel]<.45)]]=True
    # Rand des Motivs mitnehmen (Umrisse), dann aus dem dunklen Stoff ringsum fuellen
    if motiv_p.any():
        ip=np.where(panel)[0]; d_=voxel_box(Pt[ip],.002,[motiv_p[ip].astype(float)])[0]; motiv_p[ip[d_>0]]=True
        f_=schiebe_fuellen(Pt[ip],np.concatenate([cT[ip],oT[ip],nT[ip]],1),~motiv_p[ip],vox0=.002,stufen=6)
        cT[ip],oT[ip],nT[ip]=f_[:,:3],f_[:,3:6],f_[:,6:9]
    log('ANZUG-WOLKE Texel',int(motiv_p.sum()))
    # --- Ranken auf den Aermeln: duenne Goldlinien ausfuellen, breite Borten bleiben (werden Silber) ---
    aerm=rest&~(wT>.5)&(zt>.72)&(zt<1.38)&(np.abs(xt)>.22)
    ia=np.where(aerm)[0]; G=(lab[ia]==1)|(((H[ia]<45)&(S[ia]>=.18)&(V[ia]>=.45))&(lab[ia]!=6))
    bx_=voxel_box(Pt[ia],.0021,[np.ones(len(ia)),G.astype(float)]); kern=G&(bx_[1]>=.90*bx_[0])
    dick=voxel_box(Pt[ia],.0021,[kern.astype(float)])[0]>0
    ranke=G&~dick
    if ranke.any():
        f_=schiebe_fuellen(Pt[ia],np.concatenate([cT[ia],oT[ia],nT[ia]],1),~G,vox0=.0016,stufen=6)
        rr=ia[ranke]; cT[rr],oT[rr],nT[rr]=f_[ranke,:3],f_[ranke,3:6],f_[ranke,6:9]
    motiv_a=np.zeros(n,bool); motiv_a[ia[ranke]]=True
    log('ARMEL-RANKEN Texel',int(ranke.sum()),'Borten bleiben',int((G&dick).sum()))
    # Huefte: dunkle Male auf der Haut (Schatten und Kordeln der entfernten Quasten) aus der Haut ringsum fuellen
    hz=(wS>.5)&(zt>.86)&(zt<1.22)&(np.abs(xt)>.03)&(np.abs(xt)<.26)&(yt<-.04)
    ih=np.where(hz)[0]; nmal=0
    if len(ih):
        mal=np.zeros(len(ih),bool)
        for vx_,dv_,ds_ in ((.003,.035,.05),(.006,.05,.07),(.010,.08,.10)):
            b_=voxel_box(Pt[ih],vx_,[np.ones(len(ih)),V[ih],S[ih]]); mv=b_[1]/np.maximum(b_[0],1); ms=b_[2]/np.maximum(b_[0],1)
            mal|=(V[ih]<mv-dv_)|(S[ih]>ms+ds_)
        mal=voxel_box(Pt[ih],.0012,[mal.astype(float)])[0]>0
        if mal.any():
            f_=schiebe_fuellen(Pt[ih],cT[ih],~mal,vox0=.0015,stufen=7); cT[ih[mal]]=f_[mal]; nmal=int(mal.sum())
    log('HUEFTE Male gefuellt',nmal)
    # Huefte: Rillen der Kordeln stecken in Normalkarte und ORM -> Haut dort glatt (kein Relief im Licht)
    hz2=(wS>.5)&(zt>.84)&(zt<1.26)&(np.abs(xt)<.28)&(yt<.03)
    i2=np.where(hz2)[0]
    if len(i2):
        A_=np.concatenate([nT[i2],oT[i2]],1)
        for _ in range(2):
            b_=voxel_box(Pt[i2],.004,[np.ones(len(i2))]+[A_[:,k] for k in range(6)]); A_=np.stack([b_[k+1]/np.maximum(b_[0],1) for k in range(6)],1)
        nT[i2]=A_[:,:3]; oT[i2]=A_[:,3:]
    log('HUEFTE Relief geglaettet',len(i2))
    lab,H,S,V,Y,met=klassen()
    # --- Zielfarben ---
    T_silber=np.clip(.22+.80*Y**.95,0,1)[:,None]*np.array([.93,.96,1.0])
    hb=(wH>.5)&(lab!=1); ylo,yhi=np.percentile(Y[hb],[2,99]) if hb.any() else (.2,.9)
    fH=.20+.77*np.clip((Y-ylo)/(yhi-ylo),0,1)**1.15
    T_haar=fH[:,None]*mix(np.array([.70,.79,.96]),np.array([.95,.975,1.0]),fH)
    T_eis=hsv2rgb(np.full(n,200.),.45,np.clip(.45+.5*V,0,1))
    T_lav=hsv2rgb(np.full(n,208.),np.clip(S*.55,0,.3),np.clip(V*1.05,0,1))
    yn=np.clip(Y*1.02,0,1); T_weiss=yn[:,None]*mix(np.array([.84,.91,1.0]),np.array([.97,.985,1.0]),yn)
    T_blau=hsv2rgb(np.full(n,203.),np.clip(.20+.35*S,0,.45),np.clip(.40+.60*V,0,1))
    l_=np.clip((V-.03)/.5,0,1)
    # Struempfe: graue/violette Glanzstellen gehoeren zum Strumpf (sonst helle Flecken im Eisblau)
    strumpf=(zt>.18)&(zt<.87)&(wT<.5)&(wH<.5)&(wS<.5)&((lab==6)|(((lab==5)|(lab==4))&(V<.6)))
    lab[strumpf]=6
    ib_=np.where(((zt<.92)&(lab==6))|strumpf)[0]
    if len(ib_):
        ls_=l_[ib_]
        for _ in range(2):
            b_=voxel_box(Pt[ib_],.005,[np.ones(len(ib_)),ls_]); ls_=b_[1]/np.maximum(b_[0],1)
        l_[ib_]=.30+.70*ls_
    nacht=hsv2rgb(np.full(n,222.),.62,.05+.42*l_); eis=hsv2rgb(np.full(n,200.),.32,.60+.36*l_)
    sb=np.clip((.93-zt)/.80,0,1)**1.1; T_dunkel=mix(nacht,eis,sb)
    belegt=np.zeros((TH,TW),np.float32); belegt[ry,rx]=1; nb2=np.maximum(box2(belegt)[ry,rx],1)
    def weich(m): M=np.zeros((TH,TW),np.float32); M[ry,rx]=m; return box2(M)[ry,rx]/nb2
    wk={k:weich(lab==k) for k in range(1,7)}
    T_rest=wk[1][:,None]*T_silber+wk[2][:,None]*T_blau+wk[3][:,None]*T_eis+wk[4][:,None]*T_lav+wk[5][:,None]*T_weiss+wk[6][:,None]*T_dunkel
    # hautfarbene Texel ausserhalb der Haut (Borten, Ranken-Reste) -> Silber
    beige=(H>=28)&(H<50)&(S>=.12)&(V>=.45)&(lab==5)
    hautrest=((H<28)|(H>335))&(S>=.06)&(S<.45)&(V>=.55)&(lab==5)
    T_rest=np.where(beige[:,None],T_silber,np.where(hautrest[:,None],cT,T_rest))
    kasten=(zt>1.55)&(zt<1.66)&(yt<-.12)&(np.abs(xt+.013)<.10)&(wH<.5)
    streuhaar=((lab==2)|(lab==4))&(zt>1.10)&~kasten&~panel&((np.abs(xt)<.2)|(zt>1.38))
    T_rest=np.where(streuhaar[:,None],T_haar,T_rest)
    # Ruecken zwischen den Haaren: blaeuliche Hautschatten behalten
    ruecken=(yt>0)&(zt>1.05)&(zt<1.47)&(np.abs(xt)<.17)&(S<.40)&(lab!=1)
    T_rest=np.where(ruecken[:,None],cT,T_rest)
    # Mittelteil des Anzugs: alles ausser Silber wird nachtblauer Stoff
    T_panel=hsv2rgb(np.full(n,222.),.62,.05+.42*l_)
    hell_haut=((H<45)|(H>335))&(S<.5)&(V>=.45)
    T_rest=np.where((panel&~hell_haut)[:,None],T_panel,T_rest)
    if panel.any(): oT[panel]=np.median(oT[panel&~motiv_p],0) if (panel&~motiv_p).any() else oT[panel]
    # Haare
    T_h=wk[1][:,None]*T_silber+(1-wk[1])[:,None]*T_haar
    # Haut: Hauttoene bleiben, Haar-Blau am Haaransatz wird Haar, sonst wie Rest
    hton=((H<45)|(H>290))&(S<.62)&(V>=.22)&(lab!=1)
    T_s=np.where(hton[:,None],cT,T_rest)
    # Netzstoff ueber der Brust -> nachtblauer Stoff mit Glanz
    nb_=(wN>.5)&hton
    if nb_.any(): vlo,vhi=np.percentile(V[nb_],[2,98])
    else: vlo,vhi=.3,.8
    ln_=np.clip((V-vlo)/max(vhi-vlo,1e-3),0,1)
    T_netz=hsv2rgb(np.full(n,223.),np.clip(.60-.18*ln_,0,1),.10+.42*ln_**1.15)
    T_n=np.where(((lab!=1)&~((S<.14)&(V>.72)&((H>180)|(S<.07))))[:,None],T_netz,T_rest)
    # Seitentuecher: Verlauf weiss (oben) -> eisblau (unten), Schattierung aus der Helligkeit je Stoffklasse
    tb=(wT>.5)&(lab!=1)
    wt_=np.clip((.42-S)/.27,0,1)
    if tb.any():
        Yb=np.median(Y[tb&(wt_<.1)]) if (tb&(wt_<.1)).any() else .5; Yw=np.median(Y[tb&(wt_>.9)]) if (tb&(wt_>.9)).any() else .85
    else: Yb,Yw=.5,.85
    sh=Y/np.maximum(Yb+(Yw-Yb)*wt_,1e-3)
    it=np.where(tb)[0]
    if len(it):
        shi=np.clip(sh[it],.3,1.6)
        for _ in range(3):
            b_=voxel_box(Pt[it],.002,[np.ones(len(it)),shi]); shi=b_[1]/np.maximum(b_[0],1)
        sh[it]=1+.6*(shi-1)
        blau_t=wt_[it]<.12
        om=np.median(oT[it[blau_t]],0) if blau_t.any() else np.array([1,.8,0])
        oT[it]=om
    tz=np.clip((1.00-zt)/.48,0,1)**.85
    grad=mix(np.array([.95,.97,1.0]),np.array([.58,.76,.96]),tz)
    T_t=grad*np.clip(sh*.96,.30,1.12)[:,None]
    T_t=wk[1][:,None]*T_silber+(1-wk[1])[:,None]*T_t
    log('TUCH Texel',int(tb.sum()),'Yb %.2f Yw %.2f'%(Yb,Yw))
    out=wR[:,None]*T_rest+wH[:,None]*T_h+wS[:,None]*T_s+wN[:,None]*T_n+wT[:,None]*T_t
    tz_=np.where((zt>1.15)&(zt<1.52)&(np.abs(xt)<.25)&(yt<.05))[0]
    nn_=np.zeros(n,bool)
    if len(tz_): nn_[tz_]=voxel_box(Pt[tz_],.002,[(wN[tz_]>.5).astype(float)])[0]>0
    am_netz=nn_&(wN<=.5)&(wH<.5)&((H<45)|(H>290))&(S>=.06)&(lab!=1)&~((S<.14)&(V>.72))&((V<.72)|(wS<.5))
    out[am_netz]=T_netz[am_netz]; log('AM NETZSTOFF Texel',int(am_netz.sum()))
    # --- Saeume Haut/Stoff (Huefte am Mittelteil, Brust am Netzstoff): braune Uebergangstexel klar zuordnen ---
    zs=(((zt>.86)&(zt<1.30)&(np.abs(xt)<.26)&(yt<-.04))|((zt>1.15)&(zt<1.45)&(np.abs(xt)<.25)&(yt<.05)))&(wH<.5)&(wT<.5)&(lab!=1)&~streuhaar
    iz=np.where(zs)[0]; nsaum=(0,0); dg=dict(saum_s=np.zeros(0,int),saum_h=np.zeros(0,int),saum_b=np.zeros(0,int))
    if len(iz):
        Ho_,So_,Vo_=hsv(np.clip(out[iz],0,1))
        stoff=(Ho_>=195)&(Ho_<=250)&(So_>=.28)&(Vo_<=.62)
        hautf=((Ho_<50)|(Ho_>330))&(So_>=.06)&~stoff
        braun=hautf&(Vo_<.66); gut_h=hautf&(Vo_>=.66)
        lab_s=stoff.copy()
        for _ in range(10):
            lab_s|=braun&(voxel_box(Pt[iz],.0025,[lab_s.astype(float)])[0]>0)
        band=(voxel_box(Pt[iz],.0025,[lab_s.astype(float)])[0]>0)&(stoff|hautf)
        ls=lab_s.astype(float)
        for _ in range(2):
            b_=voxel_box(Pt[iz],.0015,[(stoff|hautf).astype(float),ls])
            ls=np.where(band,(b_[1]/np.maximum(b_[0],1)>.5).astype(float),ls)
        neu_s=(ls>.5)&~stoff; neu_h=(ls<=.5)&band&~gut_h
        A_=np.concatenate([out[iz],oT[iz]],1)
        if neu_s.any():
            f_=schiebe_fuellen(Pt[iz],A_,stoff,vox0=.0015,stufen=6); out[iz[neu_s]]=f_[neu_s,:3]; oT[iz[neu_s]]=f_[neu_s,3:]
        if neu_h.any() and gut_h.any():
            f_=schiebe_fuellen(Pt[iz],A_,gut_h,vox0=.0015,stufen=6); out[iz[neu_h]]=f_[neu_h,:3]; oT[iz[neu_h]]=f_[neu_h,3:]
        nsaum=(int(neu_s.sum()),int(neu_h.sum())); dg=dict(saum_s=iz[neu_s],saum_h=iz[neu_h],saum_b=iz[braun&~neu_s&~neu_h])
    log('SAEUME Stoff/Haut neu (Stoff, Haut)',nsaum)
    kragen=((zt>1.43)&(zt<1.505)&(np.abs(xt+.01)<.08)&(yt<0)&(wH<.5)&~((wS>.5)&(V>=.55)))|((zt>1.395)&(zt<=1.47)&(np.abs(xt+.01)<.075)&(yt<-.05)&(wH<.5)&(lab!=1))
    out[kragen]=T_netz[kragen]; log('HALSBAND Texel',int(kragen.sum()))
    kopf_rot=(lab==3)&(zt>1.50)&(wH<.5); out[kopf_rot]=cT[kopf_rot]; log('KOPF Rot behalten',int(kopf_rot.sum()))
    # Augen: Iris violett -> eisblau
    ik=np.where(kasten)[0]; flaeche=np.zeros(n,bool)
    if len(ik):
        gb=np.floor(Pt[ik][:,[0,2]]/.0015).astype(np.int64); gb-=gb.min(0); kb=gb[:,0]*100000+gb[:,1]
        uk,inv=np.unique(kb,return_inverse=True); ymx=np.full(len(uk),-9.); np.maximum.at(ymx,inv,yt[ik]); flaeche[ik]=yt[ik]>ymx[inv]-.0025
    vorn_haar=kasten&~flaeche&((lab==2)|(lab==4)|(lab==5))
    out[vorn_haar]=T_haar[vorn_haar]
    roh=kasten&flaeche&(S>=.10)&(H>=235)&(H<=330)
    # Iris nur in den Augenoeffnungen: Ellipsen um die Augenmitten (dichteste satte Iris-Texel je Seite).
    # Helle, blasse Violett-Toene drumherum sind Hautschatten unter dem Pony (wurden sonst cyan).
    satt=roh&(S>=.35)&(V<.6); AUGEN=[]
    for sd in (xt<-.013,xt>=-.013):
        m_=satt&sd
        if m_.sum()>20: AUGEN.append(np.array([np.median(xt[m_]),np.median(zt[m_])]))
    if AUGEN:
        d_=np.min([np.hypot((xt-c_[0])/.020,(zt-c_[1])/.013) for c_ in AUGEN],0)
        iris=roh&(((d_<1.0)&~((S<.22)&(V>.55)))|((d_<1.3)&(S>=.35)))
    else: iris=roh
    falsch=kasten&~iris&(((S>=.10)&(H>=185)&(H<=330))|(lab==2)|(lab==4))
    haut_f=falsch&flaeche&(wS>.5)
    out[haut_f]=hsv2rgb(np.full(int(haut_f.sum()),355.),np.clip(S[haut_f],.10,.26),V[haut_f])
    haar_f=falsch&~haut_f
    out[haar_f]=T_haar[haar_f]
    log('AUGEN Mitten',[c_.round(4).tolist() for c_ in AUGEN],'Hautschatten',int(haut_f.sum()),'Straehnenrand',int(haar_f.sum()))
    # Iris-Texel an Straehnenkanten (Flaechen an Haarpunkten oder dicht neben Haartexeln) -> Haarfarbe (sonst cyan Punkte am Straehnenrand)
    nahe_h=np.zeros(n,bool)
    if iris.any():
        reg=np.where((zt>1.54)&(zt<1.67)&(yt<-.10)&(np.abs(xt+.013)<.11))[0]
        nahe_h[reg[voxel_box(Pt[reg],.0008,[(wH[reg]>.5).astype(float)])[0]>0]]=True
    iris_rand=iris&((wH>.02)|nahe_h); out[iris_rand]=T_haar[iris_rand]; iris=iris&~iris_rand
    log('AUGEN Iris am Straehnenrand -> Haar',int(iris_rand.sum()))
    # helle, blasse Texel am Rand der Iris-Ellipse sind Augenweiss (sonst hellcyan Flecken am aeusseren Augenwinkel)
    iris_weiss=iris&(d_<9)&(V>.62)&(S<.40)&(np.min([np.hypot((xt-c_[0])/.020,(zt-c_[1])/.013) for c_ in AUGEN],0)>.70) if AUGEN else np.zeros(n,bool)
    yw_=np.clip(Y*1.05,0,1); out[iris_weiss]=(yw_[:,None]*mix(np.array([.88,.92,.98]),np.array([.98,.99,1.0]),yw_))[iris_weiss]; iris=iris&~iris_weiss
    log('AUGEN helle Randtexel -> Augenweiss',int(iris_weiss.sum()))
    if iris.any(): log('IRIS Lage z',np.percentile(zt[iris],[2,50,98]).round(3).tolist(),'x',np.percentile(xt[iris],[2,50,98]).round(3).tolist(),'y',np.percentile(yt[iris],[2,50,98]).round(3).tolist())
    if iris.any():
        Vi=V[iris]; T_a=hsv2rgb(212-22*np.clip((Vi-.3)/.6,0,1),np.clip(S[iris]*1.15,.18,.85),np.clip(Vi*1.05,0,1))
        out[iris]=T_a
    log('AUGEN Iris-Texel',int(iris.sum()))
    # --- Rumpf aufraeumen: klare Grenze Anzug/Haut, Flecken weg, Brustschalen nachtblau, feine Silberkanten ---
    Ho,So,Vo=hsv(np.clip(out,0,1))
    koerper=(wH<.5)&(wT<.5)
    suit_all=koerper&(Ho>=195)&(Ho<=250)&(So>=.40)&(Vo<=.62)
    skin_all=koerper&((Ho<50)|(Ho>330))&(So>=.06)&~suit_all&(lab!=1)
    Dm=(zt>.84)&(zt<1.53)&koerper&(np.abs(xt)<np.where(zt>1.25,.25,.27))&~iris
    iD=np.where(Dm)[0]; PD=Pt[iD]; xd,yd,zd=PD.T
    s0=suit_all[iD]; k0=skin_all[iD]; lb=lab[iD]; vo=Vo[iD]; so=So[iD]
    hellD=((lb==1)|(lb==5)|(lb==4)|(lb==2)|((so<.18)&(vo>.5)))&~s0&~k0
    schale=hellD&(zd>1.19)&(zd<1.42)&(yd<-.17)&(np.abs(xd)<.18)&((zd>1.26)|(yd<-.25))
    nah_haut=voxel_box(PD,.0015,[k0.astype(float)])[0]>0
    frag=hellD&~schale&nah_haut&(zd>.97)&(zd<1.30)&(np.abs(xd)<.20)&(yd<-.04)
    nah_haut4=voxel_box(PD,.002,[k0.astype(float)])[0]>0
    band=(voxel_box(PD,.003,[k0.astype(float)])[0]>0)&(voxel_box(PD,.003,[s0.astype(float)])[0]>0)
    ruecken_D=(yd>.02)&(zd>1.05)&(zd<1.47)&(np.abs(xd)<.17)
    schutz=(zd<.97)|((np.abs(xd)>.19)&(zd>1.28)&hellD)|((wH[iD]>.05)&~k0&~s0)|ruecken_D
    # alte Goldpaspeln auf dem Anzug (V-Linien) werden Anzug; die neue feine Silberkante kommt an den Rand
    paspel=(lb==1)&(zd<1.45)&(np.abs(xd)<.20)&~schale&~schutz
    # kleine helle Reste (Fetzen an den Raendern) stimmen mit, grosse helle Teile (Aermel, Schmuck) bleiben
    klein_hell=np.zeros(len(iD),bool)
    for t_ in teile_voxel(PD,hellD&~schutz&~schale&~paspel,.002):
        if len(t_)<4000: klein_hell[t_]=True
    L=np.full(len(iD),-1.); L[(~schutz)&band]=.5; L[klein_hell]=.5; L[(s0|schale|paspel)&~schutz]=1.; L[k0&~schutz]=0.; L[frag]=.5
    # Inseln (ueber den ganzen Koerper zusammenhaengend gerechnet): kleine Anzugstuecke auf Haut -> Haut, kleine Hautstuecke im Anzug -> Anzug
    posD=np.full(n,-1,np.int64); posD[iD]=np.arange(len(iD)); ninsel=[0,0]
    for k_,(mall,ziel) in enumerate(((suit_all,0.),(skin_all,1.))):
        for t_ in teile_voxel(Pt,mall,.002):
            if len(t_)<1500:
                q_=posD[t_]; q_=q_[q_>=0]; q_=q_[~schutz[q_]]
                if len(q_): L[q_]=ziel; ninsel[k_]+=len(q_)
    stimm=L>=0
    # Grenze glaetten ueber das Netz (geodaetisch, keine Bruecken ueber Spalten): Anteil Anzug je Punkt, 8 Runden mitteln
    FD=F[rt[iD]]; rbD=rb[iD]; w_=np.where(stimm,1.,0.)[:,None]*rbD
    num=np.zeros(nv); den=np.zeros(nv)
    np.add.at(num,FD.ravel(),(w_*np.where(stimm,L,0.)[:,None]).ravel()); np.add.at(den,FD.ravel(),w_.ravel())
    kn=den>1e-6; fv=np.where(kn,num/np.maximum(den,1e-9),.5)
    E_=graph(F,nv)[0]; ka_=kn.astype(float); zv=co[:,2]
    nit=np.where(zv>1.22,150,np.where(zv>.97,25,4))
    for it_ in range(150):
        acc=np.zeros(nv); cnt=np.zeros(nv)
        np.add.at(acc,E_[:,0],fv[E_[:,1]]*ka_[E_[:,1]]); np.add.at(cnt,E_[:,0],ka_[E_[:,1]])
        np.add.at(acc,E_[:,1],fv[E_[:,0]]*ka_[E_[:,0]]); np.add.at(cnt,E_[:,1],ka_[E_[:,0]])
        fv=np.where(kn&(it_<nit),(fv+acc)/(1+cnt),fv)
    Lt=(rbD*fv[FD]).sum(1)
    L=np.where(stimm,(Lt>.5).astype(float),L)
    anz=stimm&(L>.5); hau=stimm&(L<.5)
    # Farben: Anzug aus gutem Nachtblau fuellen und glaetten
    gut_a=anz&s0&~schale
    A_=np.concatenate([out[iD],oT[iD]],1)
    if gut_a.any():
        f_=schiebe_fuellen(PD,A_,gut_a,vox0=.0015,stufen=7); neu=anz&~gut_a
        A_[neu]=f_[neu]
        ia_=np.where(anz)[0]; c_=A_[ia_,:3]
        for _ in range(2):
            b_=voxel_box(PD[ia_],.003,[np.ones(len(ia_)),c_[:,0],c_[:,1],c_[:,2]]); c_=np.stack([b_[k]/np.maximum(b_[0],1) for k in (1,2,3)],1)
        A_[ia_,:3]=.35*A_[ia_,:3]+.65*c_
        A_[anz,3:]=np.median(oT[iD][gut_a],0)
    # Haut: Flecken (braun, dunkelblau, zu dunkel) aus guter Haut ringsum fuellen
    log('RUMPF Haut S-Verteilung',np.percentile(so[hau],[50,90,95,98]).round(3).tolist(),'S>.33',int((hau&(so>.33)).sum()),'von',int(hau.sum()))
    gut_h=hau&k0&(vo>=.62)&(so>=.08)&(so<=.33)&((Ho[iD]<45)|(Ho[iD]>335))
    nfleck=0
    if gut_h.any():
        b_=voxel_box(PD,.004,[gut_h.astype(float),np.where(gut_h,vo,0.)]); mv=b_[1]/np.maximum(b_[0],1)
        gelb_=hau&(zd>1.30)&(Ho[iD]>=24)&(Ho[iD]<60)&(so>.15)
        log('RUMPF Haut H-Verteilung',np.percentile(Ho[iD][hau&(Ho[iD]<90)],[10,50,90,98]).round(1).tolist(),'gelbliche Haut oben',int(gelb_.sum()))
        fleck=hau&(~gut_h|(vo<mv-.07)|gelb_); gh2=hau&~fleck
        f_=schiebe_fuellen(PD,A_,gh2,vox0=.0015,stufen=7); A_[fleck]=f_[fleck]; nfleck=int(fleck.sum())
    A_[hau,4]=.38; A_[hau,5]=0.
    # feine Silberkante (Abstand zum naechsten Texel der anderen Seite, KD-Baum): Anzugrand zur Haut und rund um die Brustschalen
    def abstand(Pq,Pz):
        if not len(Pq) or not len(Pz): return np.full(len(Pq),9.)
        t=kdtree.KDTree(len(Pz))
        for j,p in enumerate(Pz.tolist()): t.insert(p,j)
        t.balance(); return np.array([t.find(p)[2] for p in Pq.tolist()])
    SILB=np.array([.80,.85,.92]); a_k=np.zeros(len(iD))
    nahA=voxel_box(PD,.002,[anz.astype(float)])[0]>0; nahH=voxel_box(PD,.002,[hau.astype(float)])[0]>0
    q_=np.where(anz&nahH)[0]; d_=abstand(PD[q_],PD[hau&nahA]); a_k[q_]=np.clip((.0024-d_)/.0008+.5,0,1)
    nahS=voxel_box(PD,.002,[schale.astype(float)])[0]>0; nahN=voxel_box(PD,.002,[(~schale).astype(float)])[0]>0
    q_=np.where(schale&nahN)[0]; d_=abstand(PD[q_],PD[(~schale)&nahS]); a_k[q_]=np.maximum(a_k[q_],np.clip((.0016-d_)/.0007+.5,0,1))
    A_[:,:3]=A_[:,:3]*(1-a_k[:,None])+SILB*a_k[:,None]
    A_[:,4]=A_[:,4]*(1-a_k)+.28*a_k; A_[:,5]=A_[:,5]*(1-a_k)+.90*a_k
    out[iD]=A_[:,:3]; oT[iD]=A_[:,3:]
    dg.update(rumpf_iD=iD,rumpf_L=np.where(stimm,L,-1.),rumpf_schale=schale,rumpf_frag=frag,rumpf_kante=a_k,rumpf_schutz=schutz)
    log('RUMPF Texel',len(iD),'Anzug',int(anz.sum()),'Haut',int(hau.sum()),'Schalen',int(schale.sum()),'Kantenreste',int(frag.sum()),'Paspeln',int(paspel.sum()),'kleine helle Reste',int(klein_hell.sum()),'Inseln (Anzug->Haut, Haut->Anzug)',ninsel,'Flecken',nfleck,'Silberkante',int((a_k>.5).sum()))
    # ORM: Haut wie bei der Daemonin (Rauheit .38, kein Metall)
    hs_=(wS>.5)&hton&(lab!=1)&~iris; oT[hs_,1]=.38; oT[hs_,2]=0.
    # ORM: Silber etwas glatter
    oT[lab==1,1]=np.clip(oT[lab==1,1]*.85,0,1)
    hh_=wH>.5; oT[hh_,1]=np.clip(oT[hh_,1]*.85,0,1)
    # --- Schneeflocken ---
    MOTIVE=[]
    # (a) Tuch: an den alten Wolkeninseln
    if len(it):
        ws=tb&(wt_>.7)&(zt<.92)
        bl=voxel_box(Pt[it],.012,[np.ones(len(it)),(wt_[it]<.2).astype(float)]); anteil=np.zeros(n); anteil[it]=bl[1]/np.maximum(bl[0],1)
        for t_ in teile_voxel(Pt,ws&(anteil>.25),.006):
            if len(t_)<150: continue
            c_=Pt[t_].mean(0); n_=Nt[t_].mean(0); n_/=np.linalg.norm(n_); ext=float(np.sqrt(np.linalg.eigvalsh(np.cov(Pt[t_].T)).max()))
            MOTIVE.append((c_,n_,float(np.clip(1.5*ext,.018,.042)),'tuch'))
    # (b) Anzug-Mitte: eine grosse Flocke an der alten Wolke
    for t_ in teile_voxel(Pt,motiv_p,.006):
        if len(t_)<400: continue
        c_=Pt[t_].mean(0); n_=Nt[t_].mean(0); n_/=np.linalg.norm(n_); ext=float(np.sqrt(np.linalg.eigvalsh(np.cov(Pt[t_].T)).max()))
        MOTIVE.append((c_,n_,float(np.clip(1.3*ext,.02,.045)),'anzug'))
    # (c) Aermel: an den groesseren entfernten Ranken
    for t_ in teile_voxel(Pt,motiv_a,.005):
        if len(t_)<150: continue
        c_=Pt[t_].mean(0); n_=Nt[t_].mean(0); n_/=np.linalg.norm(n_); ext=float(np.sqrt(np.linalg.eigvalsh(np.cov(Pt[t_].T)).max()))
        MOTIVE.append((c_,n_,float(np.clip(1.2*ext,.015,.032)),'aermel'))
    # zu nahe Flocken zusammenlegen (die groessere bleibt)
    MOTIVE.sort(key=lambda m:-m[2]); beh=[]
    for m in MOTIVE:
        if all(np.linalg.norm(m[0]-b[0])>.8*(m[2]+b[2]) for b in beh): beh.append(m)
    MOTIVE=beh
    FARBE={'tuch':(np.array([.93,.96,1.0]),.55,.30),'anzug':(np.array([.80,.87,.96]),.9,.28),'aermel':(np.array([.56,.72,.93]),.6,.32)}
    for c_,n_,R,art in MOTIVE:
        sel=np.where((np.linalg.norm(Pt-c_,axis=1)<R*1.1)&((Nt@n_)>.3)&(lab!=1))[0]
        if not len(sel): continue
        t1,t2=rahmen(n_); d=Pt[sel]-c_; hh=d@n_; sel=sel[np.abs(hh)<.4*R]; d=Pt[sel]-c_
        rot_=rng.uniform(0,np.pi/3); u=d@t1; v=d@t2; r=np.hypot(u,v); th=np.arctan2(v,u)+rot_
        th6=np.abs(((th+np.pi/6)%(np.pi/3))-np.pi/6); px=r*np.cos(th6); py=r*np.sin(th6)
        dd=seg_d(px,py,0,0,R,0)
        for s0,l0 in ((.40,.30),(.66,.22),(.86,.10)): dd=np.minimum(dd,seg_d(px,py,s0*R,0,s0*R+l0*R*.5,l0*R*.866))
        dd=np.minimum(dd,np.abs(r*np.cos(np.pi/6-th6)-.15*R))
        wl=.05*R+.0004; al=np.clip(.5+(wl-dd)/.0011,0,1)
        fb,mt,ra=FARBE[art]; out[sel]=mix(out[sel],np.broadcast_to(fb,(len(sel),3)),al); oT[sel,2]=oT[sel,2]*(1-al)+mt*al; oT[sel,1]=oT[sel,1]*(1-al)+ra*al
    log('FLOCKEN',len(MOTIVE),{a:sum(1 for m in MOTIVE if m[3]==a) for a in ('tuch','anzug','aermel')})
    C2=C1.copy(); O2=O1.copy(); N2=N1.copy()
    C2[ry,rx,:3]=np.clip(out,0,1); O2[ry,rx,:3]=np.clip(oT,0,1); N2[ry,rx,:3]=np.clip(nT,0,1)
    bel=np.zeros((TH,TW),bool); bel[ry,rx]=True
    for _ in range(8):
        acc=np.zeros((TH,TW,9),np.float32); cnt=np.zeros((TH,TW),np.float32)
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
            sb_=np.roll(bel,(dy,dx),(0,1)); cnt+=sb_
            for j,A in enumerate((C2,O2,N2)): acc[...,3*j:3*j+3]+=np.roll(A[...,:3],(dy,dx),(0,1))*sb_[...,None]
        neu=(~bel)&(cnt>0)
        for j,A in enumerate((C2,O2,N2)): A[neu,:3]=acc[neu,3*j:3*j+3]/cnt[neu,None]
        bel|=neu
    if info_aus is not None: info_aus.update(haar=haar,haut=haut,netz=netz,tuch=tuch,flocken=len(MOTIVE),iris=int(iris.sum()),lab=lab,ry=ry,rx=rx,wR=wR,wH=wH,wS=wS,wN=wN,wT=wT,kasten=kasten,flaeche=flaeche,H=H,S=S,V=V,Pt=Pt,iris_m=iris,iris_rand=iris_rand,**dg)
    log('UMFAERBEN fertig')
    return C2,O2,N2

if __name__=='__main__':
    T0=time.time()
    def log(*a): print('[%5.1f]'%(time.time()-T0),*a,flush=True)
    arg=sys.argv[sys.argv.index('--')+1:]; VS=arg[0]; ART=arg[1] if len(arg)>1 else 'farbe'
    d=np.load(os.path.join(VS,'nachgeo.npz')); co=d['co']; no=d['no']; F=d['F']; UVt=d['UVt']
    C1=d['C1'].astype(np.float32); O1=d['O1'].astype(np.float32); N1=d['N1'].astype(np.float32); C0=d['C0'].astype(np.float32)
    log('GELADEN',len(co),C1.shape)
    if ART=='seg':
        haar,haut,netz,tuch,vc=umfaerben(co,no,F,UVt,C1,O1,N1,log,nur_bereiche=True)
        fc=.35+.5*vc
        fc[haar]=(1,.2,1); fc[haut]=(1,.62,.25); fc[netz]=(.2,.85,.3); fc[tuch]=(.1,.8,.9)
        VW=[((0,0,.9),1.9,(0,-1,0)),((0,0,.9),1.9,(0,1,0)),((0,0,.9),1.9,(1,0,0)),((0,0,.9),1.9,(-1,0,0))]
        r1=np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,560),vfarbe=fc) for m_,g_,b_ in VW],1)
        NV=[((0,-.2,1.30),.45,(0,-1,0)),((.05,-.2,1.30),.45,(.7,-1,0)),((0,.05,1.25),.55,(0,1,0)),((-.013,-.19,1.60),.12,(0,-1,0))]
        r2=[zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,420),vfarbe=fc) for m_,g_,b_ in NV[:3]]
        # Augen: Texel-Falschfarben nach Farbton (nur S>=.10)
        Hc,Sc,Vc=hsv(C1[...,:3]); D=C1[...,:3]*.5+.2
        for a_,b_,c_ in [(185,235,(0,.4,1)),(235,265,(0,1,1)),(265,295,(0,1,0)),(295,325,(1,1,0)),(325,345,(1,.5,0)),(345,361,(1,0,0)),(0,12,(1,0,.6))]:
            D[(Sc>=.10)&(Hc>=a_)&(Hc<b_)]=c_
        r2.append(zeichnen(co,F,NV[3][2],mitte=NV[3][0],groesse=NV[3][1],res=(420,420),tex=D,UVt=UVt))
        r3=np.concatenate([zeichnen(co,F,(0,-1,0),mitte=(-.013,-.19,1.60),groesse=.12,res=(420,420),tex=C1,UVt=UVt)]+[np.full((420,420,3),.82)]*3,1)
        ppm(os.path.join(VS,'seg.ppm'),np.concatenate([r1,np.concatenate(r2,1),r3],0)); log('SEG Vorschau fertig')
    if ART=='seg2':
        vc,vo=punktfarben(F,UVt,C1,O1,len(co)); H,S,V=hsv(vc); x,y,z=co.T
        E,ptr,nb,ei=graph(F,len(co)); wd=np.ones(len(nb))
        hl=((H>=185)&(H<=300)&(S>=.06)&(V>=.10))|((S<.25)&(V>=.65)&(vc[:,2]>=vc[:,0]))
        q1=np.where(hl&(z>1.69))[0]; q2=np.where(hl&(y>.14)&(z>.95)&(z<1.55)&(np.abs(x)<.25))[0]
        lab,_=dijkstra(ptr,nb,wd,[(1,q1),(1,q2)],erlaubt=hl); haar=lab==1
        log('BFS Haare',int(haar.sum()),'davon z<.7',int((haar&(z<.7)).sum()))
        fc=.35+.5*vc; fc[haar]=(1,.2,1)
        VW=[((0,0,.9),1.9,(0,-1,0)),((0,0,.9),1.9,(0,1,0)),((0,0,.9),1.9,(1,0,0)),((0,0,.9),1.9,(-1,0,0))]
        r1=np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,560),vfarbe=fc) for m_,g_,b_ in VW],1)
        # Texel-Falschfarben: hautfarbene Texel nach Helligkeit V
        Hc,Sc,Vc=hsv(C1[...,:3]); hf=((Hc<=45)|(Hc>=330))&(Sc>=.06)&(Sc<=.75)
        D=np.full(C1.shape[:2]+(3,),.55,np.float32)
        ramp=[(.0,.40,(0,0,1)),(.40,.50,(0,.6,1)),(.50,.60,(0,.8,0)),(.60,.70,(.8,.8,0)),(.70,.80,(1,.5,0)),(.80,1.01,(1,0,0))]
        for a_,b_,c_ in ramp: D[hf&(Vc>=a_)&(Vc<b_)]=c_
        NV=[((0,-.2,1.25),.5,(0,-1,0)),((.05,-.15,1.25),.5,(.8,-1,0)),((-.05,-.15,1.25),.5,(-.8,-1,0)),((0,.05,1.2),.55,(0,1,0))]
        r2=np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,420),tex=D,UVt=UVt) for m_,g_,b_ in NV],1)
        r3=np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,420),tex=C1,UVt=UVt) for m_,g_,b_ in NV],1)
        ppm(os.path.join(VS,'seg2.ppm'),np.concatenate([r1,r2,r3],0))
        for zz in (1.10,1.20,1.30):
            m=(np.abs(z-zz)<.006)&(np.abs(x)<.22)&~haar
            ang=np.degrees(np.arctan2(x[m],-(y[m]+.06))); o_=np.argsort(ang); ids=np.where(m)[0][o_]
            stp=max(1,len(ids)//28)
            print('RING z',zz,' '.join('%+.0f:%.0f/%.2f/%.2f'%(ang[o_][k],H[ids[k]],S[ids[k]],V[ids[k]]) for k in range(0,len(ids),stp)))
        log('SEG2 fertig')
    if ART=='farbe':
        C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log)
        a=np.load(os.path.join(VS,'netz.npz')); coA=a['co']; FA=a['F']; UVA=a['UVt']
        VW=[((0,0,.9),1.9,(0,-1,0)),((0,0,.9),1.9,(0,1,0)),((0,0,.9),1.9,(1,0,0)),((0,0,.9),1.9,(.62,-.78,.1))]
        rows=[np.concatenate([zeichnen(coA,FA,b_,mitte=m_,groesse=g_,res=(420,560),tex=C0,UVt=UVA),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(420,560),tex=C2,UVt=UVt)],0) for m_,g_,b_ in VW]
        ppm(os.path.join(VS,'f_ganz.ppm'),np.concatenate(rows,1))
        KV=[((-.01,-.10,1.58),.30,(0,-1,.05)),((-.013,-.19,1.595),.08,(0,-1,0)),((0,-.2,1.25),.5,(0,-1,0)),((0,.05,1.2),.6,(0,1,0)),((.30,-.12,.62),.55,(.3,-1,0)),((-.32,-.12,.62),.55,(-.3,-1,0)),((.40,-.05,1.05),.45,(1,-.4,0)),((-.40,-.05,1.05),.45,(-1,-.4,0)),
            ((-.01,-.15,1.47),.16,(0,-1,.1)),((0,-.18,1.02),.34,(0,-1,0)),((-.08,-.18,1.38),.22,(-.28,-1,.06)),((.06,-.2,1.36),.22,(.3,-1,.06))]
        rows=[np.concatenate([zeichnen(coA,FA,b_,mitte=m_,groesse=g_,res=(400,400),tex=C0,UVt=UVA),zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(400,400),tex=C2,UVt=UVt)],0) for m_,g_,b_ in KV]
        ppm(os.path.join(VS,'f_nah.ppm'),np.concatenate(rows,1))
        # Normalkarte und Metall in den Tuechern ansehen
        NM=[zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(400,400),tex=T_,UVt=UVt) for T_ in (N1,N2,O1[...,[1,1,1]],O2[...,[1,1,1]]) for m_,g_,b_ in [v for v in KV if v[0]==(0,-.18,1.02)]]
        ppm(os.path.join(VS,'f_karten.ppm'),np.concatenate(NM,1))
        np.savez(os.path.join(VS,'farbe_test.npz'),C2=C2.astype(np.float16),O2=O2.astype(np.float16),N2=N2.astype(np.float16))
        log('FARBE Vorschau fertig')
    if ART=='klassen':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        farben=np.array([[1,.6,.3],[1,.85,0],[0,.3,1],[1,0,0],[.7,0,1],[.9,.9,.9],[.15,.15,.15]])
        D=np.full(C1.shape[:2]+(3,),.5,np.float32); D[INF['ry'],INF['rx']]=farben[INF['lab']]
        M=np.full(C1.shape[:2]+(3,),.5,np.float32); m_=O1[...,2]; M[...,0]=m_; M[...,1]=m_; M[...,2]=m_
        V_=[((.05,-.05,.45),.9,(1,-.2,0)),((-.05,-.05,.45),.9,(-1,-.2,0)),((0,-.05,.45),.9,(0,-1,0))]
        r_=[np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(400,400),tex=T_,UVt=UVt) for m_,g_,b_ in V_],1) for T_ in (C2,D,M)]
        ppm(os.path.join(VS,'klassen.ppm'),np.concatenate(r_,0)); log('KLASSEN Vorschau fertig')
    if ART=='saum':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        ry,rx=INF['ry'],INF['rx']; D=C2[...,:3].copy()
        for k_,c_ in (('saum_b',(1,1,0)),('saum_s',(0,1,0)),('saum_h',(1,0,1))): D[ry[INF[k_]],rx[INF[k_]]]=c_
        V_=[((-.08,-.18,1.38),.22,(-.28,-1,.06)),((.06,-.2,1.36),.22,(.3,-1,.06)),((0,-.18,1.02),.34,(0,-1,0))]
        r_=[np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(500,500),tex=T_,UVt=UVt) for m_,g_,b_ in V_],1) for T_ in (C2[...,:3],D)]
        ppm(os.path.join(VS,'saum.ppm'),np.concatenate(r_,0)); log('SAUM Vorschau fertig')
    if ART=='augen':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        ry,rx=INF['ry'],INF['rx']; Pt=INF['Pt']; ka=INF['kasten']; fl=INF['flaeche']; H,S,V=INF['H'],INF['S'],INF['V']; lab=INF['lab']
        roh=ka&fl&(S>=.10)&(H>=235)&(H<=330)
        teile=teile_voxel(Pt,roh,.0010); teile.sort(key=lambda t:-len(t))
        for t_ in teile[:12]: print('IRIS-TEIL',len(t_),'Mitte',Pt[t_].mean(0).round(4).tolist(),'Ausdehnung',(Pt[t_].max(0)-Pt[t_].min(0)).round(4).tolist())
        print('IRIS-TEILE gesamt',len(teile),'Texel',int(roh.sum()))
        D=C2[...,:3].copy()
        pal=np.array([[1,0,0],[1,.5,0],[1,0,1],[.6,0,1],[0,1,0],[0,.6,.3]])
        for k_,t_ in enumerate(teile): D[ry[t_],rx[t_]]=pal[min(k_,5)]
        gelb=ka&fl&~roh&((lab==2)|(lab==4)); D[ry[gelb],rx[gelb]]=(1,1,0)
        blau_aus=(~ka)&(Pt[:,2]>1.50)&((lab==2)|(lab==4))&(INF['wH']<.5); D[ry[blau_aus],rx[blau_aus]]=(0,1,1)
        V_=[((-.013,-.19,1.60),.10,(0,-1,0)),((-.013,-.19,1.60),.16,(-.5,-1,.1)),((-.013,-.19,1.60),.16,(.5,-1,.1))]
        r_=[np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(520,520),tex=T_,UVt=UVt) for m_,g_,b_ in V_],1) for T_ in (C2[...,:3],D)]
        ppm(os.path.join(VS,'augen.ppm'),np.concatenate(r_,0)); log('AUGEN Vorschau fertig')
    if ART=='augen2':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        Pt=INF['Pt']; ka=INF['kasten']; fl=INF['flaeche']; H,S,V=INF['H'],INF['S'],INF['V']
        roh=ka&fl&(S>=.10)&(H>=235)&(H<=330)
        for nm,c_ in (('R',np.array([-.0589,1.5984])),('L',np.array([.035,1.599]))):
            d_=np.hypot((Pt[:,0]-c_[0])/.020,(Pt[:,2]-c_[1])/.013)
            for lo,hi in ((0,.5),(.5,.8),(.8,1.0),(1.0,1.3),(1.3,2.0)):
                m_=roh&(d_>=lo)&(d_<hi)
                if m_.any(): print('AUGE',nm,'d %.1f-%.1f'%(lo,hi),'n',int(m_.sum()),'H',np.percentile(H[m_],[10,50,90]).round(0).tolist(),'S',np.percentile(S[m_],[10,50,90]).round(2).tolist(),'V',np.percentile(V[m_],[10,50,90]).round(2).tolist())
        # Augenflaeche (flaeche im Kasten) nach Farbe: Haut, Weiss, dunkel
        m_=ka&fl; print('KASTEN-FLAECHE n',int(m_.sum()))
        log('AUGEN2 fertig')
    if ART=='rumpf':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        ry,rx=INF['ry'],INF['rx']; iD=INF['rumpf_iD']; L=INF['rumpf_L']
        D=C2[...,:3].copy()*.35+.4
        q_=iD[L>.5]; D[ry[q_],rx[q_]]=(.15,.25,.75)
        q_=iD[(L>=0)&(L<.5)]; D[ry[q_],rx[q_]]=(1,.75,.6)
        q_=iD[INF['rumpf_schale']]; D[ry[q_],rx[q_]]=(0,.7,.2)
        q_=iD[INF['rumpf_frag']]; D[ry[q_],rx[q_]]=(1,1,0)
        q_=iD[INF['rumpf_kante']>.5]; D[ry[q_],rx[q_]]=(1,1,1)
        V_=[((0,-.2,1.20),.55,(0,-1,0)),((-.10,-.15,1.36),.25,(-.6,-1,.1)),((.08,-.15,1.36),.25,(.6,-1,.1)),((0,-.08,1.45),.45,(0,-1,.8)),((0,.05,1.25),.55,(0,1,0)),((0,-.18,1.02),.34,(0,-1,0))]
        r_=[np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(450,450),tex=T_,UVt=UVt) for m_,g_,b_ in V_],1) for T_ in (C2[...,:3],D)]
        ppm(os.path.join(VS,'rumpf.ppm'),np.concatenate(r_,0)); log('RUMPF Vorschau fertig')
    if ART=='rest':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        ry,rx=INF['ry'],INF['rx']; Pt=INF['Pt']; xt,yt,zt=Pt.T
        cO=C2[ry,rx,:3].astype(float); Ho,So,Vo=hsv(cO)
        ka=INF['kasten']; fl=INF['flaeche']; ir=INF['iris_m']; lab=INF['lab']; wH=INF['wH']; wS=INF['wS']; H,S,V=INF['H'],INF['S'],INF['V']
        cy=(Ho>=165)&(Ho<=230)&(So>=.15)&(zt>1.54)&(zt<1.67)&(yt<-.08)
        for nm,m_ in (('L',cy&(xt>.0)),('R',cy&(xt<-.03))):
            for tag,q_ in (('iris',m_&ir),('sonst',m_&~ir)):
                print('CYAN',nm,tag,'n',int(q_.sum()),'kasten',int((q_&ka).sum()),'flaeche',int((q_&fl).sum()),'wH>.05',int((q_&(wH>.05)).sum()),'wH>.5',int((q_&(wH>.5)).sum()),'lab',np.bincount(lab[q_],minlength=7).tolist())
                if q_.any(): print('   Lage 5/50/95',np.percentile(Pt[q_],[5,50,95],axis=0).round(3).tolist(),'Eingang H/S/V',[np.percentile(a_[q_],[10,50,90]).round(2).tolist() for a_ in (H,S,V)])
        iD=INF['rumpf_iD']; sch=np.zeros(len(Pt),bool); sch[iD[INF['rumpf_schutz']]]=True; inD=np.zeros(len(Pt),bool); inD[iD]=True
        for nm,sx_ in (('R',-1),('L',1)):
            sh=(sx_*xt>.05)&(sx_*xt<.26)&(zt>1.34)&(zt<1.52)&(yt<.03)&(wH<.5)
            br=sh&((Ho<70)|(Ho>320))&((Vo<.60)|(So<.07)|(So>.40))
            dk=sh&(Ho>=195)&(Ho<=260)&(Vo<.45)&(wS>.3)
            for tag,q_ in (('braun/grau',br),('dunkelblau auf Haut',dk)):
                print('SCHULTER',nm,tag,'n',int(q_.sum()),'imRumpf',int((q_&inD).sum()),'geschuetzt',int((q_&sch).sum()),'wH>.05',int((q_&(wH>.05)).sum()),'wS>.5',int((q_&(wS>.5)).sum()),'lab',np.bincount(lab[q_],minlength=7).tolist())
                if q_.any(): print('   Lage 5/50/95',np.percentile(Pt[q_],[5,50,95],axis=0).round(3).tolist(),'Ausgang H/S/V',[np.percentile(a_[q_],[10,50,90]).round(2).tolist() for a_ in (Ho,So,Vo)])
        for nm,m_ in (('L',cy&(xt>.0)&ka&~ir),('R',cy&(xt<-.03)&ka&~ir)):
            for tag,q_ in (('vorn',m_&~fl),('flaeche',m_&fl)):
                print('KASTEN-CYAN',nm,tag,'n',int(q_.sum()),'lab',np.bincount(lab[q_],minlength=7).tolist())
                if q_.any(): print('   Eingang H/S/V',[np.percentile(a_[q_],[5,25,50,75,95]).round(2).tolist() for a_ in (H,S,V)],'Ausgang H/S/V',[np.percentile(a_[q_],[10,50,90]).round(2).tolist() for a_ in (Ho,So,Vo)],'wH',np.percentile(wH[q_],[10,50,90]).round(2).tolist())
        # Schulter rechts: Hautflecken (braun) genauer
        sh=(xt<-.05)&(xt>-.26)&(zt>1.34)&(zt<1.52)&(yt<.03)&(wH<.5)
        br=sh&((Ho<70)|(Ho>320))&((Vo<.60)|(So<.07)|(So>.40))
        L_=np.full(len(Pt),-2.); L_[iD]=INF['rumpf_L']
        print('BRAUN R L-Werte',np.unique(L_[br],return_counts=True))
        D=C2[...,:3].copy()
        D[ry[ir],rx[ir]]=(1,0,0); q_=ka&~fl; D[ry[q_],rx[q_]]=(0,1,0); q_=INF['iris_rand']; D[ry[q_],rx[q_]]=(0,0,1)
        q_=sch; D[ry[q_],rx[q_]]=(1,0,1); q_=(wH>.05)&(wH<.5)&~sch; D[ry[q_],rx[q_]]=(1,1,0)
        V_=[((.050,-.17,1.600),.06,(.3,-1,0)),((-.075,-.17,1.600),.06,(-.3,-1,0)),((-.14,-.08,1.43),.16,(-.3,-1,.4)),((.13,-.08,1.43),.16,(.3,-1,.4))]
        r_=[np.concatenate([zeichnen(co,F,b_,mitte=m_,groesse=g_,res=(450,450),tex=T_,UVt=UVt) for m_,g_,b_ in V_],1) for T_ in (C2[...,:3],D)]
        ppm(os.path.join(VS,'rest.ppm'),np.concatenate(r_,0)); log('REST Vorschau fertig')
    if ART=='probe':
        vc,vo=punktfarben(F,UVt,C1,O1,len(co)); haar,haut,netz,tuch,_=bereiche(co,F,vc,vo,log)
        TH,TW=C1.shape[:2]; ry,rx,rt,rb=raster(UVt,TW,TH)
        key=ry.astype(np.int64)*TW+rx; _,first=np.unique(key,return_index=True); ry,rx,rt,rb=ry[first],rx[first],rt[first],rb[first]
        Pt=(rb[:,:,None]*co[F[rt]]).sum(1); cT=C1[ry,rx,:3].astype(float); H,S,V=hsv(cT); xt,yt,zt=Pt.T
        def bw(m): return (rb*m[F[rt]].astype(float)).sum(1)
        wH,wS,wN,wT=bw(haar),bw(haut),bw(netz),bw(tuch)
        # Profil vorne am Hals
        for zz in np.arange(1.40,1.565,.01):
            m=(np.abs(zt-zz)<.004)&(np.abs(xt+.01)<.012)&(yt<-.05)
            if not m.any(): continue
            ymin=yt[m].min(); m&=(yt<ymin+.01)
            print('HALS z %.3f n %4d y %.3f H %3.0f S %.2f V %.2f  haar %.2f haut %.2f netz %.2f'%(zz,m.sum(),np.median(yt[m]),np.median(H[m]),np.median(S[m]),np.median(V[m]),wH[m].mean(),wS[m].mean(),wN[m].mean()))
        # Hals seitlich
        for xx in (-.06,-.04,.03,.05):
            for zz in (1.46,1.49,1.52):
                m=(np.abs(zt-zz)<.005)&(np.abs(xt-xx)<.008)&(yt<-.02)
                if not m.any(): continue
                ymin=yt[m].min(); m&=(yt<ymin+.012)
                print('HALS-SEITE x %+.2f z %.2f n %4d H %3.0f S %.2f V %.2f haar %.2f haut %.2f netz %.2f'%(xx,zz,m.sum(),np.median(H[m]),np.median(S[m]),np.median(V[m]),wH[m].mean(),wS[m].mean(),wN[m].mean()))
        # Ruecken oben (blauer Fleck)
        for zz in (1.36,1.40,1.44,1.48):
            for xx in (-.04,0,.04):
                m=(np.abs(zt-zz)<.006)&(np.abs(xt-xx)<.015)&(yt>0)
                if not m.any(): continue
                ymax=yt[m].max(); m2=m&(yt>ymax-.012); m3=m&(wH<.5)
                print('RUECKEN x %+.2f z %.2f n %5d aussen: H %3.0f S %.2f V %.2f haar %.2f | ohne Haar n %5d y %.3f..%.3f H %3.0f S %.2f V %.2f haut %.2f'%(xx,zz,m.sum(),np.median(H[m2]),np.median(S[m2]),np.median(V[m2]),wH[m2].mean(),m3.sum(),*(np.percentile(yt[m3],[5,95]) if m3.any() else (0,0)),np.median(H[m3]) if m3.any() else 0,np.median(S[m3]) if m3.any() else 0,np.median(V[m3]) if m3.any() else 0,wS[m3].mean() if m3.any() else 0))
        # Augen
        kas=(zt>1.57)&(zt<1.625)&(yt<-.15)&(np.abs(xt+.013)<.095)
        print('AUGEN-KASTEN n',int(kas.sum()),'haar>.5',int((kas&(wH>.5)).sum()),'violett',int((kas&(S>=.1)&(H>=235)&(H<=330)).sum()),'violett+haar',int((kas&(S>=.1)&(H>=235)&(H<=330)&(wH>.5)).sum()))
        log('PROBE fertig')
    if ART=='probe2':
        INF={}; C2,O2,N2=umfaerben(co,no,F,UVt,C1,O1,N1,log,info_aus=INF)
        TH,TW=C1.shape[:2]; ry,rx,rt,rb=raster(UVt,TW,TH)
        key=ry.astype(np.int64)*TW+rx; _,first=np.unique(key,return_index=True); ry,rx,rt,rb=ry[first],rx[first],rt[first],rb[first]
        Pt=(rb[:,:,None]*co[F[rt]]).sum(1); xt,yt,zt=Pt.T
        def bw(m): return (rb*m[F[rt]].astype(float)).sum(1)
        wS,wN=bw(INF['haut']),bw(INF['netz'])
        cI=C1[ry,rx,:3].astype(float); cO=C2[ry,rx,:3].astype(float); nI=N1[ry,rx,:3].astype(float); oI=O1[ry,rx,:3].astype(float); oO=O2[ry,rx,:3].astype(float)
        H,S,V=hsv(cI); Ho,So,Vo=hsv(cO)
        hz=(wS>.5)&(zt>.86)&(zt<1.22)&(np.abs(xt)>.03)&(np.abs(xt)<.26)&(yt<-.04)
        nn=nI*2-1
        print('HUEFTE Normalkarte n',int(hz.sum()),'Mittel',nI[hz].mean(0).round(3).tolist(),'Std',nI[hz].std(0).round(3).tolist(),'Anteil >8 Grad',float((nn[hz,2]<np.cos(np.radians(8))).mean().round(3)))
        hz2=(wS>.5)&(zt>1.22)&(zt<1.40)&(yt<-.04)
        print('HAUT sonst Normalkarte Std',nI[hz2].std(0).round(3).tolist(),'Anteil >8 Grad',float((nn[hz2,2]<np.cos(np.radians(8))).mean().round(3)))
        bx=(xt>-.08)&(xt<.02)&(yt<-.2)&(zt>1.26)&(zt<1.38)&(Vo>.42)&(So<.40)&(Ho>180)&(Ho<260)
        print('BRUST hell n',int(bx.sum()),'Lage',np.percentile(Pt[bx],[5,50,95],axis=0).round(3).tolist() if bx.any() else '-')
        if bx.any():
            lab=INF['lab']; print(' Klassen',np.bincount(lab[bx],minlength=7).tolist(),'wN %.2f wS %.2f'%(wN[bx].mean(),wS[bx].mean()),'Eingang H/S/V',[float(np.median(a_[bx])) for a_ in (H,S,V)],'Ausgang H/S/V',[float(np.median(a_[bx])) for a_ in (Ho,So,Vo)],'ORM ein',np.median(oI[bx],0).round(2).tolist(),'aus',np.median(oO[bx],0).round(2).tolist())
        log('PROBE2 fertig')
