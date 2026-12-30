# Schritt 2 (Frostschuetzin): Teile zuordnen. Aufruf: blender -b -Y --python frost_teile.py -- <work/frost>
# Liest frost_umbau.blend + bereiche.npz (frost_mess.py), schreibt teile.npz (lab je Punkt) und teile_alle.png (Punktbilder, nur CPU).
# Wie flamme_teile.py: Keime je Teil, dann geodaetisch (Kantenlaenge mal Farbsprung) wachsen, Grenzen glaetten, kleine Inseln umhaengen.
# Frost hat keinen Bogen im Netz (der Bogen entsteht in frost_bogen.py neu); "bogen"/"sehne" bleiben leer.
import bpy, sys, os, json, math, numpy as np, heapq
W=sys.argv[sys.argv.index('--')+1:][0].rstrip('/')+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_masse import J,L,K
bpy.ops.wm.open_mainfile(filepath=W+'frost_umbau.blend'); o=bpy.data.objects['Frost']; me=o.data
nv=len(me.vertices); co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
NO=np.empty(nv*3); me.vertices.foreach_get('normal',NO); NO=NO.reshape(-1,3)
e=np.empty(len(me.edges)*2,np.int64); me.edges.foreach_get('vertices',e); e=e.reshape(-1,2)
BE=np.load(W+'bereiche.npz'); assert BE['co'].shape==co.shape and np.abs(BE['co']-co).max()<1e-5
col=BE['vc'][:,:3].astype(float); haar=BE['haar']; tuch=BE['tuch']; x,y,z=co.T; ax=np.abs(x)
R,G,B=col.T; V=col.max(1); C=V-col.min(1); Sat=C/np.maximum(V,1e-6)
Hh=np.zeros(nv); m_=C>1e-6
for k_,(a_,b_,c_,o_) in enumerate(((R,G,B,0),(G,B,R,2),(B,R,G,4))):
    mm=m_&(col.argmax(1)==k_); Hh[mm]=(60*(((b_[mm]-c_[mm])/C[mm])+o_))%360
haut=((Hh<45)|(Hh>330))&(Sat>.08)&(V>.45)
weiss=(Sat<.22)&(V>.58); dunkel=(V<.42)&~weiss
weiss_k=weiss&~(((Hh<50)|(Hh>330))&(Sat>.06))  # weiss ohne blasse Haut
anzug=(Hh>=195)&(Hh<=250)&(Sat>=.35)&(V<=.62)
def seg(a,b):
    a,b=(J[a] if isinstance(a,str) else a),(J[b] if isinstance(b,str) else b); q=b-a; t=np.clip(((co-a)@q)/(q@q),0,1); return np.linalg.norm(co-a-t[:,None]*q,axis=1)
def lang(a,b):  # Lage entlang a->b (0 = a, 1 = b, ungeklemmt)
    a,b=J[a],J[b]; q=b-a; return ((co-a)@q)/(q@q)
lab=-np.ones(nv,int)
def put(n,m): lab[m&(lab<0)]=K[n]
a1,a2,a3=seg('shR','elR'),seg('elR','wrR'),seg('wrR','haR'); b1,b2,b3=seg('shL','elL'),seg('elL','wrL'),seg('wrL','haL')
bR=np.minimum.reduce([seg('hipR','kneeR'),seg('kneeR','ankR'),seg('ankR','toeR')]); bL=np.minimum.reduce([seg('hipL','kneeL'),seg('kneeL','ankL'),seg('ankL','toeL')])
# Beine liegen gekreuzt dicht beieinander: Zuordnung ueber den nach innen versetzten Punkt (Punkt minus Normale mal Beinradius), nicht ueber den Punkt selbst
RB=np.interp(z,[0,.10,.16,.25,.40,.55,.75,.90,1.0],[.03,.03,.035,.04,.05,.055,.075,.09,.09]); CI=co-NO*RB[:,None]
def segi(a,b):
    a,b=J[a],J[b]; q=b-a; t=np.clip(((CI-a)@q)/(q@q),0,1); return np.linalg.norm(CI-a-t[:,None]*q,axis=1)
iR=np.minimum.reduce([segi('hipR','kneeR'),segi('kneeR','ankR'),segi('ankR','toeR')]); iL=np.minimum.reduce([segi('hipL','kneeL'),segi('kneeL','ankL'),segi('ankL','toeL')])
tR=lang('wrR','haR'); tL=lang('wrL','haL')
# Haende: Handschuh hinter dem Handgelenk (Stulpe gehoert zur Hand)
put('handR',~haar&(tR>-.08)&((a3<.065)|(np.linalg.norm(co-J['haR'],axis=1)<.075))&(a2>.03-.0*a3)&(z<1.06))
put('handL',~haar&(tL>-.10)&((b3<.06)|(np.linalg.norm(co-J['faust'],axis=1)<.07)))
# Haare
put('haare',haar)
# Kopf: Gesicht, Ohren, Kragen oben
put('kopf',(z>1.47)&(np.hypot(x+.013,y+.08)<.14))
# Arme oben: Schulterhaut und Armband (dunkle Ruesche am Oberarm)
put('armR',haut&(a1<.07)&(z>1.30)&(x<-.11)); put('armL',haut&(b1<.07)&(z>1.30)&(x>.11))
put('armR',~weiss&(a1<.09)&(z>1.24)&(z<1.42)&(x<-.13)); put('armL',~weiss&(b1<.09)&(z>1.24)&(z<1.42)&(x>.12))
# Aermel: weiss am Arm unterhalb des Armbands, dazu alles Innere um Unterarm/Ellbogen (Arm im Aermel faellt mit dem Aermel weg)
silber_k=(z<.99)&(ax<.21)  # Silberzier der Struempfe und Anzugkanten
put('aermelR',weiss_k&(z<1.30)&(z>.58)&(x<-.12)&(np.minimum(a1,a2)<.32)&~tuch&~silber_k)
put('aermelL',weiss_k&(z<1.30)&(z>.58)&(x>.12)&(np.minimum(b1,b2)<.32)&~tuch&~silber_k)
# dunkelgraues Futter der Aermel (wuerde sonst ueber den aehnlichen Anzugton zum Rumpf wachsen)
futter=(Sat<.30)&(V<.45)&(V>.06)&(ax>.12)&(z>.55)&(z<1.28)&~tuch&~haar
put('aermelR',futter&(x<0)&(np.minimum(a1,a2)<.45)); put('aermelL',futter&(x>0)&(np.minimum(b1,b2)<.45))
put('aermelR',(a2<.075)&(tR<-.02)&(z<1.26)); put('aermelL',(b2<.075)&(tL<-.03)&(z<1.26))
# Rock: Seitentuecher und hinteres Tuch samt Quasten (blaue Teile aus frost_mess als Keim, weisse Teile wachsen dazu)
put('rock',tuch&(z<1.02))
# Beine: Struempfe, Schuhe, nackte Oberschenkel unter dem Anzug
put('beinR',(z<.86)&(np.minimum(bR,bL)<.11)&(iR<.05)&(iR<iL-.01)); put('beinL',(z<.86)&(np.minimum(bR,bL)<.11)&(iL<.05)&(iL<iR-.01))
put('beinR',(z<.13)&(bR<.12)&(bR<bL)); put('beinL',(z<.13)&(bL<.12)&(bL<bR))
# Rumpf: Anzug und Haut von der Huefte bis zum Hals
rr=np.hypot(x,y+.12); put('rumpf',(z>.97)&(z<1.47)&(rr<np.where(z>1.15,.20,.25))&(np.minimum(a1,b1)>.04)&~tuch&(haut|anzug|(rr<.12)))
print('KEIME',{n:int((lab==i).sum()) for n,i in K.items()},'frei',int((lab<0).sum())); seeds=lab.copy()
ln=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1); cd=np.linalg.norm(col[e[:,0]]-col[e[:,1]],axis=1); wt=ln*(1+14*cd)
nb=[[] for _ in range(nv)]
for (a,b),c in zip(e.tolist(),wt.tolist()): nb[a].append((b,c)); nb[b].append((a,c))
dist=np.where(lab>=0,0.,1e9).tolist(); lb=lab.tolist(); q=[(0.,i) for i in range(nv) if lb[i]>=0]; heapq.heapify(q)
while q:
    d0,i=heapq.heappop(q)
    if d0>dist[i]: continue
    for j,c in nb[i]:
        if d0+c<dist[j]: dist[j]=d0+c; lb[j]=lb[i]; heapq.heappush(q,(d0+c,j))
lab=np.array(lb); print('NICHT ERREICHT',int((lab<0).sum())); lab[lab<0]=K['rumpf']
# Grenzen glaetten (Haende und Haare bleiben wie gesetzt), kleine Inseln dem Nachbarn geben
src=np.r_[e[:,0],e[:,1]]; dst=np.r_[e[:,1],e[:,0]]; od=np.argsort(src,kind='stable'); src=src[od]; dst=dst[od]; us,st0=np.unique(src,return_index=True); deg=np.diff(np.r_[st0,len(src)])
Hm=np.eye(len(L),dtype=np.float32)[lab]; fest=np.isin(seeds,[K['handL'],K['handR'],K['haare']])
for _ in range(12):
    Hn=Hm.copy(); Hn[us]=.4*Hm[us]+.6*np.add.reduceat(Hm[dst],st0,axis=0)/deg[:,None]; Hn[fest]=Hm[fest]; Hm=Hn
lab=Hm.argmax(1); weg=0
for runde in range(4):
    par=np.arange(nv); g=lab[e[:,0]]==lab[e[:,1]]; ea,eb=e[g].T
    while True:
        p2=par.copy(); np.minimum.at(p2,ea,par[eb]); np.minimum.at(p2,eb,par[ea]); p2=p2[p2]
        if (p2==par).all(): break
        par=p2
    u_,inv,n_=np.unique(par,return_inverse=True,return_counts=True); ges=np.bincount(lab,minlength=len(L)); klein=(n_<.04*ges[lab[u_]])&~np.isin(lab[u_],[K['haare']])
    if not klein.any(): break
    ea,eb=e[~g].T; A_=np.r_[ea,eb]; B_=np.r_[eb,ea]; neu=lab.copy()
    for c_ in np.where(klein)[0]:
        m=inv[A_]==c_
        if m.any(): neu[inv==c_]=np.bincount(lab[B_[m]]).argmax(); weg+=1
    lab=neu
print('INSELN umgehaengt',weg,'TEILE',{n:int((lab==i).sum()) for n,i in K.items()})
tmp=W+'teile.neu.npz'
with open(tmp,'wb') as f_: np.savez(f_,lab=lab,seeds=seeds,sehne=np.zeros(7))
os.replace(tmp,W+'teile.npz'); np.save(W+'farbe.npy',col.astype(np.float32))
# Punktbilder je Teil
pal=np.array([[1,.6,.55],[.25,.25,.3],[.95,.95,.95],[1,.1,.1],[.1,.35,1],[1,.75,0],[0,.8,.9],[.55,.25,.05],[1,0,1],[.6,1,.2],[0,.55,.25],[.85,.2,.5],[.9,.5,.1],[.4,.1,.8]])
cl=pal[lab]
def splat(blick,oben,mitte,breite,hoehe,ppm,rad=1):
    bl=np.array(blick,float); bl/=np.linalg.norm(bl); up=np.array(oben,float); up-=bl*up.dot(bl); up/=np.linalg.norm(up); rt=np.cross(bl,up)
    q=co-np.array(mitte); xx,yy,d=q@rt,q@up,q@bl; Wd,Hh_=int(breite*ppm),int(hoehe*ppm)
    ix=np.round(xx*ppm+Wd/2).astype(int); iy=np.round(Hh_/2-yy*ppm).astype(int); Cc=cl*(0.5+0.5*np.clip(-(NO@bl),0,1))[:,None]
    im=np.full((Hh_*Wd,3),.80); zb=np.full(Hh_*Wd,np.inf); lst=[]
    for dx in range(-rad,rad+1):
        for dy in range(-rad,rad+1):
            jx,jy=ix+dx,iy+dy; ok_=(jx>=0)&(jx<Wd)&(jy>=0)&(jy<Hh_); lin=jy[ok_]*Wd+jx[ok_]; np.minimum.at(zb,lin,d[ok_]); lst.append((ok_,lin))
    for ok_,lin in lst:
        w_=d[ok_]<=zb[lin]+1e-9; im[lin[w_]]=Cc[ok_][w_]
    return im.reshape(Hh_,Wd,3)
def speichern(im,name):
    Hh_,Wd,_=im.shape; rgba=np.concatenate([im,np.ones((Hh_,Wd,1))],2)[::-1].astype(np.float32)
    i=bpy.data.images.new(name,Wd,Hh_); i.pixels.foreach_set(rgba.ravel()); i.filepath_raw=W+name+'.png'; i.file_format='PNG'; i.save()
vs=[splat(b_,(0,0,1),(0,-.05,.9),1.25,1.86,430) for b_ in ((0,1,0),(0,-1,0),(-1,0,0),(1,0,0))]
speichern(np.concatenate(vs,1),'teile_alle')
bm_=np.isin(lab,[K['beinR'],K['beinL'],K['rumpf']]); cl=np.where(bm_[:,None],cl,np.array([.8,.8,.8])); co_s=co.copy(); co[~bm_]=(0,9,0)
vs=[splat(b_,(0,0,1),(0,-.05,.55),.9,1.1,500) for b_ in ((0,1,0),(-1,0,0),(1,0,0),(0,-1,0))]; co=co_s
speichern(np.concatenate(vs,1),'teile_beine'); print('FERTIG')
