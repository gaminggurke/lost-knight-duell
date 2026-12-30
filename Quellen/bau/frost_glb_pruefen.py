# Prueft eine glb-Datei ohne Blender (python3 -I frost_glb_pruefen.py <datei.glb>; Kopie von flamme_glb_pruefen.py): Netze, Materialien, Bilder, Haut, Knochen, Animationen mit Laengen
import json, struct, sys
p=sys.argv[1]; b=open(p,'rb').read()
mag,ver,ln=struct.unpack('<III',b[:12]); assert mag==0x46546C67,'keine glb'
jl,jt=struct.unpack('<II',b[12:20]); J=json.loads(b[20:20+jl]); bl=struct.unpack('<I',b[20+jl:24+jl])[0]
B=b[28+jl:28+jl+bl]
print('Datei',p,round(len(b)/1e6,1),'MB, Binaerteil',round(bl/1e6,1),'MB')
acc=J['accessors']; bv=J['bufferViews']
def lies_max(i): return acc[i].get('max',[None])[0]
nodes=J['nodes']
for m in J['meshes']:
    prims=m['primitives']; nv=sum(acc[p_['attributes']['POSITION']]['count'] for p_ in prims)
    mats=[J['materials'][p_['material']]['name'] if 'material' in p_ else None for p_ in prims]
    attr=sorted(set(k for p_ in prims for k in p_['attributes']))
    print('Netz',m['name'],'Punkte',nv,'Materialien',mats,'Attribute',attr)
print('Knoten mit Netz',[n['name'] for n in nodes if 'mesh' in n])
for s in J.get('skins',[]): print('Haut',s.get('name'),'Gelenke',len(s['joints']))
print('Materialien',[m['name'] for m in J['materials']])
print('Bilder',[(i.get('name'),i.get('mimeType'),round(bv[i['bufferView']]['byteLength']/1e6,2)) for i in J.get('images',[])])
jn=set(nodes[j]['name'] for s in J.get('skins',[]) for j in s['joints'])
for k in ('brustL','brustR','bogen','sehne','pfeil','zugR','wingR1','wingR2','wingL1','wingL2','wingR0_0','wingL7_9','handR','handL'): print('  Knochen',k,'da' if k in jn else 'FEHLT')
an=J.get('animations',[])
print('Animationen',len(an))
for a in an:
    t=max(lies_max(s_['input']) for s_ in a['samplers']); print('  %-14s %.3f s  Kanaele %d'%(a['name'],t,len(a['channels'])))