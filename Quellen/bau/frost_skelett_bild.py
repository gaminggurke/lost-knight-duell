# Kontrolle der Gelenkpunkte (frost_masse.J) auf dem Umbau-Netz: CPU-Bilder vorn/seitlich/oben mit eingezeichnetem Skelett. Nur CPU.
# Aufruf: blender -b -Y --python frost_skelett_bild.py -- <work/frost> <ausgabe.ppm>
import bpy, sys, os, numpy as np
A=sys.argv[sys.argv.index('--')+1:]; W,OUT=A[0].rstrip('/')+'/',A[1]
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import netz, zeichnen, ppm, bild_lesen
from frost_masse import J
bpy.ops.wm.open_mainfile(filepath=W+'frost_umbau.blend'); o=bpy.data.objects['Frost']
co,no,F,UVt,Lp,Pp=netz(o)
img=[i for i in bpy.data.images if i.name.startswith('Frost_Farbe')][0]; TEX=bild_lesen(img)
BONES=[('pel','wai'),('wai','che'),('che','nec'),('nec','hea'),('hea','top')]
for s in 'RL': BONES+=[('cl'+s,'sh'+s),('sh'+s,'el'+s),('el'+s,'wr'+s),('wr'+s,'ha'+s),('hip'+s,'knee'+s),('knee'+s,'ank'+s),('ank'+s,'toe'+s),('pel','hip'+s),('che','cl'+s)]
FARB={'R':(1,.1,.1),'L':(.1,.4,1),'M':(.1,.9,.2)}
def proj(P,blick,oben,mitte,groesse,res):
    d=np.array(blick,float); d/=np.linalg.norm(d); up=np.array(oben,float); x=np.cross(up,d); x/=np.linalg.norm(x); y=np.cross(d,x)
    Wd,Hh=res; s=Hh/groesse; q=np.atleast_2d(P)-np.array(mitte); return np.stack([q@x*s+Wd/2,Hh-1-(q@y*s+Hh/2)],1)
def bild(blick,mitte,groesse,res,oben=(0,0,1),maske=None):
    FF=F if maske is None else F[maske[F].all(1)]; UU=UVt if maske is None else UVt[maske[F].all(1)]
    im=zeichnen(co,FF,blick,oben=oben,mitte=mitte,groesse=groesse,res=res,tex=TEX,UVt=UU)*.75+.25*.8
    for a,b in BONES:
        sd=a[-1] if a[-1] in 'RL' and a not in ('pel','che') else (b[-1] if b[-1] in 'RL' else 'M'); c=FARB[sd]
        for t in np.linspace(0,1,200):
            p=proj(J[a]*(1-t)+J[b]*t,blick,oben,mitte,groesse,res)[0]; xi,yi=int(p[0]),int(p[1])
            if 1<=xi<res[0]-2 and 1<=yi<res[1]-2: im[yi-1:yi+2,xi-1:xi+2]=c
    for k,v in J.items():
        p=proj(v,blick,oben,mitte,groesse,res)[0]; xi,yi=int(p[0]),int(p[1])
        if 3<=xi<res[0]-4 and 3<=yi<res[1]-4: im[yi-3:yi+4,xi-3:xi+4]=(1,1,0)
    return im
x,y,z=co.T
r1=np.concatenate([bild((0,-1,0),(0,-.05,.9),1.9,(900,1700)),bild((-1,0,0),(0,-.05,.9),1.9,(900,1700)),bild((1,0,0),(0,-.05,.9),1.9,(900,1700))],1)
ppm(OUT,r1)
r2=np.concatenate([bild((0,0,1),(0,-.1,1.15),1.0,(1300,1000),oben=(0,1,0),maske=(z<1.47)),bild((0,-1,0),(0,-.1,1.15),1.0,(1300,1000))],0)
ppm(OUT.replace('.ppm','_2.ppm'),r2)
print('FERTIG')
