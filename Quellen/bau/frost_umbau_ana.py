# Analyse: Punktfarben-Klassen als Punktwolkenbilder (nur CPU). Aufruf: blender -b -Y --python frost_umbau_ana.py -- <netz.npz> <ausgabeordner>
import bpy, sys, os, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import hsv, splat, ppm
arg=sys.argv[sys.argv.index('--')+1:]; D,AUS=arg[0],arg[1]
d=np.load(D); co,no,vc=d['co'],d['no'],d['vc']; x,y,z=co.T
h,s,v=hsv(vc)
K={}
K['haut']=(h>=5)&(h<=40)&(s>=.12)&(s<.55)&(v>=.55)
K['anzug']=(h<=45)&(s>=.12)&(v>=.10)&(v<.55)&~K['haut']
K['dunkel']=(v<.30)|((s<.15)&(v<.45))
K['gold']=(h>=28)&(h<=62)&(s>=.35)&(v>=.35)
K['weiss']=(s<.12)&(v>=.70)
K['blau']=(h>=195)&(h<=250)&(s>=.25)&~K['dunkel']
K['lila']=(h>=215)&(h<=290)&(s>=.06)&(s<.25)&(v>=.55)&~K['weiss']
K['rot']=((h<15)|(h>335))&(s>=.45)&(v>=.30)
K['violett']=(h>250)&(h<=335)&(s>=.18)
farbe=dict(haut=(1,.75,.6),anzug=(.5,.3,.15),dunkel=(.1,.1,.1),gold=(1,.8,0),weiss=(1,1,1),blau=(.1,.3,1),lila=(.7,.6,1),rot=(1,0,0),violett=(.8,0,1))
lab=np.full(len(co),-1); kf=np.full((len(co),3),.5)
for i,(n,m) in enumerate(K.items()):
    mm=m&(lab<0); lab[mm]=i; kf[mm]=farbe[n]; print('KLASSE',n,int(mm.sum()))
print('ohne',int((lab<0).sum()))
kf[lab<0]=(0,1,0)
bilder=[]
for blick in ((0,-1,0),(1,0,0),(0,1,0),(-1,0,0)):
    a=splat(co,vc,no,blick); b=splat(co,kf,no,blick); bilder.append(np.concatenate([a,b],0))
ppm(os.path.join(AUS,'ana_klassen.ppm'),np.concatenate(bilder,1))
# Kopf gross
kb=[]
for blick in ((0,-1,0),(1,0,0),(-1,0,0),(0,1,0)):
    a=splat(co,vc,no,blick,mitte=(-.01,-.08,1.62),groesse=.42,res=(600,600),r=2); b=splat(co,kf,no,blick,mitte=(-.01,-.08,1.62),groesse=.42,res=(600,600),r=2); kb.append(np.concatenate([a,b],0))
ppm(os.path.join(AUS,'ana_kopf.ppm'),np.concatenate(kb,1))
np.save(os.path.join(AUS,'klassen.npy'),lab)