# Karte 2 (Whitechapel): Bestandsaufnahme der Blender-Datei. Aufruf: blender -b -Y <blend> --python karte2_info.py -- <ausgabe.json>
import bpy, sys, json
from mathutils import Vector
aus = sys.argv[sys.argv.index('--') + 1]
sc = bpy.context.scene
dg = bpy.context.evaluated_depsgraph_get()
info = {"szene": sc.name, "einheit": sc.unit_settings.scale_length, "engine": sc.render.engine, "objekte": [], "materialien": {}, "bilder": [], "texte": [t.name for t in bpy.data.texts], "kollektionen": []}
def koll(lc, tiefe=0):
    info["kollektionen"].append({"name": lc.name, "tiefe": tiefe, "exclude": lc.exclude, "hide_render": lc.collection.hide_render, "hide_viewport": lc.collection.hide_viewport, "n": len(lc.collection.objects)})
    for c in lc.children: koll(c, tiefe + 1)
koll(bpy.context.view_layer.layer_collection)
lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3); gesamt = 0
for o in sc.objects:
    e = {"name": o.name, "typ": o.type, "eltern": o.parent.name if o.parent else None, "render": not o.hide_render, "sicht": o.visible_get(), "mods": [m.type for m in o.modifiers], "koll": [c.name for c in o.users_collection]}
    if o.type == 'MESH':
        oe = o.evaluated_get(dg); me = oe.data
        e["flaechen"] = len(me.polygons); e["ecken"] = len(me.vertices)
        e["mats"] = [s.material.name if s.material else None for s in o.material_slots]
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        bl = Vector((min(p.x for p in bb), min(p.y for p in bb), min(p.z for p in bb))); bh = Vector((max(p.x for p in bb), max(p.y for p in bb), max(p.z for p in bb)))
        e["bb"] = [list(map(lambda v: round(v, 2), bl)), list(map(lambda v: round(v, 2), bh))]
        if o.visible_get():
            gesamt += len(me.polygons)
            for i in range(3): lo[i] = min(lo[i], bl[i]); hi[i] = max(hi[i], bh[i])
        e["uv"] = [u.name for u in o.data.uv_layers]
        e["instanz"] = o.data.users
    elif o.type == 'LIGHT':
        e["licht"] = [o.data.type, o.data.energy, list(o.data.color), list(map(lambda v: round(v, 2), o.matrix_world.translation))]
    elif o.type == 'EMPTY':
        e["instanz_koll"] = o.instance_collection.name if o.instance_collection else None
        e["pos"] = list(map(lambda v: round(v, 2), o.matrix_world.translation))
    info["objekte"].append(e)
info["gesamt_flaechen_sichtbar"] = gesamt; info["grenzen"] = [list(lo), list(hi)]
for m in bpy.data.materials:
    d = {"users": m.users, "blend": getattr(m, "blend_method", None)}
    if m.use_nodes and m.node_tree:
        d["knoten"] = []
        for n in m.node_tree.nodes:
            k = {"typ": n.type, "name": n.name}
            if n.type == 'TEX_IMAGE' and n.image: k["bild"] = n.image.name; k["proj"] = n.projection; k["inter"] = n.interpolation
            if n.type == 'BSDF_PRINCIPLED':
                for nm in ["Base Color", "Roughness", "Metallic", "Alpha", "Emission Strength", "Emission Color", "Normal"]:
                    if nm in n.inputs:
                        i = n.inputs[nm]
                        k[nm] = ("<-" + i.links[0].from_node.type + ":" + i.links[0].from_node.name) if i.is_linked else (list(i.default_value) if hasattr(i.default_value, "__len__") else i.default_value)
            d["knoten"].append(k)
    info["materialien"][m.name] = d
for b in bpy.data.images:
    info["bilder"].append({"name": b.name, "pfad": b.filepath, "gepackt": b.packed_file is not None, "groesse": list(b.size), "users": b.users})
w = sc.world
info["welt"] = w.name if w else None
json.dump(info, open(aus, "w"), indent=1, default=str)
print("INFO OK", len(info["objekte"]), "Objekte", gesamt, "Flaechen")