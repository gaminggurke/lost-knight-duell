# Schritt 5: linke Faust (gespiegelt von rechts) und Schild in den Farben der Daemonenkoenigin. Aufruf: blender -b --python daemon_schild.py -- <schild.glb> <work>
import bpy, bmesh, sys, os, json, math, numpy as np
from mathutils import Vector, Matrix
SRC,W=sys.argv[-2],sys.argv[-1]+'/'; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from daemon_masse import J
bpy.ops.wm.open_mainfile(filepath=W+'daemon_rig.blend'); sc=bpy.context.scene; o=bpy.data.objects['Daemonin']; ao=bpy.data.objects['Skelett']; me=o.data
gl,gr=o.vertex_groups['handL'].index,o.vertex_groups['handR'].index
gw=lambda v,i: sum(g.weight for g in v.groups if g.group==i)
A=Vector(J['griff']); a=(Vector(J['tip'])-A).normalized(); WR=Vector(J['wrR']); WL=Vector(J['wrL']); HR=(Vector(J['haR'])-WR).normalized(); HL=(Vector(J['haL'])-WL).normalized()
def faust(v): # rechte Hand ohne Schwertgriff
    if gw(v,gr)<.5: return False
    q=v.co-A; t=q.dot(a); r=(q-a*t).length; return v.co.z>.975 and not (r<.021 and v.co.z<1.0)
FA=[faust(v) for v in me.vertices]; HA=[gw(v,gl)>=.5 for v in me.vertices]
ff={p.index for p in me.polygons if all(FA[i] for i in p.vertices)}; hf={p.index for p in me.polygons if all(HA[i] for i in p.vertices)}; print('FAUST',len(ff),'HAND',len(hf))
fn=o.copy(); fn.data=me.copy(); fn.name=fn.data.name='FaustL'; sc.collection.objects.link(fn)
bm=bmesh.new(); bm.from_mesh(fn.data); bm.faces.ensure_lookup_table(); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.index not in ff],context='FACES')
seen=set(); teile=[] # nur das groesste Stueck behalten
for v in bm.verts:
    if v in seen: continue
    st=[v]; seen.add(v); g=[]
    while st:
        q=st.pop(); g.append(q)
        for e in q.link_edges:
            w=e.other_vert(q)
            if w not in seen: seen.add(w); st.append(w)
    teile.append(g)
teile.sort(key=len,reverse=True); print('STUECKE',[len(g) for g in teile[:5]]); bmesh.ops.delete(bm,geom=[v for g in teile[1:] for v in g],context='VERTS')
mitte=sum((v.co for v in bm.verts),Vector())/len(bm.verts); t=(mitte-A).dot(a); CF=A+a*t
m2=Matrix.Diagonal((-1,1,1)); r2=(m2@HR).rotation_difference(HL).to_matrix(); ruhe=lambda p: WL-HL*.004+r2@(m2@(p-WR))
for v in bm.verts: v.co=ruhe(v.co)
bmesh.ops.reverse_faces(bm,faces=bm.faces[:]); bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary],sides=0); bm.to_mesh(fn.data); bm.free()
if fn.data.has_custom_normals:
    with bpy.context.temp_override(object=fn,active_object=fn): bpy.ops.mesh.customdata_custom_splitnormals_clear()
# offene linke Hand entfernen, Stumpf schliessen
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); alt={e.index for e in bm.edges if e.is_boundary}; cut=[e for e in bm.edges if len({f.index in hf for f in e.link_faces})==2]
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.index in hf],context='FACES'); r=bmesh.ops.holes_fill(bm,edges=[e for e in cut if e.is_valid and e.is_boundary],sides=0); print('STUMPF gefuellt',len(r['faces'])); bm.to_mesh(me); bm.free()
# Zweihandgriff (Taste E): linke Faust unter der rechten am Schwertgriff
side=Vector((1,0,0)); side=(side-a*side.dot(a)).normalized(); W2=(-a*math.cos(math.radians(62))+side*math.sin(math.radians(62))).normalized(); mir=Matrix.Identity(3)-2*Matrix([[side[i]*side[j] for j in range(3)] for i in range(3)])
rot=(-a).rotation_difference(W2).to_matrix(); C2=CF+a*.085; abb=lambda p: C2+rot@(mir@(p-CF)); X3=(rot@mir)@(r2@m2).inverted(); X=X3.to_4x4(); X.translation=abb(WR)-X3@ruhe(WR)
# --- Schild laden: Vorderseite -Y, Griffstange entlang X bei y=+28
vor=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC); neu=[q for q in bpy.data.objects if q not in vor]; ms=[q for q in neu if q.type=='MESH']
for q in ms: q.data.transform(q.matrix_world); q.parent=None; q.matrix_world=Matrix()
for q in neu:
    if q not in ms: bpy.data.objects.remove(q)
metall=[q for q in ms if q.data.materials[0].name.startswith('Matal')][0]; holz=[q for q in ms if q is not metall][0]
def bildarr(i): p=np.empty(len(i.pixels),np.float32); i.pixels.foreach_get(p); return p.reshape(-1,4)
def neuesbild(name,p,like): i=bpy.data.images.new(name,like.size[0],like.size[1]); i.pixels.foreach_set(p.astype(np.float32).ravel()); i.pack(); return i
def farbbild(m): return [n for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and any(l.to_socket.name=='Base Color' for s in n.outputs for l in s.links)][0]
def setz(m,name,arr,metallic,rau): 
    n=farbbild(m); n.image=neuesbild(name,arr,n.image); b=[q for q in m.node_tree.nodes if q.type=='BSDF_PRINCIPLED'][0]
    for s in ('Specular Tint','Roughness'):
        for l in list(b.inputs[s].links): m.node_tree.links.remove(l)
    b.inputs['Metallic'].default_value=metallic; b.inputs['Roughness'].default_value=rau; m.use_backface_culling=True; m.node_tree.nodes.active=n
hx=lambda h: np.array([int(h[i:i+2],16)/255 for i in (1,3,5)])
# Holz: blaue Bemalung -> violett, dunkles Muster -> dunkelgold, blankes Holz -> fast schwarz
mh=holz.data.materials[0]; mh.name='Schild_Holz'; p=bildarr(farbbild(mh).image); c=p[:,:3]; V=c.max(1); S=(V-c.min(1))/np.maximum(V,1e-6); blau=np.clip((c[:,2]-c[:,0])/.10,0,1); wert=c.mean(1)
np.savez(W+'schild_farbe.npz',m=np.array([V.mean(),np.quantile(V,.05),np.quantile(V,.5),np.quantile(V,.95),blau.mean()]))
# Bemalte Seite im Bild finden: Zeilen/Spalten mit Blau in der Naehe
n=int(math.sqrt(len(p))); B2=blau.reshape(n,n); k=64; g=B2.reshape(n//k,k,n//k,k).mean((1,3)); G=np.zeros_like(g)
for dx in (-1,0,1):
    for dy in (-1,0,1): G=np.maximum(G,np.roll(np.roll(g,dx,0),dy,1))
nah=np.kron(G>.12,np.ones((k,k))).ravel()>0; dunkel=np.clip((.24-V)/.08,0,1)*nah*(1-blau)
h_=np.clip(wert/.40,.35,1.5)[:,None]; q=hx('#241a26')*h_*(1-blau[:,None])+hx('#4a2470')*np.clip(wert/.33,.45,1.5)[:,None]*blau[:,None]; gold=hx('#a07c38')*np.clip(.75+V/.24*.45,.6,1.3)[:,None]; q=q*(1-dunkel[:,None])+gold*dunkel[:,None]; p2=p.copy(); p2[:,:3]=np.clip(q,0,1); setz(mh,'Schild_Holz_Farbe',p2,.0,.7); print('MUSTER Anteil',dunkel.mean().round(3),'blau',blau.mean().round(3))
# Metall: Rand und Buckel schwarzviolett, Nieten und Buckelring dunkelgold
mm=metall.data.materials[0]; mm.name='Schild_Metall'; mg=mm.copy(); mg.name='Schild_Gold'; p=bildarr(farbbild(mm).image); w=p[:,:3].mean(1); w=np.clip(w/max(w.mean(),1e-4),.55,1.7)[:,None]
for m,nm,f in ((mm,'Schild_Metall_Farbe',hx('#33204a')),(mg,'Schild_Gold_Farbe',hx('#8a6a2e'))): p2=p.copy(); p2[:,:3]=np.clip(f*(.55+.45*w),0,1); setz(m,nm,p2,.85,.35 if m is mm else .38)
metall.data.materials.append(mg); bm=bmesh.new(); bm.from_mesh(metall.data); bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.02); seen=set(); nz=[0,0]
MZ=Vector((0,0,12.1))
for v in bm.verts:
    if v in seen: continue
    st=[v]; seen.add(v); gq=[]
    while st:
        z_=st.pop(); gq.append(z_)
        for e in z_.link_edges:
            w_=e.other_vert(z_)
            if w_ not in seen: seen.add(w_); st.append(w_)
    ext=max((u.co-gq[0].co).length for u in gq); klein=ext<20
    for f in {f for u in gq for f in u.link_faces}:
        cc=f.calc_center_median()-MZ; r_=math.hypot(cc.x,cc.z); gold_=klein or (49<r_<70); f.material_index=1 if gold_ else 0; nz[gold_]+=1
bm.to_mesh(metall.data); bm.free(); print('METALL dunkel/gold',nz)
for q in ms: q.select_set(False)
bpy.ops.object.select_all(action='DESELECT'); metall.select_set(True); holz.select_set(True); bpy.context.view_layer.objects.active=metall; bpy.ops.object.join(); sn=metall; sn.name=sn.data.name='Schild'
# Lage: Stange in der Faust, Vorderseite nach aussen-vorn
GR=ruhe(CF); stange=(r2@(m2@a)).normalized(); N=Vector((.90,-.43,.05)); N=(N-stange*N.dot(stange)).normalized(); s=.53/440; ex=stange; ey=-N; ez=ex.cross(ey); R=Matrix((ex,ey,ez)).transposed()
MW=Matrix.Translation(GR)@R.to_4x4()@Matrix.Scale(s,4)@Matrix.Translation((0,-28,-12.1)); sn.data.transform(MW); C=MW@Vector((0,0,12.1)); print('SCHILD Mitte',[round(q,3) for q in C],'N',[round(q,3) for q in N])
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=ao; bpy.ops.object.mode_set(mode='EDIT')
for nm,h_,t_ in (('schild',C,C+Vector((0,0,.1))),('faustL',WL,Vector(J['haL']))): e=ao.data.edit_bones.new(nm); e.head=h_; e.tail=t_; e.parent=ao.data.edit_bones['handL']
bpy.ops.object.mode_set(mode='OBJECT')
hn=fn.copy(); hn.data=fn.data.copy(); hn.name=hn.data.name='HandL'; sc.collection.objects.link(hn)
for ob,b in ((sn,'schild'),(fn,'faustL'),(hn,'handL')):
    ob.vertex_groups.clear(); ob.vertex_groups.new(name=b).add(list(range(len(ob.data.vertices))),1,'REPLACE'); ob.parent=ao
    if not [m for m in ob.modifiers if m.type=='ARMATURE']: ob.modifiers.new('Skelett','ARMATURE')
    for m in ob.modifiers: m.object=ao
json.dump(dict(griff=list(CF),wrL=list(X@WL),X=[list(q) for q in X],n=list(N),c=list(C)),open(W+'zweihand.json','w'))
bpy.ops.wm.save_as_mainfile(filepath=W+'daemon_schild.blend',compress=True)
# Kontrollbild
sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'; sh.show_backface_culling=True; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=.6; sc.world=bpy.data.worlds.new('w'); sc.world.color=(.42,.42,.48); sh.background_type='WORLD'
for q in ('UmhangR','UmhangL','FaustL'): bpy.data.objects[q].hide_render=True
cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.type='ORTHO'; rs=700; sc.render.resolution_x=sc.render.resolution_y=rs; ro=[]
def b(ce,dv,sz): dv=Vector(dv).normalized(); cam.ortho_scale=sz; cc.location=Vector(ce)+dv*4; cc.rotation_euler=(-dv).to_track_quat('-Z','Y').to_euler(); sc.render.filepath=W+'tmp.png'; bpy.ops.render.render(write_still=True); i=bpy.data.images.load(W+'tmp.png'); q=np.empty(rs*rs*4,np.float32); i.pixels.foreach_get(q); ro.append(q.reshape(rs,rs,4)); bpy.data.images.remove(i)
b(C,N,.62); b((0,-.1,.95),(.4,-1,.1),1.95); b(C-N*.03,-N+Vector((-.1,.2,.35)),.62); sn.hide_render=True; b(GR,(.7,-1,.2),.35); b(GR,(-.7,-.6,.2),.35); b((0,-.1,.95),(1,.1,.1),1.95)
AA=np.concatenate([np.concatenate(ro[3:],1),np.concatenate(ro[:3],1)],0); i=bpy.data.images.new('d',AA.shape[1],AA.shape[0]); i.pixels.foreach_set(AA.ravel()); i.filepath_raw=W+'schild.png'; i.file_format='PNG'; i.save()