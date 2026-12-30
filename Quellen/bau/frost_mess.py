# Messen (Frostschuetzin): Bereiche je Punkt aus den Originalfarben (vor dem Umfaerben) speichern, Schnitte fuer Beine/Arme,
# Ansichten mit Raster (2 cm hell, 10 cm dunkel) fuer frost_masse.py. Nur CPU.
# Aufruf: blender -b -Y --python frost_mess.py -- <work/frost> <nachgeo.npz> <bildordner>
import bpy, sys, os, math, numpy as np
A=sys.argv[sys.argv.index('--')+1:]; W,NG,B=A[0].rstrip('/')+'/',A[1],A[2].rstrip('/')+'/'
os.makedirs(B,exist_ok=True); sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import netz, zeichnen, ppm, hsv, bild_lesen
from frost_umbau_farbe import bereiche, punktfarben
bpy.ops.wm.open_mainfile(filepath=W+'frost_umbau.blend'); o=bpy.data.objects['Frost']
co,no,F,UVt,Lp,Pp=netz(o); nv=len(co); x,y,z=co.T
d=np.load(NG); print('VERGLEICH Cache',d['co'].shape,co.shape,'max Abweichung',float(np.abs(d['co']-co).max()) if d['co'].shape==co.shape else 'FORM')
C1=d['C1'].astype(np.float32); O1=d['O1'].astype(np.float32)
vc0,vo0=punktfarben(F,UVt,C1,O1,nv)
haar,haut,netz_,tuch,info=bereiche(co,F,vc0,vo0,print)
img=[i for i in bpy.data.images if i.name.startswith('Frost_Farbe')][0]; TEX=bild_lesen(img)
vc1,vo1=punktfarben(F,UVt,TEX,TEX,nv)
tmp=W+'bereiche.neu.npz'
with open(tmp,'wb') as f_: np.savez(f_,haar=haar,haut=haut,netz=netz_,tuch=tuch,vc_alt=vc0.astype(np.float32),vc=vc1.astype(np.float32),co=co.astype(np.float32))
os.replace(tmp,W+'bereiche.npz'); print('BEREICHE gespeichert',{k:int(v.sum()) for k,v in (('haar',haar),('haut',haut),('netz',netz_),('tuch',tuch))})
H,S,V=hsv(vc1); dunkel=(V<.45)&(H>190)&(H<260)&(S>.3); hautf=((H<45)|(H>330))&(S>.08)&(V>.5); weiss=(S<.2)&(V>.7)
koerper=~haar&~tuch
# Beine: Schnitte (Struempfe/Haut), Haufen in x
print('BEINE (z: Haufen x/y Mitte, Breite)')
for zz in np.arange(.06,.96,.04):
    m=koerper&(np.abs(z-zz)<.006)&(np.abs(x)<.3)&(dunkel|hautf|(z<.2))
    if m.sum()<10: continue
    P=co[m]; o_=np.argsort(P[:,0]); xs=P[o_,0]; gap=np.diff(xs); k=np.argmax(gap) if len(gap) else 0
    if len(gap) and gap[k]>.012:
        a,b=P[o_[:k+1]],P[o_[k+1:]]; print('  z %.2f  A %s n%d  B %s n%d  Luecke %.3f'%(zz,a.mean(0).round(3),len(a),b.mean(0).round(3),len(b),gap[k]))
    else: print('  z %.2f  eins %s n%d  x %.3f..%.3f'%(zz,P.mean(0).round(3),len(P),xs.min(),xs.max()))
# Arme: rechter Arm haengt (Schnitte in z), linker Arm (Schnitte entlang x)
print('ARM R (z: Mitte)')
for zz in np.arange(1.44,.86,-.03):
    m=koerper&(np.abs(z-zz)<.006)&(x<-.14)&(dunkel|hautf)
    if m.sum()>6: P=co[m]; print('  z %.2f %s n%d x %.3f..%.3f y %.3f..%.3f'%(zz,P.mean(0).round(3),len(P),P[:,0].min(),P[:,0].max(),P[:,1].min(),P[:,1].max()))
print('ARM L (x: Mitte)')
for xx in np.arange(.14,.50,.03):
    m=koerper&(np.abs(x-xx)<.006)&(z>.95)&(z<1.48)&(dunkel|hautf)
    if m.sum()>6: P=co[m]; print('  x %.2f %s n%d z %.3f..%.3f y %.3f..%.3f'%(xx,P.mean(0).round(3),len(P),P[:,2].min(),P[:,2].max(),P[:,1].min(),P[:,1].max()))
# Rumpf-Mitte je Hoehe (Anzug/Haut, ohne Haare/Tuch/Aermel)
print('RUMPF (z: Mitte, x-Breite, y-Tiefe)')
for zz in np.arange(.90,1.62,.04):
    m=koerper&(np.abs(z-zz)<.006)&(np.abs(x)<.20)&~weiss
    if m.sum()>10: P=co[m]; print('  z %.2f %s n%d x %.3f..%.3f y %.3f..%.3f'%(zz,P.mean(0).round(3),len(P),P[:,0].min(),P[:,0].max(),P[:,1].min(),P[:,1].max()))
# Ansichten mit Raster
def raster_bild(im,mitte,blick,oben,groesse):
    Hh,Wd,_=im.shape; dv=np.array(blick,float); dv/=np.linalg.norm(dv); up=np.array(oben,float); xa=np.cross(up,dv); xa/=np.linalg.norm(xa); ya=np.cross(dv,xa); s=Hh/groesse; m0=np.array(mitte,float)
    for vec,n,achse in ((xa,Wd,1),(ya,Hh,0)):
        w0=m0@vec; lo=w0-(n/2)/s; hi=w0+(n/2)/s
        for k in np.arange(math.floor(lo/.02)*.02,hi,.02):
            p=int(round((k-w0)*s+n/2)); dick=abs(k/.1-round(k/.1))<1e-6
            if achse==1 and 0<=p<Wd: im[:,p]*=(.55 if dick else .85)
            if achse==0 and 0<=p<Hh: im[Hh-1-p,:]*=(.55 if dick else .85)
    return im
def ansicht(name,blick,mitte,groesse,res,maske=None,oben=(0,0,1),farbe=None):
    FF=F if maske is None else F[maske[F].all(1)]
    kw=dict(tex=TEX,UVt=UVt if maske is None else UVt[maske[F].all(1)]) if farbe is None else dict(vfarbe=farbe)
    im=zeichnen(co,FF,blick,oben=oben,mitte=mitte,groesse=groesse,res=res,**kw); im=raster_bild(im,mitte,blick,oben,groesse); ppm(B+name+'.ppm',im)
fc=vc1.copy(); fc[haar]=(1,.3,1); fc[tuch]=(.2,.9,.9)
ansicht('m_vorn',(0,-1,0),(0,0,.9),1.9,(1000,1900))
ansicht('m_seite',(-1,0,0),(0,0,.9),1.9,(1000,1900))
ansicht('m_oben_vorn',(0,-1,0),(0,0,1.22),.8,(1100,800),maske=koerper)
ansicht('m_oben_seiteR',(-1,0,0),(0,0,1.22),.8,(900,800),maske=koerper&(x<.05))
ansicht('m_oben_seiteL',(1,0,0),(0,0,1.22),.8,(900,800),maske=koerper&(x>-.05))
ansicht('m_oben_draufsicht',(0,0,1),(0,0,1.2),.9,(1100,900),maske=koerper&(z<1.47),oben=(0,1,0))
ansicht('m_beine_vorn',(0,-1,0),(0,0,.5),1.0,(800,1000),maske=koerper&(z<1.05))
ansicht('m_beine_seite',(-1,0,0),(0,0,.5),1.0,(800,1000),maske=koerper&(z<1.05))
ansicht('m_bereiche',(0,-1,0),(0,0,.9),1.9,(1000,1900),farbe=fc)
print('FERTIG')