# Kontrollbilder der Frostschuetzin nach dem Umbau-Schritt (Cycles auf der Grafikkarte, OptiX, entrauscht).
# Aufruf: blender -b -Y --python frost_umbau_bild.py -- <work/frost> <ausgabeordner_png>
# Neu: vorn, Seiten, hinten, schraeg, Kopf/Oberkoerper, Gesicht. Vergleich alt/neu mit gleicher Kamera
# (Original aus frost_basis.blend angehaengt). Flickstellen mit Textur und ohne Textur (grauer Ton).
import bpy, sys, os, math, numpy as np
from mathutils import Vector, Matrix
arg=sys.argv[sys.argv.index('--')+1:]
W,AUS=arg[0],arg[1]; os.makedirs(AUS,exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=os.path.join(W,'frost_umbau.blend'))
sc=bpy.context.scene; o=bpy.data.objects['Frost']; me=o.data
pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='OPTIX'; pr.get_devices()
for d in pr.devices: d.use=(d.type=='OPTIX')
print('GERAETE',[(d.name,d.type,d.use) for d in pr.devices])
sc.render.engine='CYCLES'; sc.cycles.device='GPU'; sc.cycles.samples=64; sc.cycles.use_adaptive_sampling=True
sc.cycles.use_denoising=True; sc.cycles.denoiser='OPENIMAGEDENOISE'; sc.cycles.max_bounces=6; sc.cycles.transparent_max_bounces=8
sc.render.use_persistent_data=True; sc.view_settings.view_transform='Standard'; sc.view_settings.look='None'; sc.view_settings.exposure=0
sc.render.image_settings.file_format='PNG'; sc.render.resolution_percentage=100; sc.render.film_transparent=False
w=bpy.data.worlds.new('Hell'); sc.world=w
if w.node_tree is None: w.use_nodes=True
nt=w.node_tree; bg=next((n for n in nt.nodes if n.type=='BACKGROUND'),None) or nt.nodes.new('ShaderNodeBackground')
wo=next((n for n in nt.nodes if n.type=='OUTPUT_WORLD'),None) or nt.nodes.new('ShaderNodeOutputWorld'); nt.links.new(bg.outputs[0],wo.inputs[0])
bg.inputs[0].default_value=(.46,.46,.48,1); bg.inputs[1].default_value=1.0
def sonne(n,e,ang):
    l=bpy.data.lights.new(n,'SUN'); l.energy=e; l.angle=math.radians(ang); ob=bpy.data.objects.new(n,l); sc.collection.objects.link(ob); return ob
KEY,FILL,RIM=sonne('Key',1.7,28),sonne('Fill',.45,40),sonne('Rim',.9,20)
def richte(ob,L): ob.rotation_euler=(-Vector(L).normalized()).to_track_quat('-Z','Y').to_euler()
def licht(d):
    h=Vector((d.x,d.y,0)); h=h.normalized() if h.length>1e-3 else Vector((0,-1,0))
    rk=Matrix.Rotation(math.radians(38),3,'Z')@h; rf=Matrix.Rotation(math.radians(-70),3,'Z')@h
    richte(KEY,rk*math.cos(math.radians(42))+Vector((0,0,math.sin(math.radians(42)))))
    richte(FILL,rf*math.cos(math.radians(15))+Vector((0,0,math.sin(math.radians(15)))))
    richte(RIM,-h*math.cos(math.radians(35))+Vector((0,0,math.sin(math.radians(35)))))
cam=bpy.data.cameras.new('K'); cc=bpy.data.objects.new('K',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.clip_end=50
def kamera(ziel,d,ortho=None,linse=50,abstand=6,res=(1050,1400)):
    d=Vector(d).normalized(); cc.location=Vector(ziel)+d*abstand
    cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    if ortho: cam.type='ORTHO'; cam.ortho_scale=ortho
    else: cam.type='PERSP'; cam.lens=linse
    cam.clip_start=.05; sc.render.resolution_x,sc.render.resolution_y=res; licht(d)
def bild(n,spp=64):
    sc.cycles.samples=spp; sc.render.filepath=os.path.join(AUS,n+'.png'); bpy.ops.render.render(write_still=True); print('BILD',n,flush=True)
co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
print('NETZ V',len(co),'F',len(me.polygons),'MIN',co.min(0).round(3),'MAX',co.max(0).round(3),'Material',[m.name for m in me.materials],'Bilder',[(i.name,i.packed_file is not None) for i in bpy.data.images])
HL=(0.406,-0.141,1.131)
VZ=0.91; VS=1.95
ANS={'vorn':dict(ziel=(0,0,VZ),d=(0,-1,0),ortho=VS),
     'seite_links':dict(ziel=(0,0,VZ),d=(1,0,0),ortho=VS),
     'seite_rechts':dict(ziel=(0,0,VZ),d=(-1,0,0),ortho=VS),
     'hinten':dict(ziel=(0,0,VZ),d=(0,1,0),ortho=VS),
     'schraeg':dict(ziel=(0.02,-0.05,0.93),d=(0.62,-0.78,0.10),linse=60,abstand=3.6),
     'nah':dict(ziel=(-0.01,-0.10,1.46),d=(-0.28,-1,0.06),linse=85,abstand=1.75,res=(1100,1300)),
     'gesicht':dict(ziel=(-0.013,-0.17,1.60),d=(-0.12,-1,0.02),linse=100,abstand=1.05,res=(1000,1100)),
     'p_kopf_oben':dict(ziel=(-0.01,-0.06,1.63),d=(0.2,-0.8,0.75),linse=85,abstand=1.25,res=(1000,900)),
     'p_kopf_seite':dict(ziel=(-0.02,-0.04,1.64),d=(-1,-0.35,0.35),linse=85,abstand=1.35,res=(1000,900)),
     'p_faust':dict(ziel=HL,d=(0.35,-1,0.15),linse=100,abstand=0.95,res=(1000,1000)),
     'p_hals':dict(ziel=(-0.01,-0.14,1.46),d=(0,-1,0.12),linse=100,abstand=1.0,res=(1000,900)),
     'p_huefte':dict(ziel=(0,-0.12,1.0),d=(0,-1,0.05),linse=70,abstand=1.7,res=(1000,900))}
for n in ('vorn','seite_links','seite_rechts','hinten','schraeg','nah','gesicht'): kamera(**ANS[n]); bild(n)
for n in ('p_kopf_oben','p_kopf_seite','p_faust','p_hals','p_huefte'): kamera(**ANS[n]); bild(n,48)
# ---- ohne Textur (grauer Ton) an den Flickstellen ----
ton=bpy.data.materials.new('Ton')
if ton.node_tree is None: ton.use_nodes=True
p=next(x for x in ton.node_tree.nodes if x.type=='BSDF_PRINCIPLED'); p.inputs['Base Color'].default_value=(.62,.62,.64,1); p.inputs['Roughness'].default_value=.45
alt_m=[m for m in me.materials]; me.materials.clear(); me.materials.append(ton)
for n in ('p_kopf_oben','p_kopf_seite','p_faust','p_hals','p_huefte'): kamera(**ANS[n]); bild(n+'_ton',48)
me.materials.clear()
for m in alt_m: me.materials.append(m)
# ---- Vergleich alt/neu: Original an dieselbe Stelle, abwechselnd sichtbar ----
with bpy.data.libraries.load(os.path.join(W,'frost_basis.blend'),link=False) as (src,dst): dst.objects=['Frost']
alt=dst.objects[0]; alt.name='Frost_alt'; sc.collection.objects.link(alt)
for n in ('vorn','nah','schraeg'):
    o.hide_render=True; alt.hide_render=False; kamera(**ANS[n]); bild('alt_'+n)
o.hide_render=False; alt.hide_render=True
print('FERTIG')