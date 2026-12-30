# Gelenke messen (Frostschuetzin): Beine per Zuordnung zu zwei Polylinien, Arme ohne Aermel, Ansichten mit Raster.
import bpy, sys, os, math, numpy as np
A=sys.argv[sys.argv.index('--')+1:]; W,B=A[0].rstrip('/')+'/',A[1].rstrip('/')+'/'
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import netz, zeichnen, ppm, hsv, bild_lesen
bpy.ops.wm.open_mainfile(filepath=W+'frost_umbau.blend'); o=bpy.data.objects['Frost']
co,no,F,UVt,Lp,Pp=netz(o); x,y,z=co.T
BE=np.load(W+'bereiche.npz'); haar=BE['haar']; tuch=BE['tuch']; vc=BE['vc']; H,S,V=hsv(vc)
img=[i for i in bpy.data.images if i.name.startswith('Frost_Farbe')][0]; TEX=bild_lesen(img)
weiss=(S<.22)&(V>.62)
aermel=weiss&(np.abs(x)>.15)&(z>.55)&(z<1.47)&~haar&~tuch
koerper=~haar&~tuch&~aermel
np.save(B+'aermel_maske.npy',aermel)
def seg(P,a,b): q=b-a; t=np.clip(((P-a)@q)/(q@q),0,1); return np.linalg.norm(P-a-t[:,None]*q,axis=1)
def poly(P,pts): return np.min([seg(P,np.array(a),np.array(b)) for a,b in zip(pts[:-1],pts[1:])],0)
# --- Beine: Struempfe/Schuhe (z<.95), zwei Linien, abwechselnd zuordnen und Mittel je Hoehe
bein=koerper&(z<.96)&(np.abs(x)<.3)
LR={'R':[(-.085,-.07,.93),(-.03,-.10,.56),(-.12,.12,.14),(-.11,.10,.03)],'L':[(.085,-.07,.93),(.02,-.13,.55),(.045,-.21,.13),(.05,-.25,.03)]}
ZS=np.arange(.04,.95,.02)
for it in range(5):
    dR=poly(co,LR['R']); dL=poly(co,LR['L']); zu=np.where(dR<dL,0,1)
    neu={}
    for k,s in enumerate('RL'):
        m=bein&(zu==k)&(np.minimum(dR,dL)<.12); pts=[]
        for zz in ZS:
            q=m&(np.abs(z-zz)<.01)
            if q.sum()>8: pts.append(co[q].mean(0))
        neu[s]=np.array(pts)
    for s in 'RL':
        P_=neu[s]; LR[s]=[tuple(P_[np.argmin(np.abs(P_[:,2]-zz))]) for zz in (.92,.74,.56,.40,.22,.10)]
print('BEIN-MITTEN je Hoehe')
for s in 'RL':
    print(' ',s,' '.join('%.2f:(%.3f,%.3f)'%(p[2],p[0],p[1]) for p in neu[s]))
np.save(B+'bein_mitten.npy',np.array([neu['R'],neu['L']],dtype=object),allow_pickle=True)
# Knie: groesste Richtungsaenderung der Mittellinie zwischen z .40 und .75
for s in 'RL':
    P_=neu[s]; best=None
    for i in range(3,len(P_)-3):
        if not (.40<P_[i,2]<.75): continue
        a=P_[i]-P_[i-3]; b=P_[i+3]-P_[i]; w=math.degrees(math.acos(np.clip(a@b/np.linalg.norm(a)/np.linalg.norm(b),-1,1)))
        if best is None or w>best[0]: best=(w,P_[i])
    print('KNIE',s,'Knick %.1f Grad bei'%best[0],best[1].round(3))
# Fuss: tiefster und vorderster Punkt je Seite (Spitze), Ferse (hinten), Knoechel (Mitte bei z .13)
for s,k in (('R',0),('L',1)):
    dR=poly(co,LR['R']); dL=poly(co,LR['L']); m=bein&(z<.16)&((dR<dL) if s=='R' else (dL<=dR))
    P_=co[m]; sp=P_[np.argmin(P_[:,1])]; fe=P_[np.argmax(P_[:,1])]; bo=P_[P_[:,2]<.012]
    print('FUSS',s,'vorn',sp.round(3),'hinten',fe.round(3),'Boden n',len(bo),'Boden y %.3f..%.3f x %.3f..%.3f'%(bo[:,1].min(),bo[:,1].max(),bo[:,0].min(),bo[:,0].max()) if len(bo) else '')
# --- Arme ohne Aermel: Haut + Handschuh, Schnitte
arm=koerper&(z>.85)&(z<1.48)&(np.abs(x)>.13)
for s,sg in (('R',-1),('L',1)):
    P_=co[arm&(sg*x>0)]; print('ARM',s,'Punkte',len(P_))
    for zz in np.arange(1.46,.86,-.02):
        q=P_[np.abs(P_[:,2]-zz)<.006]
        if len(q)>5: print('   z %.2f n%3d x %.3f..%.3f (%.3f) y %.3f..%.3f'%(zz,len(q),q[:,0].min(),q[:,0].max(),q[:,0].mean(),q[:,1].min(),q[:,1].max()))
def raster_bild(im,mitte,blick,oben,groesse):
    Hh,Wd,_=im.shape; dv=np.array(blick,float); dv/=np.linalg.norm(dv); up=np.array(oben,float); xa=np.cross(up,dv); xa/=np.linalg.norm(xa); ya=np.cross(dv,xa); s=Hh/groesse; m0=np.array(mitte,float)
    for vec,n,achse in ((xa,Wd,1),(ya,Hh,0)):
        w0=m0@vec; lo=w0-(n/2)/s; hi=w0+(n/2)/s
        for k in np.arange(math.floor(lo/.02)*.02,hi,.02):
            p=int(round((k-w0)*s+n/2)); dick=abs(k/.1-round(k/.1))<1e-6
            if achse==1 and 0<=p<Wd: im[:,p]*=(.55 if dick else .85)
            if achse==0 and 0<=p<Hh: im[Hh-1-p,:]*=(.55 if dick else .85)
    return im
def ansicht(name,blick,mitte,groesse,res,maske,oben=(0,0,1)):
    sel=maske[F].all(1); im=zeichnen(co,F[sel],blick,oben=oben,mitte=mitte,groesse=groesse,res=res,tex=TEX,UVt=UVt[sel]); ppm(B+name+'.ppm',raster_bild(im,mitte,blick,oben,groesse))
ansicht('a_vorn',(0,-1,0),(0,0,1.15),.70,(1300,700),koerper&(z>.8))
ansicht('a_oben',(0,0,1),(0,0,1.15),.70,(1300,700),koerper&(z>.8)&(z<1.47),oben=(0,1,0))
ansicht('b_vorn',(0,-1,0),(0,0,.5),1.0,(700,1000),bein)
ansicht('b_seite',(-1,0,0),(0,0,.5),1.0,(700,1000),bein)
print('FERTIG')