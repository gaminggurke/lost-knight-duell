# Frostschuetzin (Kopie von flamme_unterleib.py), Punkt 2 am Ult-Koerper wie bei der Daemonin (daemon_unterleib.py): kleine Brustwarzen, eine dezente Andeutung
# der Scham und in der Pofalte weich gemischte Gewichte beider Backen (sonst Knubbel beim Laufen, wenn ein Oberschenkel die Falte zieht).
# Die Pofalte selbst hat der Ult-Koerper schon (MakeHuman-Form, in frost_ult.py beim Anpassen an den Anzug frei gelassen). Sie wird nicht
# neu geformt; nur ihr Rahmen (Mitte, Drehung, Groesse) wird von der Daemonin auf ihr Becken umgerechnet.
# Kette: ... -> frost_ult.py -> frost_wippe.py -> hier -> frost_export.py. Aufruf: blender -b -Y --python frost_unterleib.py -- <work/frost>
# Liest work/frost/frost_wippe.blend (Brustgruppen brustL/brustR aus der Wippe, fertige Vertexfarbe "Farbe" aus frost_ult.py),
# schreibt work/frost/frost_unterleib.blend. Nur das Netz UltKoerper aendert sich (Material Haut_Ult, die Farbe wird nur multipliziert).
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'frost_wippe.blend')
ao=bpy.data.objects['Skelett']; uk=bpy.data.objects['UltKoerper']; ukm=uk.data
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
def gew(o,f):
    gn=[g.name for g in o.vertex_groups]; return np.array([sum(e.weight for e in v.groups if f(gn[e.group])) for v in o.data.vertices])
print('P2 UltKoerper Punkte',len(ukm.vertices),'Materialien',[m.name for m in ukm.materials if m],
      'Farben',[(c.name,c.domain,c.data_type) for c in ukm.color_attributes],'Formschluessel',bool(ukm.shape_keys))
# ---------------------------------------------------------------- 1. Brustwarzen und Scham (daemon_unterleib.py Schritt 0, gleiche Masse)
HAUT0=[i for i,m in enumerate(ukm.materials) if m and m.name=='Haut_Ult'][0]
def uk_lesen():
    n=len(ukm.vertices); P=np.empty(n*3); ukm.vertices.foreach_get('co',P); P=P.reshape(-1,3)
    ukm.update(); N=np.empty(n*3); ukm.vertex_normals.foreach_get('vector',N); N=N.reshape(-1,3)
    ist=np.zeros(n,bool)
    for p in ukm.polygons:
        if p.material_index==HAUT0: ist[list(p.vertices)]=True
    E=np.empty(len(ukm.edges)*2,np.int64); ukm.edges.foreach_get('vertices',E)
    return P,N,ist,E.reshape(-1,2)
bk=lambda n:np.array(ao.data.bones[n].head_local)
tL_,tR_=bk('thighL'),bk('thighR'); Y0_GELENK=math.atan2(tL_[1]-tR_[1],tL_[0]-tR_[0])
# Drehung des Beckens am Netz gemessen (frost_anim.py/frost_ult.py: 15 Grad); die Hueftgelenke allein ergaeben ~21 Grad (gekreuzte Beine)
Y0=math.radians(15.0)
eL0=np.array([math.cos(Y0),math.sin(Y0)]); eF0=np.array([math.sin(Y0),-math.cos(Y0)]); M0=(tL_[:2]+tR_[:2])/2 # Becken: quer, nach vorn, Mitte
aL_,aR_=bk('upperarmL'),bk('upperarmR'); lat=(aL_-aR_)[:2]; lat=lat/np.linalg.norm(lat); fw=np.array([lat[1],-lat[0]])
if fw[1]>0: fw=-fw # Brustkorb nach vorn (-Y)
print('P2 Becken: Drehung Grad',round(math.degrees(Y0),2),'(Gelenke',round(math.degrees(Y0_GELENK),2),')','Mitte',np.round(M0,4).tolist(),'Breite',round(float(np.linalg.norm((tL_-tR_)[:2])),4),'Hueftgelenk z',round(float((tL_[2]+tR_[2])/2),4))
def zentren(P,N,ist):
    war={}
    for s in 'LR':
        w=gew(uk,lambda n,s=s:n=='brust'+s); sel=np.nonzero((w>.5)&ist)[0]
        aus=np.sign(((P[sel,:2]-(aL_[:2]+aR_[:2])/2)@lat).mean())*lat
        d=np.array([*(fw+.22*aus),-.15]); d/=np.linalg.norm(d); war[s]=(int(sel[np.argmax(P[sel]@d)]),w)
    # Schritt: tiefster Punkt der Mittellinie, dessen Flaeche quer ueber die Mitte laeuft (nicht die sich beruehrenden Innenschenkel)
    # (ihre Beine sind gekreuzt: die Knie beruehren sich auf der Mittellinie bei z ~0,6, darum erst ab 0,74 suchen)
    u=(P[:,:2]-M0)@eL0; k_=np.nonzero(ist&(np.abs(u)<.005)&(np.abs(N[:,:2]@eL0)<.45)&(P[:,2]>.74)&(P[:,2]<1.0))[0]
    return war,int(k_[np.argmin(P[k_,2])])
def kante(P,E,c,r):
    m=np.linalg.norm(P[E[:,0]]-c,axis=1)<r
    return float(np.median(np.linalg.norm(P[E[m,0]]-P[E[m,1]],axis=1))) if m.any() else 0.0
P0,N0,ist0,E0=uk_lesen(); war,iS=zentren(P0,N0,ist0)
ZEN=[(P0[war['L'][0]].copy(),.024),(P0[war['R'][0]].copy(),.024),(P0[iS]+np.r_[eF0*.015,.012],.042)]
print('P2 Warzen',[np.round(c,4).tolist() for c,_ in ZEN[:2]],'Schritt',iS,np.round(P0[iS],4).tolist(),'Kanten mm',[round(kante(P0,E0,c,r*.6)*1000,2) for c,r in ZEN])
for c,r in ZEN: # nur wo das Netz fuer die kleinen Formen zu grob ist (Schritt), auf unter 2 mm verfeinern
    kl=kante(P0,E0,c,r*.6); cuts=int(np.ceil(kl/.0019))-1
    if cuts<1: continue
    bmU=bmesh.new(); bmU.from_mesh(ukm)
    sel=set(v for v in bmU.verts if (v.co-Vector(c)).length<r and any(f.material_index==HAUT0 for f in v.link_faces))
    bmesh.ops.subdivide_edges(bmU,edges=[e for e in bmU.edges if e.verts[0] in sel and e.verts[1] in sel],cuts=cuts,use_grid_fill=True)
    bmU.to_mesh(ukm); bmU.free()
    P0,N0,ist0,E0=uk_lesen(); war,iS=zentren(P0,N0,ist0)
    print('P2 verfeinert: Schnitte',cuts,'Punkte',len(P0),'Kanten mm',round(kante(P0,E0,c,r*.6)*1000,2),'Schritt jetzt',iS,np.round(P0[iS],4).tolist())
ca0=ukm.color_attributes['Farbe']; C0=np.empty(len(P0)*4,np.float32); ca0.data.foreach_get('color',C0); C0=C0.reshape(-1,4)
C_vor=C0.copy(); P_vor=P0.copy()
# Brustwarzen: flacher Warzenhof (0,6 mm), kleine runde Spitze (3,6 mm), beides etwas dunkler und waermer
for s,(i0,w) in war.items():
    c=P0[i0].copy(); n=N0[ist0&(np.linalg.norm(P0-c,axis=1)<.012)].mean(0); n/=np.linalg.norm(n)
    q=P0-c; h_=q@n; t=np.linalg.norm(q-h_[:,None]*n,axis=1); m=ist0&(t<.03)&(np.abs(h_)<.03)&(w>.2)
    ka=(1-ss((t-.012)/.005))*m; kn=(1-ss((t-.0024)/.0034))*m
    P0+=n[None,:]*(.0006*ka+.0036*kn)[:,None]
    C0[:,:3]*=(1-ka[:,None]*np.array([.08,.17,.18]))*(1-kn[:,None]*np.array([.05,.11,.12]))
    print('P2 Warze',s,'Normale',np.round(n,3).tolist(),'Hof',int((ka>.01).sum()),'Spitze',int((kn>.01).sum()))
# Scham: schmaler weicher Spalt in der Mitte, vom Schritt vorn hinauf (2,2 mm tief), daneben kaum merklich gewoelbt, Linie etwas dunkler
NSu=N0.copy()
for _ in range(12):
    S=NSu.copy(); np.add.at(S,E0[:,0],NSu[E0[:,1]]); np.add.at(S,E0[:,1],NSu[E0[:,0]]); NSu=S/np.maximum(np.linalg.norm(S,axis=1,keepdims=True),1e-9)
u=(P0[:,:2]-M0)@eL0; f=(P0[:,:2]-M0)@eF0; z=P0[:,2]; fS,zS=f[iS],z[iS]; um=[]
for zz in np.arange(zS+.01,zS+.06,.006): # Mitte vorn nachmessen: der Huegel ist quer gewoelbt, die Mitte steht am weitesten vor
    m=ist0&(np.abs(z-zz)<.003)&(np.abs(u)<.03)&((N0[:,:2]@eF0)>.3)
    if m.sum()>8:
        a2,a1,_a0=np.polyfit(u[m],f[m],2)
        if a2<0: um.append(-a1/(2*a2))
U_OFF=float(np.clip(np.median(um),-.005,.005)) if um else 0.0
# bei ihr misst die Woelbung oft den vorn kreuzenden rechten Oberschenkel mit (Mitte dann mehrere cm daneben): dann bleibt die Mitte
# auf der Beckenmitte (der MH-Schoss ist dort abgebildet und in frost_ult.py nicht verschoben worden)
if um and abs(float(np.median(um)))>.012: U_OFF=0.0
uu=u-U_OFF
A=(ist0&(np.abs(uu)<.02)&(z>zS-.006)&(z<zS+.05))*ss((f-(fS-.03))/.012)*(1-ss((z-(zS+.028))/.013))
dc=.0022*np.exp(-(uu/.0032)**2)-.0008*np.exp(-((np.abs(uu)-.0078)/.004)**2)
P0-=NSu*(dc*A)[:,None]
C0[:,:3]*=1-(np.exp(-(uu/.003)**2)*A)[:,None]*np.array([.18,.28,.28])
print('P2 Scham: Mitte vorn mm',np.round(np.array(um)*1000,1).tolist(),'Versatz mm',round(U_OFF*1000,1),'Schritt f/z',round(float(fS),3),round(float(zS),3),'Punkte',int((A>.01).sum()))
ukm.vertices.foreach_set('co',P0.ravel()); ca0.data.foreach_set('color',C0.ravel()); ukm.update()
dP=np.linalg.norm(P0-P_vor,axis=1); dC=np.abs(C0-C_vor).max(1)
print('P2 Form: verschoben',int((dP>1e-5).sum()),'max mm',round(float(dP.max())*1000,2),'| Farbe: geaendert',int((dC>1e-4).sum()),'Werte max',round(float(C0[:,:3].max()),3))
# ---------------------------------------------------------------- 2. Pofalte: Gewichte beider Backen weich mischen (daemon_unterleib.py Schritt 3, Ende)
# Rahmen von der Daemonin umgerechnet: Mitte = Beckenmitte, quer im Verhaeltnis der Beckenbreite, in der Hoehe im Verhaeltnis der
# Hueftgelenke (Daemonin: Breite 0,1767 m, Hueftgelenk z 0,99). Winkel: ihre Pofalte liegt quer zur gemessenen Beckendrehung (15 Grad;
# so ist sie in frost_ult.py abgebildet). Ihr Po reicht hoeher hinauf (bis ~1,10), darum oben 5 cm mehr.
P,N,ist,E=uk_lesen()
QU=float(np.linalg.norm((tL_-tR_)[:2]))/.1767; HO=float((tL_[2]+tR_[2])/2)/.99
PC=M0.copy(); PW=-Y0; eL=np.array([math.cos(PW),-math.sin(PW)]); eB=np.array([math.sin(PW),math.cos(PW)])
u_=(P[:,:2]-PC)@eL; v_=(P[:,:2]-PC)@eB
wW=np.clip(1.5*ss((.06*QU-np.abs(u_))/(.03*QU))*ss((P[:,2]-.78*HO)/(.04*HO))*ss((1.09*HO+.05-P[:,2])/(.03*HO))*ss((v_+.08*QU)/(.03*QU)),0,1)
print('P2 Pofalte: PC',np.round(PC,4).tolist(),'PW Grad',round(math.degrees(PW),2),'quer x',round(QU,4),'Hoehe x',round(HO,4),'Punkte',int((wW>0).sum()),'davon > 0,5',int((wW>.5).sum()))
inR=wW>0
Er=E[inR[E[:,0]]|inR[E[:,1]]]
beteiligt=np.unique(np.r_[np.nonzero(inR)[0],Er.ravel()])
gn=[g.name for g in uk.vertex_groups]; KN={b.name for b in ao.data.bones if b.use_deform}
W={int(i):{e.group:e.weight for e in ukm.vertices[int(i)].groups if e.weight>1e-4 and gn[e.group] in KN} for i in beteiligt}
GG=sorted({g for w in W.values() for g in w}); gi={g:k for k,g in enumerate(GG)}
WM=np.zeros((len(P),len(GG)))
for i,w in W.items():
    s_=sum(w.values()) or 1
    for g,x in w.items(): WM[i,gi[g]]=x/s_
WM0=WM.copy()
deg=np.zeros(len(P)); np.add.at(deg,Er[:,0],1); np.add.at(deg,Er[:,1],1)
fk=(.6*wW)[:,None]
for _ in range(40):
    S=np.zeros_like(WM); np.add.at(S,Er[:,0],WM[Er[:,1]]); np.add.at(S,Er[:,1],WM[Er[:,0]])
    WM=WM+(np.where(deg[:,None]>0,S/np.maximum(deg,1)[:,None],WM)-WM)*fk
bm=bmesh.new(); bm.from_mesh(ukm); dl=bm.verts.layers.deform.verify(); bm.verts.ensure_lookup_table()
GGs=set(GG); neu=0
for k in np.nonzero(wW>.01)[0]:
    o=np.argsort(-WM[k])[:4]; s_=WM[k,o].sum() or 1
    dv=bm.verts[int(k)][dl]; bleibt={g:x for g,x in dv.items() if g not in GGs}
    dv.clear()
    for g,x in bleibt.items(): dv[g]=x
    for i in o:
        if WM[k,i]>1e-4: dv[GG[i]]=float(WM[k,i]/s_)
    neu+=1
bm.to_mesh(ukm); bm.free(); ukm.update()
# Kontrolle: Gewichte von thighL/thighR an der Falte vorher/nachher, Einfluesse je Punkt
def g_(n): return gi.get(gn.index(n)) if n in gn else None
iL,iR=g_('thighL'),g_('thighR')
if iL is not None and iR is not None:
    tief=np.nonzero((wW>.9)&(np.abs(u_)<.01))[0]
    print('P2 Falte Mitte (',len(tief),'Punkte): thighL/thighR vorher',np.round(WM0[tief][:,[iL,iR]].mean(0),3).tolist(),'nachher',np.round(WM[tief][:,[iL,iR]].mean(0),3).tolist())
anz=np.array([sum(1 for e in v.groups if e.weight>1e-4 and gn[e.group] in KN) for v in ukm.vertices])
print('P2 Gewichte neu gesetzt',neu,'| Einfluesse je Punkt max',int(anz.max()),'Punkte ohne Einfluss',int((anz==0).sum()),'| Punkte jetzt',len(ukm.vertices))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'frost_unterleib.blend',compress=True); print('P2 gespeichert')