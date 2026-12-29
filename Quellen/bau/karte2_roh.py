# Karte 2 (Whitechapel), Schritt 1: Quelle aufraeumen.
# Bilder auf den Texturordner umbiegen, versteckte Objekte und Kameras weg, Eltern loesen, Materialien
# exportierbar machen (Laub/Gras als Principled mit Alpha, Normalbilder ueber Normal-Map-Knoten, fehlende Bilder raus).
# Aufruf: blender -b -Y <Whitechapel.blend> --python karte2_roh.py -- <texturordner> <work>
import bpy, os, sys
arg = sys.argv[sys.argv.index('--') + 1:]
TEX, WORK = arg[0], arg[1]
sc = bpy.context.scene
# --- Bilder
fehlt = []
for b in bpy.data.images:
    if b.source != 'FILE' or not b.filepath: continue
    n = os.path.basename(b.filepath.replace('\\', '/'))
    p = os.path.join(TEX, n)
    if os.path.exists(p):
        b.filepath = p; b.reload()
    else:
        fehlt.append(b.name)
print('BILDER fehlen', fehlt)
# --- sichtbare Objekte
vis = set()
def go(lc):
    if lc.exclude or lc.collection.hide_render: return
    for o in lc.collection.objects:
        if not o.hide_render: vis.add(o.name)
    for c in lc.children: go(c)
go(bpy.context.view_layer.layer_collection)
weg = [o for o in sc.objects if o.name not in vis or o.type != 'MESH']
for o in vis:
    ob = bpy.data.objects[o]
    if ob.parent:
        mw = ob.matrix_world.copy(); ob.parent = None; ob.matrix_world = mw
print('WEG', len(weg), 'BLEIBEN', len(vis))
# Modifikatoren (Geometrieknoten, Arrays) brauchen evtl. die versteckten Quellobjekte: erst anwenden, dann loeschen
dg = bpy.context.evaluated_depsgraph_get()
for o in [bpy.data.objects[n] for n in vis if bpy.data.objects[n].type == 'MESH']:
    if not o.modifiers: continue
    oe = o.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(oe, preserve_all_data_layers=True, depsgraph=dg)
    alt = o.data
    o.modifiers.clear(); o.data = me
    if alt.users == 0: bpy.data.meshes.remove(alt)
for o in weg: bpy.data.objects.remove(o)
# --- Materialien
def knoten(m, typ): return [n for n in m.node_tree.nodes if n.type == typ]
for m in bpy.data.materials:
    if not m.node_tree: continue
    nt = m.node_tree
    for n in knoten(m, 'TEX_IMAGE'):
        if n.image is None or n.image.size[0] == 0:
            nt.nodes.remove(n)
    for n in knoten(m, 'MAPPING'):
        nt.nodes.remove(n)
    out = next((n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL' and n.is_active_output), None) or knoten(m, 'OUTPUT_MATERIAL')[0]
    bsdf = next(iter(knoten(m, 'BSDF_PRINCIPLED')), None)
    tex = knoten(m, 'TEX_IMAGE')
    uvn = next(iter(knoten(m, 'UVMAP')), None)
    blatt = any(t in (bsdf is None and 'x' or '') or k.type in ('BSDF_TRANSPARENT',) for k in nt.nodes for t in ['x'])
    if any(k.type == 'BSDF_TRANSPARENT' for k in nt.nodes) and m.name != 'lampadaire-verre':
        # Laub und Gras: nur noch Principled mit Bild-Alpha (Godot: Alpha-Schere)
        bild = tex[0]
        for k in list(nt.nodes):
            if k not in (bild, out, uvn): nt.nodes.remove(k)
        b = nt.nodes.new('ShaderNodeBsdfPrincipled')
        nt.links.new(bild.outputs['Color'], b.inputs['Base Color'])
        nt.links.new(bild.outputs['Alpha'], b.inputs['Alpha'])
        b.inputs['Roughness'].default_value = 0.85
        nt.links.new(b.outputs['BSDF'], out.inputs['Surface'])
        if uvn: nt.links.new(uvn.outputs['UV'], bild.inputs['Vector'])
        print('BLATT', m.name, bild.image.name, 'uv', uvn.uv_map if uvn else '-')
        continue
    if m.name == 'lampadaire-verre':
        for k in list(nt.nodes):
            if k.type in ('BSDF_TRANSPARENT', 'MIX_SHADER'): nt.nodes.remove(k)
        nt.links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    if bsdf is None: continue
    # Normalbild direkt am Normal-Eingang: Normal-Map-Knoten dazwischen
    for l in list(nt.links):
        if l.to_node == bsdf and l.to_socket.name == 'Normal' and l.from_node.type == 'TEX_IMAGE':
            nm = nt.nodes.new('ShaderNodeNormalMap'); src = l.from_node
            nt.links.remove(l)
            nt.links.new(src.outputs['Color'], nm.inputs['Color']); nt.links.new(nm.outputs['Normal'], bsdf.inputs['Normal'])
            print('NORMALKNOTEN', m.name)
for b in list(bpy.data.images):
    if b.users == 0: bpy.data.images.remove(b)
n = sum(len(o.data.polygons) for o in sc.objects if o.type == 'MESH')
print('ROH', len(sc.objects), 'Objekte', n, 'Flaechen')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, 'karte2_roh.blend'))
print('ROH OK')