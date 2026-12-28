# Daemonenkoenigin: Nacharbeit am Rock und an der Haut. Kette: ... -> daemon_rock.py -> hier -> daemon_export.py.
# Aufruf: blender -b --python daemon_rock2.py -- <work>. Liest work/daemon_rock.blend, schreibt work/daemon_rock2.blend.
# - Die zwei langen Seitenteile des Rocks fallen weg (alle Stoffinseln, die unter die Rueschen reichen); Knochen ohne Gewicht
#   (Enden der Ketten bzw. ganze Ketten) werden entfernt, ihre Restgewichte gehen an das naechste verbleibende Glied.
# - Haut an Po, Hueften und Oberschenkeln: um die Flicken (daemon_rock.py 1b) wird die Hauttextur weich auf die Flickenfarbe
#   ueberblendet (Farbe, Rauheit/Glanz, Normalen glatt), Baender und Stoff (dunkel) bleiben unberuehrt.
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'daemon_rock.blend')
ao=bpy.data.objects['Skelett']; rk=bpy.data.objects['Rock']; dm=bpy.data.objects['Daemonin']
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
# ---------------------------------------------------------------- 1. Seitenteile weg
SEITE_Z=.866 # die Rueschen enden ueberall hoeher (vorne gerader Saum bei 0,869); was tiefer reicht, sind Seitenteile und ihre Ansaetze
me=rk.data; bm=bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table(); seen=set(); weg=[]
for v0 in bm.verts:
    if v0 in seen: continue
    st=[v0]; seen.add(v0); g=[]
    while st:
        v=st.pop(); g.append(v)
        for e in v.link_edges:
            w=e.other_vert(v)
            if w not in seen: seen.add(w); st.append(w)
    if min(v.co.z for v in g)<SEITE_Z: weg+=g
bmesh.ops.delete(bm,geom=weg,context='VERTS'); bm.to_mesh(me); bm.free()
print('ROCK2 Seitenteile weg: Punkte',len(weg),'bleiben',len(me.vertices))
# Knochen ohne Gewicht entfernen (Kettenende bzw. ganze Kette)
gn=[g.name for g in rk.vertex_groups]; mx={n:0.0 for n in gn}
for v in me.vertices:
    for e in v.groups: mx[gn[e.group]]=max(mx[gn[e.group]],e.weight)
ketten={}
for b in ao.data.bones:
    if b.name.startswith('rock'):
        k,j=b.name[4:].split('_'); ketten.setdefault(int(k),[]).append(int(j))
weg_b=[]; ziel={}
for k,js in sorted(ketten.items()):
    js=sorted(js); bleib=[j for j in js if mx.get(f'rock{k}_{j}',0)>.02]; last=max(bleib) if bleib else -1
    for j in js:
        if j>last: weg_b.append(f'rock{k}_{j}'); ziel[f'rock{k}_{j}']=f'rock{k}_{last}' if last>=0 else 'hips'
    print('ROCK2 Kette',k,'Glieder',len(js),'->',last+1)
for v in me.vertices: # Restgewichte an das verbleibende Glied
    for e in list(v.groups):
        n=gn[e.group]
        if n in ziel:
            w=e.weight; rk.vertex_groups[n].remove([v.index])
            if w>0: rk.vertex_groups[ziel[n]].add([v.index],w,'ADD')
for n in weg_b:
    if n in rk.vertex_groups: rk.vertex_groups.remove(rk.vertex_groups[n])
bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for n in weg_b: ao.data.edit_bones.remove(ao.data.edit_bones[n])
bpy.ops.object.mode_set(mode='OBJECT')
n_fc=0
for a in bpy.data.actions:
    for ly in a.layers:
        for st in ly.strips:
            for sl in a.slots:
                cb=st.channelbag(sl)
                if not cb: continue
                for fc in [f for f in cb.fcurves if any(f.data_path==f'pose.bones["{n}"].rotation_quaternion' or f.data_path.startswith(f'pose.bones["{n}"].') for n in weg_b)]:
                    cb.fcurves.remove(fc); n_fc+=1
print('ROCK2 Knochen weg',len(weg_b),'Kurven weg',n_fc)
# ---------------------------------------------------------------- 2. Haut um die Flicken weich auf die Flickenfarbe ueberblenden
me=dm.data; uv=me.uv_layers[0].data
mat=me.materials[0]; nodes=mat.node_tree.nodes
def bild(pref): return [n.image for n in nodes if n.type=='TEX_IMAGE' and n.image and n.image.name.startswith(pref)][0]
IC,IO,IN=bild('Color'),bild('ORM'),bild('Normal')
TW,TH=IC.size
def px(im): a=np.empty(TW*TH*4,np.float32); im.pixels.foreach_get(a); return a.reshape(TH,TW,4)
C,O,N=px(IC),px(IO),px(IN)
# Flickenflaechen: alle Ecken auf genau demselben UV-Punkt
L_UV=np.empty(len(uv)*2,np.float32); uv.foreach_get('uv',L_UV); L_UV=L_UV.reshape(-1,2)
flick=[]; uvs={}
for p in me.polygons:
    u=L_UV[p.loop_start:p.loop_start+p.loop_total]
    if np.ptp(u,axis=0).max()<1e-6: flick.append(p.index); k=tuple(np.round(u[0],5)); uvs[k]=uvs.get(k,0)+1
haupt=max(uvs,key=uvs.get); print('ROCK2 Flickenflaechen',len(flick),'UV-Punkte',uvs)
def texel(a,u): return a[min(int(u[1]%1*TH),TH-1),min(int(u[0]%1*TW),TW-1)]
ZF,ZO=texel(C,haupt)[:3].copy(),texel(O,haupt)[:3].copy()
fs=set(flick); FP=[]
for i in flick:
    for vi in me.polygons[i].vertices: FP.append(me.vertices[vi].co.copy())
kt=KDTree(len(FP))
for i,c in enumerate(FP): kt.insert(c,i)
kt.balance()
R0,R1=.02,.10 # bis R0 ganz Flickenfarbe, bis R1 weich zurueck zur eigenen Textur
VW=np.zeros(len(me.vertices))
for v in me.vertices:
    if .35<v.co.z<1.15:
        d=kt.find(v.co)[2]; VW[v.index]=1-ss((d-R0)/(R1-R0))
lum=np.array([.3,.55,.15]); n_tx=0
for p in me.polygons:
    if p.index in fs: continue
    vs=list(p.vertices); w3=VW[vs]
    if w3.max()<=1e-3: continue
    ls=list(range(p.loop_start,p.loop_start+p.loop_total))
    for t in range(1,len(ls)-1): # Dreiecke im UV-Raum rastern
        ids=[0,t,t+1]; U=np.array([L_UV[ls[i]] for i in ids])*[TW,TH]; W=w3[ids]
        x0,y0=np.floor(U.min(0)).astype(int); x1,y1=np.ceil(U.max(0)).astype(int)
        if x1-x0>200 or y1-y0>200: continue
        xs,ys=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); X=xs.ravel()+.5; Y=ys.ravel()+.5
        (ax,ay),(bx,by),(cx,cy)=U; den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(den)<1e-9: continue
        l1=((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/den; l2=((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/den; l3=1-l1-l2
        m=(l1>=-.02)&(l2>=-.02)&(l3>=-.02)
        if not m.any(): continue
        xi=np.clip(xs.ravel()[m],0,TW-1); yi=np.clip(ys.ravel()[m],0,TH-1); w=np.clip(l1[m]*W[0]+l2[m]*W[1]+l3[m]*W[2],0,1)
        c=C[yi,xi,:3]; L=c@lum; haut=(c[:,0]>.25)&(c[:,0]>c[:,1]*1.08); blass=(L>.5)&(np.ptp(c,axis=1)<.25)
        w=w*((haut|blass)&(L>.28)) # dunkle Baender/Stoff bleiben
        alt=C[yi,xi,:3]; C[yi,xi,:3]=alt*(1-w[:,None])+ZF*w[:,None]
        O[yi,xi,:3]=O[yi,xi,:3]*(1-w[:,None])+ZO*w[:,None]
        N[yi,xi,:3]=N[yi,xi,:3]*(1-w[:,None])+np.array([.5,.5,1.0])*w[:,None]; n_tx+=int((w>0).sum())
for im,a in ((IC,C),(IO,O),(IN,N)):
    im.pixels.foreach_set(a.ravel()); im.pack()
print('ROCK2 Haut ueberblendet, Texel',n_tx,'Farbe',np.round(ZF,3),'ORM',np.round(ZO,3))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_rock2.blend',compress=True); print('ROCK2 gespeichert')