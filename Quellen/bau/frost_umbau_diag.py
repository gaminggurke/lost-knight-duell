# Wegwerf-Diagnose: Netz-Zusammenhang und Farben der Teile (neues Netz nach geo)
import bpy, sys, os, numpy as np
arg=sys.argv[sys.argv.index('--')+1:]; W,VS,BAU=arg[0],arg[1],arg[2]
sys.path.insert(0,BAU)
from frost_hilfe import raster, abtasten, hsv, ppm
d=np.load(os.path.join(VS,'nachgeo.npz')); co=d['co']; F=d['F']; UVt=d['UVt']; C1=d['C1'].astype(np.float32); O1=d['O1'].astype(np.float32)
nv=len(co)
uvi=.7*UVt+.3*UVt.mean(1,keepdims=True); vc=np.zeros((nv,3)); vo=np.zeros((nv,3)); n_=np.zeros(nv)
np.add.at(vc,F.ravel(),abtasten(C1,uvi)[...,:3].reshape(-1,3)); np.add.at(vo,F.ravel(),abtasten(O1,uvi)[...,:3].reshape(-1,3)); np.add.at(n_,F.ravel(),1)
vc/=np.maximum(n_[:,None],1); vo/=np.maximum(n_[:,None],1); H,S,V=hsv(vc)
E=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1),axis=0)
par=np.arange(nv)
def find(a):
    r=a
    while par[r]!=r: r=par[r]
    while par[a]!=r: par[a],a=r,par[a]
    return r
for a,b in E:
    ra,rb=find(a),find(b)
    if ra!=rb: par[ra]=rb
root=np.array([find(i) for i in range(nv)])
u,inv,cnt=np.unique(root,return_inverse=True,return_counts=True)
order=np.argsort(-cnt)
print('KOMPONENTEN',len(u),'groesste',cnt[order[:10]].tolist())
blau=(H>=190)&(H<=300)&(S>=.12)
for k in order[:60]:
    m=inv==k
    if cnt[k]<30: break
    c=co[m]
    print('K%4d n%6d'%(k,cnt[k]),'x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f'%(c[:,0].min(),c[:,0].max(),c[:,1].min(),c[:,1].max(),c[:,2].min(),c[:,2].max()),'blau %.2f'%blau[m].mean(),'H %.0f S %.2f V %.2f met %.2f'%(np.median(H[m]),np.median(S[m]),np.median(V[m]),np.median(vo[m,2])))
np.savez(os.path.join(VS,'vneu.npz'),vc=vc,vo=vo,komp=inv,E=E)
print('DIAG fertig')