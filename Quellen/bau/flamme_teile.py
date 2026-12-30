# Schritt 2 (Flammenschuetzin): Teile zuordnen. Aufruf: blender -b -Y --python flamme_teile.py -- <work/flamme>
# Liest flamme_basis.blend (+ farbe.npy aus flamme_mess.py), schreibt teile.npz (lab je Punkt, Sehnenlinie) und teile_*.png (Punktbilder, nur CPU).
import bpy, sys, os, json, math, numpy as np, heapq
W=sys.argv[sys.argv.index('--')+1:][0]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from flamme_masse import J,L,K,BOGEN_Z,BOGEN_X
bpy.ops.wm.open_mainfile(filepath=W+'flamme_basis.blend'); o=bpy.data.objects['Flamme']; me=o.data
nv=len(me.vertices); co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
NO=np.empty(nv*3); me.vertices.foreach_get('normal',NO); NO=NO.reshape(-1,3)
e=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2)
col=np.load(W+'farbe.npy').astype(float); x,y,z=co.T; ax=np.abs(x)
R,G,B=col.T; V=col.max(1); C=V-col.min(1); Sat=C/np.maximum(V,1e-6)
haut=(R>.55)&(G>.35)&(B>.25)&(R>=G)&(G>=B)&(R-B>.08)&((R-B)/np.maximum(R,1e-3)<.5)
weiss=(V>.62)&(Sat<.16); rot=(R>.35)&(R>G*1.6)&(R>B*1.5); dunkel=V<.30; gold=(R>.40)&(G>.28)&(B<G*.75)&(Sat>.30)&~rot
def seg(a,b):
    a,b=(J[a] if isinstance(a,str) else a),(J[b] if isinstance(b,str) else b); q=b-a; t=np.clip(((co-a)@q)/(q@q),0,1); return np.linalg.norm(co-a-t[:,None]*q,axis=1)
# Bogen: Abstand zur Mittellinie (Polylinie)
BP=np.stack([np.interp(BOGEN_Z,BOGEN_Z,BOGEN_X),np.full(len(BOGEN_Z),-.025),BOGEN_Z],1)
def polyabst(P):
    d=np.full(len(co),9.)
    for a,b in zip(P[:-1],P[1:]): d=np.minimum(d,seg(a,b))
    return d
db=polyabst(BP); faust=np.linalg.norm(co-J['faust'],axis=1)
infaust=(faust<.075)&(np.abs(z-J['griff'][2])<.06)
# Sehne: duenne Linie innen am Bogen. Kandidaten: nahe der Ebene y=-0.025, nicht im Bogen, auf der Linie zwischen den Bogenenden
def linie(a,b): return seg(np.array(a),np.array(b))
oben0=np.array([.535,-.025,1.71]); unten0=np.array([.165,-.025,.04])
kand=(np.abs(y+.025)<.015)&(db>.022)&(linie(oben0,unten0)<.03)&(z>.15)&(z<1.62)&~infaust
P=co[kand]; m_=P.mean(0); u_,s_,vt=np.linalg.svd(P-m_); d_=vt[0]*np.sign(vt[0][2])
r_=np.linalg.norm((P-m_)-np.outer((P-m_)@d_,d_),axis=1); ok=r_<np.quantile(r_,.8)+.003
for _ in range(3):
    m_=P[ok].mean(0); u_,s_,vt=np.linalg.svd(P[ok]-m_); d_=vt[0]*np.sign(vt[0][2]); r_=np.linalg.norm((P-m_)-np.outer((P-m_)@d_,d_),axis=1); ok=r_<max(.004,np.quantile(r_[ok],.9)*1.5)
# Enden: wo die Linie den Bogen trifft
t_=np.linspace(-1.2,1.2,2401); Lp=m_+np.outer(t_,d_); dl=np.array([np.min(np.linalg.norm(BP[:,[0,2]]-q[[0,2]],axis=1)) for q in Lp])
an=np.where(dl<.012)[0]; tt=t_[an]; t_unten=tt[tt<0].max() if (tt<0).any() else -0.85; t_oben=tt[tt>0].min() if (tt>0).any() else .85
S0=m_+t_unten*d_; S1=m_+t_oben*d_; RS=float(np.median(r_[ok])); print('SEHNE',len(P),int(ok.sum()),'Radius',round(RS,4),'unten',S0.round(3),'oben',S1.round(3))
ds=seg(S0,S1)
lab=-np.ones(nv,int)
def put(n,m): lab[m&(lab<0)]=K[n]
put('handL',infaust&((haut&(faust<.075))|(db<.02)))
put('bogen',(db<.024)&~infaust&(z>-.01))
put('sehne',(ds<max(.006,RS*2.2))&(db>.018)&~infaust)
a1,a2,a3=seg('shR','elR'),seg('elR','wrR'),seg('wrR','haR'); b1,b2,b3=seg('shL','elL'),seg('elL','wrL'),seg('wrL','haL')
put('handR',haut&(np.minimum(a3,seg('haR',J['haR']+(J['haR']-J['wrR'])*.6))<.07)&(z<1.03))
put('handL',haut&(np.minimum(b3,np.linalg.norm(co-J['faust'],axis=1))<.07))
bR=np.minimum(np.minimum(seg('hipR','kneeR'),seg('kneeR','ankR')),seg('ankR','toeR')); bL=np.minimum(np.minimum(seg('hipL','kneeL'),seg('kneeL','ankL')),seg('ankL','toeL'))
# Haare (dunkel) und Haarband (weiss am Hinterkopf, Baender)
put('haare',dunkel&(z>.35)&(db>.03)&(z>.12))
put('haare',weiss&(z>1.47)&((y>.04)|(x<-.09)|(x>.10)))
put('haare',weiss&(z>1.30)&(z<=1.47)&((x<-.21)|(y>.12))&(np.minimum(a1,b1)>.06))
# Kopf: Gesicht, Ohren, Hals
put('kopf',haut&(z>1.45)&(np.hypot(x,y-.0)<.13))
put('kopf',(z>1.47)&(np.linalg.norm(co-np.array([0,-.02,1.60]),axis=1)<.085)&~dunkel)
# Arme oben: Schulter/Oberarmhaut, Kordelring mit Knoten und Quasten
put('armR',haut&(a1<.065)&(z>1.30)&(x<-.11)); put('armL',haut&(b1<.065)&(z>1.30)&(x>.11))
put('armR',(rot|gold)&(a1<.10)&(z>1.10)&(z<1.345)&(x<-.12)); put('armL',(rot|gold)&(b1<.10)&(z>1.10)&(z<1.345)&(x>.12))
# Aermel: weiss/rot ausserhalb des Rumpfs unterhalb des Kordelrings
put('aermelR',(z>.38)&(z<1.29)&(x<-.25)&~dunkel&~haut); put('aermelL',(z>.38)&(z<1.29)&(x>.25)&~dunkel&~haut&(db>.03))
put('aermelR',(z>.38)&(z<1.26)&(x<-.20)&(np.minimum(a2,a1)<.11)&~dunkel&~haut); put('aermelL',(z>.38)&(z<1.26)&(x>.17)&(np.minimum(b2,b1)<.11)&~dunkel&~haut&(db>.03))
# Rock unter dem Obi
hz=np.hypot(x-.0,y+.045)
put('rock',(z>.905)&(z<1.055)&(hz<.25)&(rot|gold|weiss)&(np.minimum(bR,bL)>.05))
# Beine unterhalb des Rocks
put('beinR',(z<.90)&(bR<.11)&(bR<bL)&~dunkel); put('beinL',(z<.90)&(bL<.11)&(bL<bR)&~dunkel)
put('beinR',(z<.13)&(bR<.12)&(bR<bL)); put('beinL',(z<.13)&(bL<.12)&(bL<bR))
# Rumpf: Oberteil, Obi, Schleife, Quasten
put('rumpf',(z>1.0)&(z<1.44)&(np.hypot(x-.008,y+.045)<.17)&(np.minimum(a1,b1)>.035))
print('SEEDS',{n:int((lab==i).sum()) for n,i in K.items()},'frei',int((lab<0).sum())); seeds=lab.copy()
ln=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1); cd=np.linalg.norm(col[e[:,0]]-col[e[:,1]],axis=1); wt=ln*(1+14*cd)
nb=[[] for _ in range(nv)]
for (a,b),c in zip(e.tolist(),wt.tolist()): nb[a].append((b,c)); nb[b].append((a,c))
dist=np.where(lab>=0,0.,1e9).tolist(); lb=lab.tolist(); q=[(0.,i) for i in range(nv) if lb[i]>=0]; heapq.heapify(q)
while q:
    d0,i=heapq.heappop(q)
    if d0>dist[i]: continue
    for j,c in nb[i]:
        if d0+c<dist[j]: dist[j]=d0+c; lb[j]=lb[i]; heapq.heappush(q,(d0+c,j))
lab=np.array(lb)
# Grenzen glaetten (Bogen/Sehne/Haende bleiben wie gesetzt), kleine Inseln dem Nachbarn geben
src=np.r_[e[:,0],e[:,1]]; dst=np.r_[e[:,1],e[:,0]]; od=np.argsort(src,kind='stable'); src=src[od]; dst=dst[od]; us,st0=np.unique(src,return_index=True); deg=np.diff(np.r_[st0,len(src)])
H=np.eye(len(L),dtype=np.float32)[lab]; fest=np.isin(seeds,[K['bogen'],K['sehne'],K['handL']])
for _ in range(12):
    Hn=H.copy(); Hn[us]=.4*H[us]+.6*np.add.reduceat(H[dst],st0,axis=0)/deg[:,None]; Hn[fest]=H[fest]; H=Hn
lab=H.argmax(1); weg=0
for runde in range(4):
    par=np.arange(nv); g=lab[e[:,0]]==lab[e[:,1]]; ea,eb=e[g].T
    while True:
        p2=par.copy(); np.minimum.at(p2,ea,par[eb]); np.minimum.at(p2,eb,par[ea]); p2=p2[p2]
        if (p2==par).all(): break
        par=p2
    u_,inv,n_=np.unique(par,return_inverse=True,return_counts=True); ges=np.bincount(lab,minlength=len(L)); klein=(n_<.04*ges[lab[u_]])&~np.isin(lab[u_],[K['sehne']])
    if not klein.any(): break
    ea,eb=e[~g].T; A_=np.r_[ea,eb]; B_=np.r_[eb,ea]; neu=lab.copy()
    for c_ in np.where(klein)[0]:
        m=inv[A_]==c_
        if m.any(): neu[inv==c_]=np.bincount(lab[B_[m]]).argmax(); weg+=1
    lab=neu
print('INSELN umgehaengt',weg,'TEILE',{n:int((lab==i).sum()) for n,i in K.items()})
np.savez(W+'teile.npz',lab=lab,seeds=seeds,sehne=np.r_[S0,S1,[RS]])
# Punktbilder je Teil
pal=np.array([[1,.6,.55],[.25,.25,.3],[.95,.95,.95],[1,.1,.1],[.1,.35,1],[1,.75,0],[0,.8,.9],[.55,.25,.05],[1,0,1],[.6,1,.2],[0,.55,.25],[.85,.2,.5],[.9,.5,.1],[.4,.1,.8]])
cl=pal[lab]
def splat(blick,oben,mitte,breite,hoehe,ppm,rad=1):
    bl=np.array(blick,float); bl/=np.linalg.norm(bl); up=np.array(oben,float); up-=bl*up.dot(bl); up/=np.linalg.norm(up); rt=np.cross(bl,up)
    q=co-np.array(mitte); xx,yy,d=q@rt,q@up,q@bl; Wd,Hh=int(breite*ppm),int(hoehe*ppm)
    ix=np.round(xx*ppm+Wd/2).astype(int); iy=np.round(Hh/2-yy*ppm).astype(int); Cc=cl*(0.5+0.5*np.clip(-(NO@bl),0,1))[:,None]
    im=np.full((Hh*Wd,3),.80); zb=np.full(Hh*Wd,np.inf); lst=[]
    for dx in range(-rad,rad+1):
        for dy in range(-rad,rad+1):
            jx,jy=ix+dx,iy+dy; ok_=(jx>=0)&(jx<Wd)&(jy>=0)&(jy<Hh); lin=jy[ok_]*Wd+jx[ok_]; np.minimum.at(zb,lin,d[ok_]); lst.append((ok_,lin))
    for ok_,lin in lst:
        w_=d[ok_]<=zb[lin]+1e-9; im[lin[w_]]=Cc[ok_][w_]
    return im.reshape(Hh,Wd,3)
def speichern(im,name):
    Hh,Wd,_=im.shape; rgba=np.concatenate([im,np.ones((Hh,Wd,1))],2)[::-1].astype(np.float32)
    i=bpy.data.images.new(name,Wd,Hh); i.pixels.foreach_set(rgba.ravel()); i.filepath_raw=W+name+'.png'; i.file_format='PNG'; i.save()
vs=[splat(b_,(0,0,1),(0,.1 if b_[0] else 0,.88),1.25,1.86,430) for b_ in ((0,1,0),(0,-1,0),(-1,0,0),(1,0,0))]
speichern(np.concatenate(vs,1),'teile_alle')