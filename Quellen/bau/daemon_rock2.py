# Daemonenkoenigin: Nacharbeit am Rock. Kette: ... -> daemon_rock.py -> hier -> daemon_export.py.
# Aufruf: blender -b --python daemon_rock2.py -- <work>. Liest work/daemon_rock.blend, schreibt work/daemon_rock2.blend.
# - Die zwei langen Seitenteile des Rocks fallen weg (alle Stoffinseln, die unter die Rueschen reichen); Knochen ohne Gewicht
#   (Enden der Ketten bzw. ganze Ketten) werden entfernt, ihre Restgewichte gehen an das naechste verbleibende Glied.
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
bpy.ops.wm.save_as_mainfile(filepath=WORK+'daemon_rock2.blend',compress=True); print('ROCK2 gespeichert')