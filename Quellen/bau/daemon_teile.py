# Schritt 2: Teile zuordnen. Aufruf: blender -b --python daemon_teile.py -- <work>
import bpy, sys, os, numpy as np, heapq
from mathutils import Vector
W=sys.argv[-1]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from daemon_masse import J,L,K
d=np.load(W+'netz.npz'); co,col,e=d['co'].astype(float),d['col'],d['E']; nv=len(co); x,y,z=co.T; ax=np.abs(x)
R,G,B=col.T; V=col.max(1); C=V-col.min(1); Sat=C/np.maximum(V,1e-6)
hue=np.where(C<1e-6,0,60*np.where(V==R,((G-B)/np.maximum(C,1e-6))%6,np.where(V==G,(B-R)/np.maximum(C,1e-6)+2,(R-G)/np.maximum(C,1e-6)+4)))
haut=((hue<32)|(hue>345))&(V>.33)&(Sat>.12)&(Sat<.62)
def seg(a,b):
    a,b=J[a],J[b]; q=b-a; t=np.clip(((co-a)@q)/(q@q),0,1); return np.linalg.norm(co-a-t[:,None]*q,axis=1)
lab=-np.ones(nv,int)
def put(n,m): lab[m&(lab<0)]=K[n]
sw=seg('griff','tip'); put('schwert',(z<.80)&(sw<.05)); put('schwert',(z<.95)&(z>.7)&(sw<.14)&(y<-.27)&(x<-.3))
a1,a2,a3=seg('shR','elR'),seg('elR','wrR'),seg('wrR','haR'); b1,b2,b3=seg('shL','elL'),seg('elL','wrL'),seg('wrL','haL')
bR=np.minimum(np.minimum(seg('hipR','kneeR'),seg('kneeR','ankR')),seg('ankR','toeR')); bL=np.minimum(np.minimum(seg('hipL','kneeL'),seg('kneeL','ankL')),seg('ankL','toeL'))
put('haare',(z>.86)&(y>.19)); put('haare',(z>1.2)&(z<1.45)&(y>.06)); put('haare',(z>1.3)&(z<1.45)&(y>.03)&(ax<.13)); put('haare',(z>.95)&(z<1.2)&(y>.125))
# Umhanghaelften (haengen an den Oberarmen) und Schleppe (am Guertel)
put('umhangR',(z>.5)&(z<.95)&(x<-.36)&(y>-.10)); put('umhangR',(z>.55)&(z<.75)&(x<-.29)&(y>.12)); put('umhangR',(z>.75)&(z<.95)&(x<-.21)&(y>.07)); put('umhangR',(z>=.95)&(z<1.12)&(x<-.21)&(y>-.13)&(y<.11))
put('umhangR',(z>1.10)&(z<1.24)&(x<-.135)&(x>-.32)&(np.minimum(a1,a2)>.05)&(y>-.17)&~haut)
put('umhangL',(z>.5)&(z<.95)&(x>.325)&(y>-.10)); put('umhangL',(z>.5)&(z<.75)&(x>.27)&(y>.14)); put('umhangL',(z>.75)&(z<.95)&(x>.21)&(y>.085)); put('umhangL',(z>=.95)&(z<1.10)&(x>.26)&(y>-.05)&(y<.11))
put('umhangL',(z>1.10)&(z<1.24)&(x>.13)&(np.minimum(b1,b2)>.05)&(y>-.06)&(y<.09)&~haut)
put('schleppe',(z>.45)&(z<.9)&(y>.05)&(ax<.2)); put('schleppe',(z<.12)&(y>.10))
put('schleppe',(z>.42)&(z<.66)&(ax>.175)&(ax<.27)&(y>-.19)&(y<.05))
put('schleppe',(z<.44)&(y>-.19)&(bL>.09)&(bR>.12)&(sw>.12)&~((ax>.30)&(y>.15)&(z>.12))&~((ax>.46)&(z>.22))&~((x<.16)&(y<-.12)))
put('schleppe',(z>.66)&(z<.95)&(x>-.245)&(x<-.17)&(y>-.2)&(y<.03)&(bR>.115)); put('schleppe',(z>.70)&(z<.92)&(x>.15)&(x<.24)&(y>-.19)&(y<.03)&(bL>.10)&~haut)
put('beinR',haut&(z<.92)&(bR<.12)&(bR<bL)); put('beinL',haut&(z<.92)&(bL<.12)&(bL<bR)); put('beinR',(z<.47)&(bR<.075)); put('beinL',(z<.47)&(bL<.068))
put('schurz',(z>.38)&(z<.75)&(y<-.17)&(x>.02)&(x<.155)&(bR>.10))
put('armR',(np.minimum(a2,a3)<.05)&(z<1.16)); put('armL',(np.minimum(b2,b3)<.05)&(z<1.15)); put('armL',(b3<.09)&(z<1.02)&(x>.33)); put('armR',(a3<.075)&(z>.97)&(z<1.08)&(y<-.27))
put('armR',haut&(a1<.07)&(x<-.17)); put('armL',haut&(b1<.07)&(x>.155))
put('armR',(z>1.29)&(z<1.37)&(x<-.175)&(y<-.03)); put('armL',(z>1.29)&(z<1.36)&(x>.165)&(y<.0)&(y>-.15))
put('kopf',(np.linalg.norm(co-np.array([-.012,-.15,1.60]),axis=1)<.15)&(z>1.5)); put('kopf',(z>1.56)&(ax>.12)); put('kopf',(z>1.47)&(ax>.15)&(y<-.12))
put('haare',(z>.95)&(z<1.42)&(y>.13)); put('haare',(z>1.40)&(y>.03))
put('rumpf',haut&(z>1.0)&(z<1.40)&(np.hypot(x-.01,y+.18)<.17)&(np.minimum(a1,b1)>.08)); put('rumpf',(z>1.13)&(z<1.24)&(np.hypot(x-.015,y+.19)<.13)); put('rumpf',haut&(z>1.38)&(z<1.45)&(ax<.10)&(y>-.24))
print('SEEDS',{n:int((lab==i).sum()) for n,i in K.items()},'frei',int((lab<0).sum())); seeds=lab.copy()
ln=np.linalg.norm(co[e[:,0]]-co[e[:,1]],axis=1); cd=np.linalg.norm(col[e[:,0]]-col[e[:,1]],axis=1); wt=ln*(1+14*cd)
nb=[[] for _ in range(nv)]
for (a,b),c in zip(e.tolist(),wt.tolist()): nb[a].append((b,c)); nb[b].append((a,c))
dist=np.where(lab>=0,0.,1e9).tolist(); lb=lab.tolist(); q=[(0.,i) for i in range(nv) if lb[i]>=0]; heapq.heapify(q)
while q:
    d_,i=heapq.heappop(q)
    if d_>dist[i]: continue
    for j,c in nb[i]:
        if d_+c<dist[j]: dist[j]=d_+c; lb[j]=lb[i]; heapq.heappush(q,(d_+c,j))
lab=np.array(lb)
# Grenzen glaetten, danach lose Inseln (unter 4 % ihres Teils) dem Nachbarteil geben
src=np.r_[e[:,0],e[:,1]]; dst=np.r_[e[:,1],e[:,0]]; od=np.argsort(src,kind='stable'); src=src[od]; dst=dst[od]; us,st0=np.unique(src,return_index=True); deg=np.diff(np.r_[st0,len(src)]); H=np.eye(len(L),dtype=np.float32)[lab]
for _ in range(25): H[us]=.4*H[us]+.6*np.add.reduceat(H[dst],st0,axis=0)/deg[:,None]
lab=H.argmax(1); weg=0
lab[(((lab==K['beinL'])&(bL>.088))|((lab==K['beinR'])&(bR>.092)&(y>-.2)))&(z<.47)&~haut]=K['schleppe']
for runde in range(4):
    par=np.arange(nv); g=lab[e[:,0]]==lab[e[:,1]]; ea,eb=e[g].T
    while True: # Inselnummern ausbreiten
        p2=par.copy(); np.minimum.at(p2,ea,par[eb]); np.minimum.at(p2,eb,par[ea]); p2=p2[p2]
        if (p2==par).all(): break
        par=p2
    u_,inv,n_=np.unique(par,return_inverse=True,return_counts=True); ges=np.bincount(lab,minlength=len(L)); klein=n_<np.where(np.isin(lab[u_],[K['beinR'],K['beinL']]),.15,.04)*ges[lab[u_]]
    if not klein.any(): break
    ea,eb=e[~g].T; A_=np.r_[ea,eb]; B_=np.r_[eb,ea]; neu=lab.copy()
    for c_ in np.where(klein)[0]:
        m=inv[A_]==c_
        if m.any(): neu[inv==c_]=np.bincount(lab[B_[m]]).argmax(); weg+=1
    lab=neu
print('INSELN umgehaengt',weg,'TEILE',{n:int((lab==i).sum()) for n,i in K.items()})
np.savez(W+'teile.npz',lab=lab,seeds=seeds)
bpy.ops.wm.open_mainfile(filepath=W+'daemon_basis.blend'); o=bpy.data.objects['Daemonin']; me=o.data
pal=np.array([[1,.5,.5],[1,.9,.1],[.7,.7,.7],[1,.1,.1],[.1,.3,1],[0,1,1],[0,.55,.3],[.6,1,.2],[1,.45,0],[.6,0,1],[1,.4,1],[.35,.18,.05],[0,0,0]])
for nm,arr in (('seed',seeds),('lab',lab)):
    a=me.color_attributes.new(nm,'FLOAT_COLOR','POINT'); c=np.ones((nv,4),np.float32); c[:,:3]=pal[arr]; a.data.foreach_set('color',c.ravel())
sc=bpy.context.scene; sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='VERTEX'; sh.light='STUDIO'; sc.view_settings.view_transform='Standard'
cam=bpy.data.cameras.new('c2'); cc=bpy.data.objects.new('c2',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'; cam.ortho_scale=1.9; cam.clip_end=20; X,Y=640,820; sc.render.resolution_x=X; sc.render.resolution_y=Y
rows=[]
for nm,vs in (('lab',[((0,-1,0),.01),((0,1,0),.01),((0,1,0),4.93),((1,0,0),.01),((-1,0,0),.01)]),):
    me.color_attributes.active_color=me.color_attributes[nm]; ro=[]
    for dv,cl in vs:
        dv=Vector(dv); cc.location=Vector((0,0,.9))+dv*5; cc.rotation_euler=(-dv).to_track_quat('-Z','Y').to_euler(); cam.clip_start=cl; sc.render.filepath=W+'tmp.png'; bpy.ops.render.render(write_still=True)
        i=bpy.data.images.load(W+'tmp.png'); a=np.empty(X*Y*4,np.float32); i.pixels.foreach_get(a); ro.append(a.reshape(Y,X,4)); bpy.data.images.remove(i)
    rows.append(np.concatenate(ro,1))
for nm,a in zip(('lab',),rows):
    i=bpy.data.images.new(nm,a.shape[1],a.shape[0]); i.pixels.foreach_set(a.ravel()); i.filepath_raw=W+'teile_%s.png'%nm; i.file_format='PNG'; i.save()