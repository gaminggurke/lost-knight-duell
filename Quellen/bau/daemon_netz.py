# Netzdaten fuer daemon_teile.py: Punkte, Texturfarbe, Flaechen, Kanten -> work/netz.npz. Aufruf: blender -b --python daemon_netz.py -- <work>
import bpy, sys, os, numpy as np
from mathutils import Vector
W=sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=W+'/daemon_basis.blend')
sc=bpy.context.scene; o=bpy.data.objects['Daemonin']; me=o.data; me.calc_loop_triangles()
nv=len(me.vertices); co=np.empty(nv*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
nl=len(me.loops); lv=np.empty(nl,np.int32); me.loops.foreach_get('vertex_index',lv)
uv=np.empty(nl*2,np.float32); me.uv_layers[0].data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
def tex(n,ch):
    i=[i for i in bpy.data.images if i.name.startswith(n)][0]; w,h=i.size; p=np.empty(w*h*4,np.float32); i.pixels.foreach_get(p); p=p.reshape(h,w,4)
    return p[np.clip((uv[:,1]*h).astype(int),0,h-1),np.clip((uv[:,0]*w).astype(int),0,w-1)][:,:ch]
c=tex('Color',3); col=np.zeros((nv,3)); cnt=np.zeros(nv); np.add.at(col,lv,c); np.add.at(cnt,lv,1); col/=np.maximum(cnt,1)[:,None]
F=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get('vertices',F); F=F.reshape(-1,3)
E=np.empty(len(me.edges)*2,np.int32); me.edges.foreach_get('vertices',E); E=E.reshape(-1,2)
np.savez(W+'/netz.npz',co=co,col=col,F=F,E=E)
