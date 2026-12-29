# Karte 2 (Whitechapel): Knoten der Materialien genauer ansehen (welche Koordinaten, Mapping-Werte, Verbindungen).
import bpy, sys, json
aus = sys.argv[sys.argv.index('--') + 1]
d = {}
for m in bpy.data.materials:
    if not m.node_tree: continue
    L = []
    for l in m.node_tree.links:
        L.append("%s.%s -> %s.%s" % (l.from_node.name, l.from_socket.identifier, l.to_node.name, l.to_socket.identifier))
    N = {}
    for n in m.node_tree.nodes:
        e = {"typ": n.type}
        if n.type == 'MAPPING':
            e["vt"] = n.vector_type
            for s in ("Location", "Rotation", "Scale"):
                if s in n.inputs: e[s] = list(n.inputs[s].default_value)
        if n.type == 'TEX_IMAGE': e["bild"] = n.image.name if n.image else None; e["cs"] = n.image.colorspace_settings.name if n.image else None
        if n.type == 'NORMAL_MAP': e["st"] = n.inputs['Strength'].default_value; e["space"] = n.space
        if n.type == 'HUE_SAT': e["hsv"] = [n.inputs[i].default_value for i in range(3)]
        if n.type == 'GAMMA': e["g"] = n.inputs[1].default_value
        if n.type == 'MIX_SHADER': e["fac"] = n.inputs[0].default_value
        if n.type == 'UVMAP': e["uv"] = n.uv_map
        N[n.name] = e
    d[m.name] = {"links": L, "nodes": N}
json.dump(d, open(aus, "w"), indent=1)
cam = bpy.data.objects.get("Camera")
print("CAM", list(cam.matrix_world.translation), list(cam.rotation_euler), cam.data.lens)
w = bpy.context.scene.world
if w and w.node_tree:
    print("WELT", [(n.type, n.name) for n in w.node_tree.nodes])
print("FERTIG")