# Umbau Frostschuetzin, Schritt 0: Netz und Texturen als npz fuer schnelle Analysen. Aufruf: blender -b -Y --python frost_umbau_daten.py -- <work/frost> <ausgabe.npz>
import bpy, sys, os, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from frost_hilfe import netz, bild_lesen, abtasten, raster
arg=sys.argv[sys.argv.index('--')+1:]; W,AUS=arg[0],arg[1]
bpy.ops.wm.open_mainfile(filepath=os.path.join(W,'frost_basis.blend'))
o=bpy.data.objects['Frost']; co,no,F,UVt,L,P=netz(o)
mat=o.data.materials[0]; tex={}
for n in mat.node_tree.nodes:
    if n.type=='TEX_IMAGE': tex[n.image.name.split('_')[0]]=n.image; print('TEX',n.image.name,n.image.colorspace_settings.name)
C=bild_lesen(tex['Color']); O=bild_lesen(tex['ORM']); N=bild_lesen(tex['NormalGL'])
# Texelzuordnung
H,Wd=C.shape[:2]; ty,tx,tt,tb=raster(UVt,Wd,H); print('TEXEL belegt',len(ty),'von',H*Wd)
# Punktfarbe: Mittel ueber die Ecken
cf=abtasten(C,UVt)[...,:3]; vc=np.zeros((len(co),3)); n_=np.zeros(len(co)); np.add.at(vc,F.ravel(),cf.reshape(-1,3)); np.add.at(n_,F.ravel(),1); vc/=np.maximum(n_,1)[:,None]
np.savez_compressed(AUS,co=co,no=no,F=F,UVt=UVt,vc=vc,C=(C[...,:3]*255+.5).astype(np.uint8),O=(O[...,:3]*255+.5).astype(np.uint8),N=(N[...,:3]*255+.5).astype(np.uint8),ty=ty.astype(np.int16),tx=tx.astype(np.int16),tt=tt.astype(np.int32),tb=tb.astype(np.float32))
print('GESPEICHERT',AUS,'V',len(co),'T',len(F))