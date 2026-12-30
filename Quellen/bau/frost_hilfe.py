# Hilfsfunktionen fuer den Umbau der Frostschuetzin (nur numpy/bpy). Wird von frost_umbau*.py importiert.
import numpy as np, os, zlib, struct

def netz(o):
    """Punkte, Dreiecke, UV je Dreiecksecke, Punktnormalen"""
    me=o.data; me.calc_loop_triangles()
    nv=len(me.vertices); co=np.empty(nv*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
    no=np.empty(nv*3); me.vertices.foreach_get('normal',no); no=no.reshape(-1,3)
    nt=len(me.loop_triangles); F=np.empty(nt*3,np.int64); me.loop_triangles.foreach_get('vertices',F); F=F.reshape(-1,3)
    L=np.empty(nt*3,np.int64); me.loop_triangles.foreach_get('loops',L); L=L.reshape(-1,3)
    uv=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
    P=np.empty(nt,np.int64); me.loop_triangles.foreach_get('polygon_index',P)
    return co,no,F,uv[L],L,P

def bild_lesen(img):
    w,h=img.size; a=np.empty(w*h*4,np.float32); img.pixels.foreach_get(a); return a.reshape(h,w,4)  # Zeile 0 = unten (v=0)

def bild_schreiben(img,a):
    img.pixels.foreach_set(np.ascontiguousarray(a,np.float32).ravel()); img.update()

def abtasten(t,uv):
    h,w=t.shape[:2]; x=np.clip((uv[...,0]*w).astype(int),0,w-1); y=np.clip((uv[...,1]*h).astype(int),0,h-1); return t[y,x]

def hsv(rgb):
    r,g,b=rgb[...,0],rgb[...,1],rgb[...,2]; v=rgb.max(-1); c=v-rgb.min(-1); s=np.where(v>1e-6,c/np.maximum(v,1e-6),0)
    cc=np.maximum(c,1e-6)
    h=np.where(v==r,((g-b)/cc)%6,np.where(v==g,(b-r)/cc+2,(r-g)/cc+4))*60
    return np.where(c<1e-6,0,h),s,v

def raster(UVt,W,H):
    """Dreiecke im UV-Raum rastern. Gibt (texel_y, texel_x, dreieck, baryzentrisch(3)) fuer alle Texelmitten in Dreiecken."""
    p=UVt*np.array([W,H])-0.5
    lo=np.floor(p.min(1)).astype(int)+0; hi=np.ceil(p.max(1)).astype(int)
    ys,xs,ts,bs=[],[],[],[]
    sw=hi-lo+1; key=np.minimum(sw[:,0],40)*64+np.minimum(sw[:,1],40)
    for k in np.unique(key):
        idx=np.where(key==k)[0]; w_,h_=k//64,k%64
        if w_>=40 or h_>=40:  # sehr grosse Dreiecke einzeln
            for t in idx: _einzeln(p[t],np.maximum(lo[t],0),np.minimum(hi[t],[W-1,H-1]),t,ys,xs,ts,bs)
            continue
        gx,gy=np.meshgrid(np.arange(w_),np.arange(h_)); gx=gx.ravel(); gy=gy.ravel()
        for s in range(0,len(idx),20000):
            I=idx[s:s+20000]; X=lo[I,0][:,None]+gx[None]; Y=lo[I,1][:,None]+gy[None]
            a,b,c=p[I,0],p[I,1],p[I,2]
            d=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1]); d=np.where(np.abs(d)<1e-12,1e-12,d)
            l0=((b[:,1,None]-c[:,1,None])*(X-c[:,0,None])+(c[:,0,None]-b[:,0,None])*(Y-c[:,1,None]))/d[:,None]
            l1=((c[:,1,None]-a[:,1,None])*(X-c[:,0,None])+(a[:,0,None]-c[:,0,None])*(Y-c[:,1,None]))/d[:,None]
            l2=1-l0-l1; m=(l0>=-1e-6)&(l1>=-1e-6)&(l2>=-1e-6)&(X>=0)&(X<W)&(Y>=0)&(Y<H)
            r_,c_=np.nonzero(m); ys.append(Y[r_,c_]); xs.append(X[r_,c_]); ts.append(I[r_]); bs.append(np.stack([l0[r_,c_],l1[r_,c_],l2[r_,c_]],1))
    return np.concatenate(ys),np.concatenate(xs),np.concatenate(ts),np.concatenate(bs)

def _einzeln(p,lo,hi,t,ys,xs,ts,bs):
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1)); X=X.ravel(); Y=Y.ravel(); a,b,c=p
    d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]); d=d if abs(d)>1e-12 else 1e-12
    l0=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/d; l1=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/d; l2=1-l0-l1
    m=(l0>=-1e-6)&(l1>=-1e-6)&(l2>=-1e-6)
    ys.append(Y[m]); xs.append(X[m]); ts.append(np.full(m.sum(),t)); bs.append(np.stack([l0[m],l1[m],l2[m]],1))

def ppm(pfad,a):
    """a: (h,w,3) float 0..1, Zeile 0 = oben"""
    b=(np.clip(a,0,1)*255+.5).astype(np.uint8); h,w=b.shape[:2]
    with open(pfad,'wb') as f: f.write(b'P6\n%d %d\n255\n'%(w,h)); f.write(b.tobytes())

def splat(co,farbe,no,blick,oben=(0,0,1),mitte=(0,0,.9),groesse=1.95,res=(700,930),r=1,licht=True):
    """Punktwolke als Bild (orthogonal, z-Puffer). blick = Richtung von der Figur zur Kamera."""
    d=np.array(blick,float); d/=np.linalg.norm(d); up=np.array(oben,float); x=np.cross(up,d); x/=np.linalg.norm(x); y=np.cross(d,x)
    q=co-np.array(mitte); W,H=res; s=H/groesse
    px=(q@x*s+W/2).astype(int); py=(H/2-q@y*s).astype(int); z=q@d
    zb=np.full(H*W,-1e9); col=np.full((H*W,3),.82)
    sh=np.clip(.35+.65*np.abs(no@d),0,1) if licht else np.ones(len(co))
    offs=[(i,j) for i in range(-r,r+1) for j in range(-r,r+1)]
    for i,j in offs:
        X=px+i; Y=py+j; m=(X>=0)&(X<W)&(Y>=0)&(Y<H); k=Y[m]*W+X[m]; np.maximum.at(zb,k,z[m])
    for i,j in offs:
        X=px+i; Y=py+j; m=(X>=0)&(X<W)&(Y>=0)&(Y<H); k=Y[m]*W+X[m]; ok=z[m]>=zb[k]-1e-9; col[k[ok]]=farbe[m][ok]*sh[m][ok,None]
    return col.reshape(H,W,3)
def zeichnen(co,F,blick,oben=(0,0,1),mitte=(0,0,.9),groesse=1.95,res=(700,930),vfarbe=None,tex=None,UVt=None,ffarbe=None,flach=False,grund=(.82,.82,.84)):
    """Dreiecke auf der CPU zeichnen (orthogonal, z-Puffer, einfaches Studiolicht). Rueckgabe (H,W,3), Zeile 0 = oben."""
    d=np.array(blick,float); d/=np.linalg.norm(d); up=np.array(oben,float); x=np.cross(up,d); x/=np.linalg.norm(x); y=np.cross(d,x)
    W,H=res; s=H/groesse; q=co-np.array(mitte)
    sx=q@x*s+W/2; sy=q@y*s+H/2; z=q@d
    Pn=np.stack([sx/W,sy/H],-1)[F]
    m=(Pn[...,0].max(1)>=0)&(Pn[...,0].min(1)<=1)&(Pn[...,1].max(1)>=0)&(Pn[...,1].min(1)<=1)
    sel=np.where(m)[0]
    ys,xs,ts,bs=raster(Pn[sel],W,H); ts=sel[ts]
    dep=(bs*z[F[ts]]).sum(1); idx=ys*W+xs
    zb=np.full(W*H,-1e9); np.maximum.at(zb,idx,dep); k=dep>=zb[idx]-1e-9
    ys,xs,ts,bs,idx=ys[k],xs[k],ts[k],bs[k],idx[k]
    if tex is not None: uv=(bs[:,:,None]*UVt[ts]).sum(1); c=abtasten(tex,uv)[:,:3]
    elif vfarbe is not None: c=(bs[:,:,None]*vfarbe[F[ts]]).sum(1)
    elif ffarbe is not None: c=ffarbe[ts]
    else: c=np.full((len(ts),3),.8)
    v0,v1,v2=co[F[:,0]],co[F[:,1]],co[F[:,2]]; fn=np.cross(v1-v0,v2-v0); fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-12)
    if flach: n=fn[ts]
    else:
        vn=np.zeros_like(co); np.add.at(vn,F[:,0],fn); np.add.at(vn,F[:,1],fn); np.add.at(vn,F[:,2],fn); vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-12)
        n=(bs[:,:,None]*vn[F[ts]]).sum(1); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
    L1=d*.6+x*(-.55)+y*.6; L1/=np.linalg.norm(L1); L2=d*.7+x*.6+y*.1; L2/=np.linalg.norm(L2)
    sh=.30+.62*np.clip(n@L1,0,1)+.22*np.clip(n@L2,0,1)+.10*np.clip(n@d,0,1)
    img=np.tile(np.array(grund,float),(H*W,1)); img[idx]=np.clip(c*sh[:,None],0,1)
    return img.reshape(H,W,3)[::-1]