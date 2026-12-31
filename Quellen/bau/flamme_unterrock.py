# Flammenschuetzin: unter dem Rock ein natuerlich geformter Po (Huefte, Po, Schoss, Oberschenkel bis zum Strumpfband) aus dem Ult-Koerper
# statt des Klumpens aus dem Bild-zu-3D-Netz, dazu eine rote Innenseite des Rocks. Vorgehen wie daemon_unterleib.py (Unterleib der Daemonin).
# Kette: ... -> flamme_wippe.py -> flamme_unterleib.py -> hier -> flamme_export.py. Aufruf: blender -b -Y --python flamme_unterrock.py -- <work/flamme>
# Liest work/flamme/flamme_unterleib.blend, schreibt work/flamme/flamme_unterrock.blend. Nur das Netz "Flamme" aendert sich:
# - weg: der Klumpen unter dem Rock. Das sind die Rumpf-Flaechen unter dem Rockbund, die Bein-Flaechen oberhalb der Strumpfband-Oberkante
#   und der "Boden", mit dem das alte Netz den Rock auf Saumhoehe zwischen den Beinen schloss (als Rock markiert, hing an den Rock-Knochen).
#   Die Strumpfbaender werden knapp unter ihrer Oberkante sauber abgeschnitten (eine Ebene je Bein).
# - neu, Material Haut_Ult wie der zweite Skin: die Flaechen des Ult-Koerpers (mit Punkt 2: Pofalte, Scham) von UNTER unter der
#   Schnittkante bis ZOBEN (unter dem Obi). Form vom Ult-Koerper; nur am Strumpfband an die alte Beinflaeche angelegt (knapp darunter)
#   und unter Rock und Obi mit Abstand. Gewichte vom Ult-Koerper, am Strumpfband und unter dem Obi weich in die des Netzes uebergehend.
#   Vertexfarbe "Farbe" = genau die des Ult-Koerpers (Hautschattierung wie im zweiten Skin, keine Angleichung an die Textur).
#   Die alten Punkte bekommen Weiss (im Spiel Albedo x Farbe, also unveraendert).
# - neu, Material Rock_Innen: die Innenseite des Rocks (umgedrehte Kopie der Rockflaechen, INNEN mm nach innen, dieselben Gewichte),
#   roter Stoff, etwas dunkler als aussen, zum Bund hin dunkler; offene Raender sind mit der Aussenseite verbunden.
# Der zweite Skin (UltKoerper, UltRest), die Rock-Knochen und alle anderen Netze bleiben unveraendert.
# Po (31.12., Vorbild Ritterin): die Po-Form kommt unveraendert vom Ult-Koerper. Frueher wurde die Ult-Haut bis 12 cm ueber dem Strumpfband
# auf die (klumpige, 12-24 mm duennere) alte Beinflaeche gelegt und 8 cm weit uebergeblendet: das hat Unterpo und Gesaessfalte plattgedrueckt.
# Jetzt: angelegt wird nur das Band selbst (ANL_OBEN 1,5 cm), darueber wird der Oberschenkel radial um die Beinachse auf die alte Dicke
# geschrumpft (je 10 Grad, nach oben bis RAMPE auslaufend); am Band tragen die Punkte die Gewichte des Strumpfs (BAND_W); der hintere Schritt
# wird geglaettet, Form und Gewichte (SCHRITT_GL); das Wegdruecken unter dem Rock wird breit verteilt (WEIT), ohne Dellen in den Backen;
# hinten eine Gesaessfalte (FALTE, FALTE_H ueber dem Schnitt): der Schenkel darunter wird radial schlanker, die Backe haengt ueber.
# Alle Werte lassen sich zum Vergleich per Umgebung UR_<NAME> setzen (alter Stand: UR_ANL_OBEN=.12 UR_RADIAL=0 UR_SCHRITT_GL=0 UR_BAND_W=0 UR_WEIT=0).
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from flamme_masse import J
A_=sys.argv[sys.argv.index('--')+1:]; WORK=A_[0]+'/'
bpy.ops.wm.open_mainfile(filepath=WORK+'flamme_unterleib.blend')
L=['kopf','haare','rumpf','armR','armL','handR','handL','bogen','sehne','aermelR','aermelL','rock','beinR','beinL']; K={n:i for i,n in enumerate(L)}
LAB_UL,LAB_RI=14,15          # neue Etiketten: Unterleib (Haut_Ult), Rock innen
ZOBEN=1.10                   # Oberkante des neuen Bereichs (unter dem Obi)
UNTER=.02                    # so weit reicht die neue Haut unter das Strumpfband
INNEN=.001                   # Abstand der Rock-Innenseite
cx,cy=0.0,-.045              # Hueftachse (wie die Rockketten in flamme_rig.py)
ANL_OBEN=float(os.environ.get('UR_ANL_OBEN','.015'))   # so weit ueber dem Schnitt wird die Ult-Haut auf die alte Beinflaeche gelegt
UEBERG=float(os.environ.get('UR_UEBERG','.08'))       # Uebergang (Weg ueber die Flaeche) von dort in die Form des Ult-Koerpers
RADIAL=os.environ.get('UR_RADIAL','1')=='1'; SCHRITT_GL=int(os.environ.get('UR_SCHRITT_GL','40')); BAND_W=os.environ.get('UR_BAND_W','1')=='1'; WEIT=int(os.environ.get('UR_WEIT','12')); FALTE=float(os.environ.get('UR_FALTE','.012')); FALTE_H=float(os.environ.get('UR_FALTE_H','.055')); FALTE_W=float(os.environ.get('UR_FALTE_W','.012')); RAMPE=float(os.environ.get('UR_RAMPE','.10'))
def ss(t): t=np.clip(t,0,1); return t*t*(3-2*t)
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def segd(P,a,b): q=b-a; t=np.clip(((P-a)@q)/(q@q),0,1); return np.linalg.norm(P-a-t[:,None]*q,axis=1)
fl=bpy.data.objects['Flamme']; me=fl.data; uk=bpy.data.objects['UltKoerper']; mu=uk.data

# ---------------------------------------------------------------- 0. Netz Flamme lesen
n=len(me.vertices); P=np.empty(n*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3)
nf=len(me.polygons); lab=np.empty(nf,np.int32); me.attributes['lab'].data.foreach_get('value',lab)
fc=np.empty(nf*3); me.polygons.foreach_get('center',fc); fc=fc.reshape(-1,3); fn=np.empty(nf*3); me.polygons.foreach_get('normal',fn); fn=fn.reshape(-1,3)
ls=np.empty(nf,np.int64); me.polygons.foreach_get('loop_start',ls); lt=np.empty(nf,np.int64); me.polygons.foreach_get('loop_total',lt)
fvi=np.empty(len(me.loops),np.int64); me.loops.foreach_get('vertex_index',fvi)
uv=np.empty(len(me.loops)*2); me.uv_layers.active.data.foreach_get('uv',uv); uv=uv.reshape(-1,2)
mt=me.materials[0]; cm=[nd.image for nd in mt.node_tree.nodes if nd.type=='TEX_IMAGE' and nd.image and nd.image.name.startswith('Color')][0]
w_,h_=cm.size; CI=np.empty(w_*h_*4,np.float32); cm.pixels.foreach_get(CI); CI=CI.reshape(h_,w_,4)[...,:3]
for ax_ in (0,1): CI=sum(np.roll(CI,s_,ax_) for s_ in (-2,-1,0,1,2))/5 # 5x5 weich fuer Farbproben
fuv=np.add.reduceat(uv,ls)/lt[:,None]; fcol=CI[np.clip((fuv[:,1]*h_).astype(int),0,h_-1),np.clip((fuv[:,0]*w_).astype(int),0,w_-1)]
gn=[g.name for g in fl.vertex_groups]; W=np.zeros((n,len(gn)),np.float32)
for v in me.vertices:
    for e in v.groups: W[v.index,e.group]=e.weight
wr=W[:,[i for i,g in enumerate(gn) if g.startswith('rock')]].sum(1); wrf=np.add.reduceat(wr[fvi],ls)/lt
hz=np.hypot(fc[:,0]-cx,fc[:,1]-cy); ang=np.degrees(np.arctan2(fc[:,0]-cx,-(fc[:,1]-cy)))%360
rad=np.stack([fc[:,0]-cx,fc[:,1]-cy,np.zeros(nf)],1)/np.maximum(hz,1e-6)[:,None]
haut=(fcol[:,0]>.55)&(fcol[:,0]-fcol[:,2]>.12)&(fcol[:,1]>.35)&(fcol.min(1)<=.72)
rot=(fcol[:,0]>.35)&(fcol[:,1]<.25)&(fcol[:,2]<.25)
print('UR Flamme: Punkte',n,'Flaechen',nf,'Materialien',[m.name[:12] for m in me.materials])

# ---------------------------------------------------------------- 1. Sichtbarkeit von aussen (Ruhelage): je Flaeche 15 Strahlen von schraeg aussen
# (um die Richtung von der Hueftachse weg +-60 Grad, von 10 Grad unten bis 40 Grad oben); sichtbar, wenn ein Strahl zuerst diese Flaeche trifft.
# Verdecken koennen alle Flaechen ausser den Haaren (die haengen im Spiel per Physik auch anders).
keepF=np.nonzero(lab!=K['haare'])[0]; FPOLY=[me.polygons[i].vertices[:] for i in keepF]
bvhA=BVHTree.FromPolygons([tuple(p) for p in P],FPOLY); idxA=keepF
def sichtbar(ids):
    out=np.zeros(len(ids),bool)
    for k,i in enumerate(ids):
        r0=rad[i]; c=Vector(fc[i])
        for al in (-60,-30,0,30,60):
            ca,sa=math.cos(math.radians(al)),math.sin(math.radians(al)); hx,hy=r0[0]*ca-r0[1]*sa,r0[0]*sa+r0[1]*ca
            for be in (-10,15,40):
                cb,sb=math.cos(math.radians(be)),math.sin(math.radians(be)); d=Vector((hx*cb,hy*cb,sb))
                if d.dot(Vector(fn[i]))<=.05: continue
                h=bvhA.ray_cast(c+d*.6,-d,.62)
                if h[0] is not None and (idxA[h[2]]==i or (h[0]-c).length<.002): out[k]=True; break
            if out[k]: break
    return out
# ---------------------------------------------------------------- 1b. Rock: Aussenflaeche mit waagerechten Strahlen von aussen auf die Hueftachse (je 1 Grad und 4 mm),
# getroffen werden Rockflaechen und die roten Rumpf-Flaechen am Rockbund, die nach aussen zeigen (Quasten, Boden und Rueckseiten zaehlen nicht).
# Was mehr als TIEF innerhalb dieser Aussenflaeche liegt (am Bund ab z .98 schon ab TIEF_BUND), ist Klumpen bzw. der Boden zwischen den Beinen.
TIEF,TIEF_BUND=.025,.015
rk=np.nonzero(lab==K['rock'])[0]
aussen_k=np.nonzero(((lab==K['rock'])|((lab==K['rumpf'])&rot&(fc[:,2]>.97)))&(fc[:,2]<1.08))[0]
bvhO=BVHTree.FromPolygons([tuple(p) for p in P],[me.polygons[i].vertices[:] for i in aussen_k])
GA=np.arange(0,360,1.0); GZ=np.arange(.86,1.072,.004); RG=np.full((len(GZ),len(GA)),np.nan)
for iz,zz in enumerate(GZ):
    for ia,a in enumerate(GA):
        d=Vector((math.sin(math.radians(a)),-math.cos(math.radians(a)),0)); o=Vector((cx,cy,zz))+d*.6; rest=.6
        for _ in range(4):
            h=bvhO.ray_cast(o,-d,rest)
            if h[0] is None: break
            j=aussen_k[h[2]]; r_=math.hypot(h[0].x-cx,h[0].y-cy)
            if fn[j]@rad[j]>.25 and r_>.09: RG[iz,ia]=r_; break
            o=h[0]-d*1e-4; rest=r_-1e-4
            if rest<.05: break
for iz in range(len(GZ)): # Luecken je Hoehe ueber den Winkel fuellen
    ok=np.isfinite(RG[iz])
    if ok.sum()>=3: RG[iz,~ok]=np.interp(GA[~ok],GA[ok],RG[iz,ok],period=360)
for iz in range(len(GZ)-2,-1,-1): # ganz ohne Treffer: vom Band darueber
    if not np.isfinite(RG[iz]).any(): RG[iz]=RG[iz+1]
for iz in range(1,len(GZ)):
    if not np.isfinite(RG[iz]).any(): RG[iz]=RG[iz-1]
def aussen_r(F):
    a=np.degrees(np.arctan2(F[:,0]-cx,-(F[:,1]-cy)))%360; zf=np.clip((F[:,2]-GZ[0])/.004,0,len(GZ)-1.001); i0=np.floor(zf).astype(int); fz=zf-i0
    a0=np.floor(a).astype(int)%360; a1=(a0+1)%360; fa=a-np.floor(a)
    r0=RG[i0,a0]*(1-fa)+RG[i0,a1]*fa; r1=RG[i0+1,a0]*(1-fa)+RG[i0+1,a1]*fa; return r0*(1-fz)+r1*fz
tief=aussen_r(fc)-hz
inner=(fc[:,2]>.85)&(fc[:,2]<1.06)&(tief>np.where(fc[:,2]>=.98,TIEF_BUND,TIEF))
boden=(lab==K['rock'])&inner
print('UR Rock: Aussenflaeche aus',int(np.isfinite(RG).sum()),'Strahlen; Flaechen',len(rk),'Boden weg',int(boden.sum()),'z %.3f-%.3f'%(fc[boden,2].min(),fc[boden,2].max()) if boden.any() else '','r median %.3f'%np.median(hz[boden]) if boden.any() else '')

# ---------------------------------------------------------------- 2. Strumpfband-Oberkante je Bein = Grenze Haut / Band in der Textur: je 10 Grad um die Beinachse
# (3-mm-Faecher entlang der Achse) dort, wo die Haut aufhoert; Ebene durch diese Kantenpunkte, dazu je 10 Grad die Abweichung der Kante von
# der Ebene (der Schnitt folgt der Kante, 3 mm ins Band hinein: der weisse Rand und der rote Streifen bleiben ganz).
EB={}
def phi_von(Q,e):
    q=Q-e['a']; q=q-np.outer(q@e['ax'],e['ax']); return np.degrees(np.arctan2(q@e['e2'],q@e['e1']))%360
def delta_von(ph,e):
    x=ph/10.0; i0=np.floor(x).astype(int)%36; i1=(i0+1)%36; f=x-np.floor(x); return e['dl'][i0]*(1-f)+e['dl'][i1]*f
for s in 'RL':
    a=J['hip'+s]; b=J['knee'+s]; ax=(b-a)/np.linalg.norm(b-a); e1=np.cross(ax,[0,0,1.]); e1/=np.linalg.norm(e1); e2=np.cross(ax,e1)
    e=dict(a=a,ax=ax,e1=e1,e2=e2); t=(fc-a)@ax; ph=phi_von(fc,e)
    m=(lab==K['bein'+s])&(t>.06)&(t<.26); pts=[]; phs=[]; tks=[]; TB=np.arange(.06,.26,.003)
    for p0 in range(0,360,10):
        k=np.nonzero(m&(np.abs((ph-p0+180)%360-180)<6))[0]
        if len(k)<20: continue
        fr=np.array([haut[kk].mean() if len(kk)>=2 else np.nan for kk in [k[(t[k]>=t0)&(t[k]<t0+.003)] for t0 in TB]])
        i_s=None; n_h=0
        for i in range(len(fr)-1):
            if np.isnan(fr[i]): continue
            if fr[i]>=.5: n_h+=1; continue
            if n_h>=3 and (np.isnan(fr[i+1]) or fr[i+1]<.5): i_s=i; break
        if i_s is None: continue
        te=TB[i_s]; kk=k[(t[k]>=te-.004)&(t[k]<te+.002)]
        if len(kk)<2: continue
        pts.append(fc[kk].mean(0)); phs.append(p0); tks.append(te)
    pts=np.array(pts); phs=np.array(phs); ok=np.ones(len(pts),bool)
    for it in range(2):
        c=pts[ok].mean(0); nrm=np.linalg.svd(pts[ok]-c)[2][2]
        if nrm@ax<0: nrm=-nrm
        res=(pts-c)@nrm; ok=np.abs(res-np.median(res))<.015
    dl=np.interp(np.arange(0,360,10),phs[ok],res[ok],period=360); dl=(np.roll(dl,1)+2*dl+np.roll(dl,-1))/4
    e.update(c=c,n=nrm,dl=dl+.003); EB[s]=e
    print('UR Strumpfband',s,'Kantenpunkte',len(pts),'davon genutzt',int(ok.sum()),'t der Kante',np.round(np.percentile(tks,[5,50,95]),3).tolist(),'Ebene',np.round(c,3).tolist(),np.round(nrm,3).tolist(),'Kante gegen Ebene mm',np.round(dl*1000,1).tolist())
def bein_naechst(Q): return np.where(segd(Q,J['hipR'],J['kneeR'])<segd(Q,J['hipL'],J['kneeL']),0,1)
def schnitt_abst(Q,s): e=EB[s]; return (Q-e['c'])@e['n']-delta_von(phi_von(Q,e),e)
def unter_schnitt(Q):
    s_=bein_naechst(Q); return np.where(s_==0,schnitt_abst(Q,'R'),schnitt_abst(Q,'L')),s_
# ---------------------------------------------------------------- 3. was vom Klumpen wegfaellt (ausser den Beinflaechen, die erst nach dem Schnitt)
# Rumpf: unter dem Rockbund mehr als TIEF innerhalb der Rock-Aussenflaeche (Klumpen), dazu die Haut im Schlitz (die neue Haut liegt dort)
weg_r=(lab==K['rumpf'])&(hz<.26)&(fc[:,2]<1.045)&(inner|haut)
print('UR Rumpf weg',int(weg_r.sum()),'(innen',int((weg_r&inner).sum()),'Haut',int((weg_r&haut).sum()),')')
du,sb=unter_schnitt(fc); weg_b=np.isin(lab,[K['beinR'],K['beinL']])&(du<0)&(fc[:,2]>.5)
# Hautproben (Textur) der wegfallenden Haut, fuer den Farbton der neuen Haut
kref=np.nonzero((weg_r|weg_b)&haut)[0]; vref=sichtbar(kref); ref=kref[vref]; RC=lin(fcol[ref]); RP=fc[ref]
print('UR Hautproben (in Ruhe sichtbare Haut, die wegfaellt)',len(ref),'von',len(kref),'Farbe linear median',np.round(np.median(RC,0),3).tolist())
# alte Beinflaeche am Strumpfband (fuer das Anlegen der neuen Haut): Bein-Flaechen bis 7 cm ueber und 5 cm unter dem Schnitt, ohne Klumpen
BVB={}
for s,li in (('R',K['beinR']),('L',K['beinL'])):
    ds_=schnitt_abst(fc,s); k0=np.nonzero((lab==li)&(ds_>-ANL_OBEN)&(ds_<.05))[0]; k=k0[sichtbar(k0)|(ds_[k0]>-.004)]
    print('UR alte Beinflaeche',s,'Flaechen',len(k0),'sichtbar oder Band',len(k))
    bmB=bmesh.new(); bmB.from_mesh(me); bmesh.ops.delete(bmB,geom=[f for f in bmB.faces if f.index not in set(k.tolist())],context='FACES'); BVB[s]=BVHTree.FromBMesh(bmB); bmB.free()

hell=(fcol.min(1)>.45)&~haut&~rot&np.isin(lab,[K['rock'],K['rumpf']])&(fc[:,2]>.84)&(fc[:,2]<1.0)&(hz<.2)&~boden&~weg_r&~weg_b
# dazu: Rockflaechen mit aufgemalter Haut und helle Rock-/Rumpf-Reste (auch tiefer, bis z .76), die man in Ruhe von aussen NICHT sieht
# (innere Stuecke des alten Klumpens, beim Sprinten als Fetzen am Po und als Lappen im Schritt sichtbar). Sichtbare (Saum, Spitze) bleiben.
kand=np.nonzero((((lab==K['rock'])&haut)|(np.isin(lab,[K['rock'],K['rumpf']])&(fcol.min(1)>.45)&~haut&~rot))&(fc[:,2]>.76)&(fc[:,2]<1.06)&(hz<.24)&~boden&~weg_r&~hell)[0]
vk_=sichtbar(kand); hell[kand[~vk_]]=True
print('UR innere Haut-/Hell-Reste weg',int((~vk_).sum()),'von',len(kand),'(sichtbare bleiben)')
print('UR helle Reste weg',int(hell.sum()),'Teile',{L[x]:int((lab[hell]==x).sum()) for x in np.unique(lab[hell])})
if '--debug' in sys.argv:
    # Diagnose: nichts loeschen, wegfallende Flaechen nach Grund einfaerben (gruen Boden, blau Rumpf, magenta Bein, gelb helle Reste) und als /tmp/opencode/ur_debug.blend speichern
    bmD=bmesh.new(); bmD.from_mesh(me); bmD.faces.ensure_lookup_table()
    kh_=np.nonzero(hell)[0]; print('UR DEBUG helle Reste',len(kh_),'Teile',{L[x]:int((lab[kh_]==x).sum()) for x in np.unique(lab[kh_])},'tief cm',np.round(np.percentile(tief[kh_]*100,[5,25,50,75,95]),1).tolist() if len(kh_) else '-')
    for nm_,col_ in (('_dbg_boden',(0,1,0,1)),('_dbg_rumpf',(0,.3,1,1)),('_dbg_bein',(1,0,1,1)),('_dbg_hell',(1,.9,0,1))):
        m_=bpy.data.materials.new(nm_); m_.diffuse_color=col_; m_.use_nodes=True; [x for x in m_.node_tree.nodes if x.type=='BSDF_PRINCIPLED'][0].inputs['Base Color'].default_value=col_; me.materials.append(m_)
    for f in bmD.faces:
        i=f.index
        if boden[i]: f.material_index=1
        elif weg_r[i]: f.material_index=2
        elif weg_b[i]: f.material_index=3
        elif hell[i]: f.material_index=4
    bmD.to_mesh(me); bmD.free()
    vb=np.nonzero(weg_b)[0]; vsb=sichtbar(vb); vr=np.nonzero(weg_r)[0]; vsr=sichtbar(vr)
    print('UR DEBUG Bein weg',len(vb),'davon sichtbar',int(vsb.sum()),'sichtbar&nicht Haut',int((vsb&~haut[vb]).sum()),'z dieser',np.round(np.percentile(fc[vb[vsb&~haut[vb]],2],[5,50,95]),3).tolist() if (vsb&~haut[vb]).any() else '-')
    print('UR DEBUG Rumpf weg',len(vr),'davon sichtbar',int(vsr.sum()),'sichtbar&nicht Haut',int((vsr&~haut[vr]).sum()),'z dieser',np.round(np.percentile(fc[vr[vsr&~haut[vr]],2],[5,50,95]),3).tolist() if (vsr&~haut[vr]).any() else '-')
    bi=np.nonzero(boden)[0]; vbo=sichtbar(bi); nr=np.einsum('ij,ij->i',fn[bi],rad[bi])
    print('UR DEBUG Boden',len(bi),'sichtbar',int(vbo.sum()),'Normale radial: <-.3',int((nr<-.3).sum()),'-.3..+.3',int((np.abs(nr)<=.3).sum()),'>.3',int((nr>.3).sum()))
    for a0,a1 in ((120,170),(190,240),(60,110),(250,300),(330,30)):
        k=bi[((ang[bi]-a0)%360)<((a1-a0)%360)]
        if not len(k): continue
        vk=sichtbar(k); nk=np.einsum('ij,ij->i',fn[k],rad[k])
        print('UR DEBUG  Winkel %d-%d: Boden %d sichtbar %d, tief cm %s, z %s, r %s, n_rad %s'%(a0,a1,len(k),vk.sum(),np.round(np.percentile(tief[k]*100,[5,50,95]),1).tolist(),np.round(np.percentile(fc[k,2],[5,50,95]),3).tolist(),np.round(np.percentile(hz[k],[5,50,95]),3).tolist(),np.round(np.percentile(nk,[5,50,95]),2).tolist()))
    bpy.ops.wm.save_as_mainfile(filepath='/tmp/opencode/ur_debug.blend',compress=True); print('UR DEBUG gespeichert'); sys.exit(0)
# ---------------------------------------------------------------- 4. Schnitt an den Strumpfbaendern, Klumpen entfernen
bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
ll=bm.faces.layers.int['lab']; dl=bm.verts.layers.deform.active; uvl=bm.loops.layers.uv.active
lw=bm.faces.layers.int.new('_weg')
for f in bm.faces: f[lw]=1 if (weg_r[f.index] or boden[f.index] or hell[f.index]) else 0
for s in 'RL':
    e=EB[s]; li=K['bein'+s]; fs=[]
    for f in bm.faces:
        if f[ll]!=li: continue
        if abs(schnitt_abst(np.array(f.calc_center_median())[None],s)[0])<.03: fs.append(f)
    vs=list({v for f in fs for v in f.verts}); verschub={}
    for v in vs: # die Kante wird zur Ebene: Punkte um die Abweichung der Kante verschieben, schneiden, zurueck
        dd=float(delta_von(phi_von(np.array(v.co)[None],e),e)[0]); verschub[v]=dd; v.co=v.co-Vector(e['n'])*dd
    geom=vs+list({x for f in fs for x in f.edges})+fs
    r_=bmesh.ops.bisect_plane(bm,geom=geom,dist=1e-6,plane_co=Vector(e['c']),plane_no=Vector(e['n']))
    for v in vs: v.co=v.co+Vector(e['n'])*verschub[v]
    nvs=[x for x in r_['geom_cut'] if isinstance(x,bmesh.types.BMVert) and x not in verschub]
    for v in nvs: v.co=v.co+Vector(e['n'])*float(delta_von(phi_von(np.array(v.co)[None],e),e)[0])
    print('UR Schnitt',s,'Flaechen',len(fs),'neue Punkte',len(nvs))
bm.faces.ensure_lookup_table()
for f in bm.faces:
    if f[ll] in (K['beinR'],K['beinL']):
        c=np.array(f.calc_center_median())[None]; d_=schnitt_abst(c,'R' if f[ll]==K['beinR'] else 'L')
        if d_[0]<0 and c[0,2]>.5: f[lw]=1
wf=[f for f in bm.faces if f[lw]]; print('UR Flaechen weg gesamt',len(wf))
bmesh.ops.delete(bm,geom=wf,context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.faces.layers.int.remove(lw); bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
print('UR nach dem Entfernen: Punkte',len(bm.verts),'Flaechen',len(bm.faces))

# ---------------------------------------------------------------- 5. Ult-Koerper: Bereich waehlen
nu=len(mu.vertices); U=np.empty(nu*3); mu.vertices.foreach_get('co',U); U=U.reshape(-1,3); mu.update(); NU=np.empty(nu*3); mu.vertex_normals.foreach_get('vector',NU); NU=NU.reshape(-1,3)
gu=[g.name for g in uk.vertex_groups]; WU=np.zeros((nu,len(gu)),np.float32)
for v in mu.vertices:
    for e in v.groups: WU[v.index,e.group]=e.weight
FU=np.empty(nu*4,np.float32); mu.color_attributes['Farbe'].data.foreach_get('color',FU); FU=FU.reshape(-1,4)[:,:3]
HB=np.array([nd for nd in bpy.data.materials['Haut_Ult'].node_tree.nodes if nd.type=='BSDF_PRINCIPLED'][0].inputs['Base Color'].default_value[:3])
arm=WU[:,[i for i,g in enumerate(gu) if g.startswith(('upperarm','forearm','hand','clav'))]].sum(1)>1e-3
# Die Oberschenkel liegen in der Ausgangspose dicht beieinander. An der
# Innenseite ist die geometrisch naechste Beinachse nicht immer die eigene.
# Das intakte Ult-Rig kennt die Seite auch dort eindeutig.
sU=np.where(WU[:,gu.index('thighR')] >= WU[:,gu.index('thighL')],0,1)
dU=np.where(sU==0,schnitt_abst(U,'R'),schnitt_abst(U,'L'))
selv=(~arm)&(U[:,2]<=ZOBEN)&(U[:,2]>.5)&(dU<=UNTER)
UP=[np.array(p.vertices) for p in mu.polygons]
fsel=np.array([selv[p].all() for p in UP])
# nur das grosse zusammenhaengende Stueck
bmU=bmesh.new(); bmU.from_mesh(mu); bmU.faces.ensure_lookup_table(); seen=np.zeros(len(UP),bool); best=[]
for f0 in np.nonzero(fsel)[0]:
    if seen[f0]: continue
    st=[f0]; seen[f0]=True; ids=[]
    while st:
        f=st.pop(); ids.append(f)
        for ed in bmU.faces[f].edges:
            for g in ed.link_faces:
                if fsel[g.index] and not seen[g.index]: seen[g.index]=True; st.append(g.index)
    if len(ids)>len(best): best=ids
bmU.free(); FL=sorted(best); vi=np.unique(np.concatenate([UP[i] for i in FL])); neu_i={int(j):k for k,j in enumerate(vi)}
print('UR Ult-Bereich: Flaechen',len(FL),'von',int(fsel.sum()),'Punkte',len(vi),'z %.3f-%.3f'%(U[vi,2].min(),U[vi,2].max()))
Q=U[vi].copy(); NQ=NU[vi]; sQ=sU[vi]
nb=[[] for _ in vi]
for i in FL:
    p=UP[i]
    for a_,b_ in zip(p,np.roll(p,1)): ka,kb=neu_i[int(a_)],neu_i[int(b_)]; nb[ka].append(kb); nb[kb].append(ka)
nb=[np.array(sorted(set(x))) for x in nb]
def glaetten(F,it,fest=None):
    for _ in range(it):
        G=np.array([F[x].mean(0) if len(x) else F[k] for k,x in enumerate(nb)])
        F=np.where(fest[:,None],F,G) if fest is not None else G
    return F

# ---------------------------------------------------------------- 5b. Schritt hinten (Damm, untere Pospalte): die MakeHuman-Details dort (Falten, Scham-Raender) liegen beim Laufen
# als unruhige Fetzen zwischen den Schenkeln. Weich glaetten (Laplace, dann Taubin gegen Schwund), nach aussen auslaufend.
if SCHRITT_GL>0:
    wS=ss((.055-np.abs(Q[:,0]))/.03)*ss((.885-Q[:,2])/.05)*ss((Q[:,1]-(-.06))/.04)
    rS=np.nonzero(wS>0)[0]; wr_=wS[rS]
    for _ in range(SCHRITT_GL):
        G=np.array([Q[nb[k]].mean(0) for k in rS]); Q[rS]+=(G-Q[rS])*(wr_*.5)[:,None]
    for _ in range(15):
        G=np.array([Q[nb[k]].mean(0) for k in rS]); Q[rS]+=(G-Q[rS])*(wr_*.5)[:,None]
        G=np.array([Q[nb[k]].mean(0) for k in rS]); Q[rS]+=(G-Q[rS])*(wr_*-.53)[:,None]
    print('UR Schritt hinten geglaettet: Punkte',len(rS),'Runden',SCHRITT_GL)
# ---------------------------------------------------------------- 6. Form: wo in Ruhe ihre Beine zu sehen sind (Oberschenkel unter dem Rock, Strumpfband) genau auf
# die alte Beinflaeche: naechster Punkt der alten Flaeche (senkrecht darunter, nicht ihr Rand), 0,8 mm darunter, unter dem Strumpfband 1,5 mm;
# daneben auf 4 cm (Weg ueber die Flaeche) weich in die Form des Ult-Koerpers.
ziel=np.zeros((len(vi),3)); hat=np.zeros(len(vi),bool)
for k in range(len(vi)):
    bv=BVB['R' if sQ[k]==0 else 'L']; p=Vector(Q[k]); h=bv.find_nearest(p,.025)
    if h[0] is None: continue
    co,nn,_,dd=h; nn=Vector(nn)
    if nn.dot(Vector(NQ[k]))<0: nn=-nn
    if dd>.002 and abs((p-co).dot(nn))<.85*dd: continue
    dcut=float(schnitt_abst(np.array(co[:])[None],'R' if sQ[k]==0 else 'L')[0])
    ziel[k]=np.array((co-nn*(.0008+.0007*float(ss((dcut+.003)/.006))))[:]); hat[k]=True
OFF=np.where(hat[:,None],ziel-Q,0.0)
# Weg ueber die Flaeche zum naechsten angelegten Punkt (Kantenlaengen)
kl=[np.linalg.norm(Q[x]-Q[k],axis=1) if len(x) else np.zeros(0) for k,x in enumerate(nb)]
weg=np.where(hat,0.0,np.inf); nah=np.arange(len(vi))
for _ in range(60):
    neu_=weg.copy(); nn_=nah.copy()
    for k,x in enumerate(nb):
        if not len(x): continue
        c_=weg[x]+kl[k]; j=int(np.argmin(c_))
        if c_[j]<neu_[k]: neu_[k]=c_[j]; nn_[k]=nah[x[j]]
    if np.array_equal(neu_,weg): break
    weg,nah=neu_,nn_
# Uebergang 8 cm und stark geglaettet (mit 4 cm gab es am unteren Po eine sichtbare Delle ueber dem Strumpfband)
fo=np.where(hat,1.0,ss(1-weg/UEBERG))
O2=np.where(hat[:,None],OFF,OFF[nah]*fo[:,None]); O2=glaetten(O2,10,hat)
if RADIAL:
    # Oberschenkel radial (um die Beinachse) auf die Dicke der alten Beine am Strumpfband: je 10 Grad die mittlere radiale Verschiebung
    # der angelegten Punkte, nach oben (Abstand ueber dem Schnitt) weich auslaufend bis RAMPE. Der Po darueber behaelt die Ult-Form.
    O2=OFF.copy()
    for s,si in (('R',0),('L',1)):
        e=EB[s]; m=np.nonzero(sQ==si)[0]; q=Q[m]-e['a']; tt=q@e['ax']; rv=q-np.outer(tt,e['ax']); rr=np.linalg.norm(rv,axis=1); rd=rv/np.maximum(rr,1e-6)[:,None]
        ph=phi_von(Q[m],e); hm=hat[m]; dr=np.einsum('ij,ij->i',OFF[m],rd); bi=(ph//10).astype(int)%36
        DR=np.array([np.median(dr[hm&(bi==b)]) if (hm&(bi==b)).sum()>3 else np.nan for b in range(36)])
        ok_=np.isfinite(DR); DR=np.interp(np.arange(36),np.arange(36)[ok_],DR[ok_],period=36)
        for _ in range(2): DR=(np.roll(DR,1)+2*DR+np.roll(DR,-1))/4
        x_=ph/10.0; i0=np.floor(x_).astype(int)%36; fr=x_-np.floor(x_); dphi=DR[i0]*(1-fr)+DR[(i0+1)%36]*fr
        da=-schnitt_abst(Q[m],s); f=ss(1-np.maximum(da,0)/RAMPE)
        O2[m]=np.where(hm[:,None],OFF[m],rd*(dphi*f)[:,None])
        print('UR Radial',s,'Schrumpfung mm je 30 Grad',np.round(DR[::3]*1000,1).tolist())
    O2=glaetten(O2,6,hat)
Q=Q+O2
if FALTE>0:
    # Gesaessfalte: der Ult-Oberschenkel waechst hinten vom Strumpfband bis unter die Backe wie ein Kegel (keine Falte). Hinten (um die
    # Rueckseite +-70 Grad, weich auslaufend) wird er radial schlanker: vom Band (1 cm darueber 0) bis zur Falte FALTE_H ansteigend auf
    # FALTE, darueber auf FALTE_W wieder 0 - die Backe haengt ueber, darunter ein schlanker Schenkel.
    for s,si in (('R',0),('L',1)):
        e=EB[s]; m=np.nonzero(sQ==si)[0]; q=Q[m]-e['a']; tt=q@e['ax']; rv=q-np.outer(tt,e['ax']); rr=np.linalg.norm(rv,axis=1); rd=rv/np.maximum(rr,1e-6)[:,None]
        pb=float(phi_von((e['a']+np.array([0,.1,0]))[None],e)[0]); dph=np.abs((phi_von(Q[m],e)-pb+180)%360-180); da=-schnitt_abst(Q[m],s)
        g=np.where(da<FALTE_H,ss((da-.01)/(FALTE_H-.01))**1.5,ss(1-(da-FALTE_H)/FALTE_W))*ss((75-dph)/35)
        Q[m]-=rd*(FALTE*g)[:,None]
        print('UR Gesaessfalte',s,'Punkte',int((g>.01).sum()),'max mm %.1f'%(FALTE*g.max()*1000))
    Q=glaetten(Q,2,hat)
# Streifen knapp ueber dem Strumpfband glaetten (die alte Beinflaeche ist dort unruhig; das Band selbst, bis 3 mm darueber, bleibt fest)
daQ=np.where(sQ==0,-schnitt_abst(Q,'R'),-schnitt_abst(Q,'L')); wQ=ss((daQ-.003)/.008)*ss((.05-daQ)/.015); rQ=np.nonzero(wQ>0)[0]
for _ in range(12):
    G=np.array([Q[nb[k]].mean(0) for k in rQ]); Q[rQ]+=(G-Q[rQ])*(wQ[rQ]*.5)[:,None]
    G=np.array([Q[nb[k]].mean(0) for k in rQ]); Q[rQ]+=(G-Q[rQ])*(wQ[rQ]*-.53)[:,None]
print('UR Streifen ueber dem Band geglaettet: Punkte',len(rQ))
ol=np.linalg.norm(OFF[hat],axis=1) if hat.any() else np.zeros(1)
_dq=np.where(sQ==0,schnitt_abst(Q-O2,'R'),schnitt_abst(Q-O2,'L')); _sg=np.einsum('ij,ij->i',OFF,NQ)
for _a,_b in ((-.15,-.08),(-.08,-.04),(-.04,-.02),(-.02,0),(0,.03)):
    _m=hat&(_dq>=_a)&(_dq<_b)
    if _m.any(): print('UR Anlegen ueber Schnitt %.0f..%.0f cm: Punkte %d, Normalabstand mm p5/50/95'%(-_b*100,-_a*100,_m.sum()),np.round(np.percentile(_sg[_m]*1000,[5,50,95]),1).tolist())
print('UR Anlegen an die alte Beinflaeche: Punkte',int(hat.sum()),'Verschiebung mm median %.2f max %.2f, Uebergang bis 8 cm: Punkte %d'%(np.median(ol)*1000,ol.max()*1000,int(((fo>0)&~hat).sum())))# b) unter Rock und Obi: aussen liegt das verbliebene Netz (Rock, Rumpf, ohne helle Reste). Fuer jeden Hautpunkt wird waagerecht von
# aussen zur Hueftachse gestrahlt und die erste von aussen sichtbare Huelle mit Normale zur Hueftachse hin gesucht; liegt die Haut
# ausserhalb, wird sie nur radial (in der XY-Ebene, Hoehe und Winkel bleiben) dahinter gezogen: 6 mm hinter Rock, 3,3 mm hinter Rumpf/Obi.
# Die noetige Tiefe wird weich verteilt, damit keine Dellen oder Kanten entstehen; am Strumpfband feste Punkte bleiben unveraendert.
bm.verts.index_update(); bm.faces.index_update(); bm.faces.ensure_lookup_table()
VB_=[v.co[:] for v in bm.verts]; FB_=[f for f in bm.faces if f[ll]!=K['haare']]
bvhR_=BVHTree.FromPolygons(VB_,[[v.index for v in f.verts] for f in FB_])
huelle=[f for f in bm.faces if f[ll] in (K['rock'],K['rumpf']) and f.calc_center_median().z>.85 and f.calc_center_median().z<1.15]
hsicht=np.zeros(len(huelle),bool)
for k,f in enumerate(huelle):
    c=f.calc_center_median(); r0=np.array([c[0]-cx,c[1]-cy,0.0]); rr=math.hypot(r0[0],r0[1])
    if rr<1e-6: continue
    r0/=rr; nrm=np.array(f.normal[:])
    for al in (-60,-30,0,30,60):
        ca,sa=math.cos(math.radians(al)),math.sin(math.radians(al)); hx,hy=r0[0]*ca-r0[1]*sa,r0[0]*sa+r0[1]*ca
        for be in (-10,15,40):
            cb,sb=math.cos(math.radians(be)),math.sin(math.radians(be)); d=Vector((hx*cb,hy*cb,sb))
            if d.dot(Vector(nrm))<=.05: continue
            h=bvhR_.ray_cast(c+d*.6,-d,.62)
            if h[0] is not None and (h[0]-c).length<.002: hsicht[k]=True; break
        if hsicht[k]: break
bmH=bmesh.new(); vm={}
for k,f in enumerate(huelle):
    if not hsicht[k]: continue
    vs=[]
    for v in f.verts:
        if v not in vm: vm[v]=bmH.verts.new(v.co)
        vs.append(vm[v])
    try: g=bmH.faces.new(vs); g.material_index=(0 if f[ll]==K['rock'] else 1)
    except ValueError: pass
bmH.faces.ensure_lookup_table(); bmH.normal_update(); bvhH=BVHTree.FromBMesh(bmH); HM=np.array([g.material_index for g in bmH.faces]); HN=np.array([g.normal[:] for g in bmH.faces])
print('UR Huelle ueber der neuen Haut: Flaechen',len(bmH.faces),'von',len(huelle),'sichtbar',int(hsicht.sum()))
def deckel(dxy,z):
    o=Vector((cx+dxy[0]*.50,cy+dxy[1]*.50,z)); dv=Vector((dxy[0],dxy[1],0))
    for _ in range(12):
        h=bvhH.ray_cast(o,-dv,.90)
        if h[0] is None: return None
        hp=h[0]; R=math.hypot(hp.x-cx,hp.y-cy)
        if (hp.x-cx)*dxy[0]+(hp.y-cy)*dxy[1]<.03: return None
        n=HN[h[2]]
        if n[0]*dxy[0]+n[1]*dxy[1]>.35 and abs(n[2])<.85:
            if z<1.0 and R<.14: return None
            return R,int(HM[h[2]])
        o=hp-dv*1e-4
    return None
rq=np.hypot(Q[:,0]-cx,Q[:,1]-cy); aq=np.arctan2(Q[:,0]-cx,-(Q[:,1]-cy))
t_raw=np.zeros(len(vi))
for k in range(len(vi)):
    if Q[k,2]<.80 or Q[k,2]>1.14 or hat[k]: continue
    c=deckel((math.sin(aq[k]),-math.cos(aq[k])),Q[k,2])
    if c is None: continue
    R,kd=c; m=.006 if kd==0 else .0033
    t_raw[k]=max(0.0,rq[k]-(R-m))
t=np.where(hat,0.0,t_raw); t_eng=None
if WEIT>0:
    t_eng=t.copy()
    for _ in range(24):
        g=np.array([t_eng[x].mean() if len(x) else t_eng[k] for k,x in enumerate(nb)]); t_eng=np.where(hat,0.0,np.maximum(t_raw,.5*t_eng+.5*g))
    # gross verteilen: erst ausdehnen (Maximum der Nachbarn), dann ebenso weit glaetten -> breite flache Mulde statt Delle
    for _ in range(WEIT): t=np.where(hat,0.0,np.array([max(t[k],t[x].max()) if len(x) else t[k] for k,x in enumerate(nb)]))
    for _ in range(2*WEIT):
        g=np.array([t[x].mean() if len(x) else t[k] for k,x in enumerate(nb)]); t=np.where(hat,0.0,.5*t+.5*g)
for _ in range(24):
    g=np.array([t[x].mean() if len(x) else t[k] for k,x in enumerate(nb)])
    t=np.where(hat,0.0,np.maximum(t_raw,.5*t+.5*g))
if t_eng is not None:
    mW=ss((Q[:,1]-(cy-.07))/.04); t=mW*t+(1-mW)*t_eng  # breit ueberall ausser vorn am Bauch (dort eng wie bisher)
_b=(t_raw>.002)&(Q[:,1]>cy); print('UR Rock-Druck hinten >2 mm: Punkte',int(_b.sum()),'z',np.round(np.percentile(Q[_b,2],[5,50,95]),3).tolist() if _b.any() else '-','x',np.round(np.percentile(Q[_b,0],[5,50,95]),3).tolist() if _b.any() else '-')
mr=(~hat)&(Q[:,2]>.84)&(Q[:,2]<.99)
print('UR Unter Rock/Obi: roh >0',int((t_raw>0).sum()),'max %.1f mm'%(t_raw.max()*1000),'weich >0',int((t>0).sum()),'max %.1f mm'%(t.max()*1000),'Ruecken p50/95/max',np.round(np.percentile(t[mr&(Q[:,1]>0)]*1000,[50,95,100]),1).tolist(),'vorn',np.round(np.percentile(t[mr&(Q[:,1]<=0)]*1000,[50,95,100]),1).tolist(),'Taille max %.1f mm'%(t[(~hat)&(Q[:,2]>=1.0)].max()*1000))
fac=np.where(rq>1e-9,np.clip((rq-t)/np.maximum(rq,1e-9),0,1),1.0)
Q[:,0]=cx+(Q[:,0]-cx)*fac; Q[:,1]=cy+(Q[:,1]-cy)*fac
if os.environ.get('UR_PROFIL')=='1':
    for s,si in (('R',0),('L',1)):
        e=EB[s]; m=np.nonzero(sQ==si)[0]; q=Q[m]-e['a']; tt=q@e['ax']; rv=q-np.outer(tt,e['ax']); rr=np.linalg.norm(rv,axis=1)
        pb=float(phi_von((e['a']+np.array([0,.1,0]))[None],e)[0]); ph=phi_von(Q[m],e); da=-schnitt_abst(Q[m],s)
        for off_ in (-40,-20,0,20,40):
            k=np.abs((ph-pb-off_+180)%360-180)<8
            print('UR PROFIL',s,'phi %+d'%off_,' '.join('%d:%.1f'%(d,np.median(rr[k&(np.abs(da*100-d)<.5)])*100) for d in range(-1,16) if (k&(np.abs(da*100-d)<.5)).sum()>2))
# ---------------------------------------------------------------- 7. Gewichte: Ult-Beinbindung beibehalten, unter dem Obi weich in die Gewichte des Rumpfs
for g in gu:
    if g not in fl.vertex_groups: fl.vertex_groups.new(name=g)
gi={g.name:g.index for g in fl.vertex_groups}
def kd_aus(vs):
    kd=KDTree(len(vs))
    for i,v in enumerate(vs): kd.insert(v.co,i)
    kd.balance(); return kd
obi_v=[v for v in bm.verts if any(f[ll]==K['rumpf'] for f in v.link_faces) and not any(dl in () for _ in ()) and sum(w for gidx,w in v[dl].items() if gn[gidx].startswith('rock'))<.01 and v.co.z>1.0]
KO=kd_aus(obi_v)
ft=ss((Q[:,2]-1.03)/.05)
# Schritt-Bruecke (31.12.): die vordere Mitte unten (Scham, zwischen den Schenkeln) traegt im Ult-Rig je nach
# Seite thighR ODER thighL; beim Sprinten reisst sie mittig auseinander und haengt als heller eckiger Keil
# zwischen den Schenkeln. Sie gehoert zum Becken: Gewichte dort weich auf hips/spine umstellen.
fb=ss((.065-np.abs(Q[:,0]))/.02)*ss((.02-Q[:,1])/.03)*ss((Q[:,1]+.20)/.03)*ss((.88-Q[:,2])/.04)*ss((-NU[vi,2]-.15)/.25)  # nur Unterseite (Normale abwaerts), nicht Frontschenkel
print('UR Schritt-Bruecke: Punkte mit Faktor>0',int((fb>0).sum()),'voll',int((fb>=.99).sum()),'z-Bereich %.2f-%.2f'%(Q[fb>0,2].min(),Q[fb>0,2].max()) if (fb>0).any() else '-')
GW=[]
for k,j in enumerate(vi):
    w={gi[gu[g]]:float(WU[j,g]) for g in np.nonzero(WU[j]>1e-4)[0]}
    if fb[k]>0:
        pel={gi[g]:float(WU[j,gu.index(g)]) for g in ('hips','spine','chest') if g in gu}
        sp=sum(pel.values())
        pel={g_:(x/sp if sp>.05 else (.55 if gu[g_]=='hips' else .45 if gu[g_]=='spine' else 0.0)) for g_,x in pel.items()}
        if sp<=.05: pel={gi['hips']:.55,gi['spine']:.45}
        w={g_:(1-fb[k])*w.get(g_,0)+fb[k]*pel.get(g_,0) for g_ in set(w)|set(pel)}
    f_=ft[k]
    if f_>0:
        co,i,dd=KO.find(Q[k]); wf_={g_:x for g_,x in obi_v[i][dl].items()}
        w={g_:(1-f_)*w.get(g_,0)+f_*wf_.get(g_,0) for g_ in set(w)|set(wf_)}
    top=sorted(w.items(),key=lambda x:-x[1])[:4]; sm=sum(x for _,x in top)
    GW.append({g_:x/sm for g_,x in top if x>1e-4})
if BAND_W:
    # am Strumpfband die Gewichte des Strumpfs (naechster Punkt der alten Beinflaeche), damit die Haut darunter beim Laufen im Strumpf bleibt
    for s_,si in (('R',0),('L',1)):
        bvs=[v for v in bm.verts if any(f[ll]==K['bein'+s_] for f in v.link_faces) and abs(float(schnitt_abst(np.array(v.co[:])[None],s_)[0]))<.04]
        KB=kd_aus(bvs); m_=np.nonzero(sQ==si)[0]; da_=-schnitt_abst(Q[m_],s_); fbw=ss((.06-da_)/.06)
        for k,f_ in zip(m_,fbw):
            if f_<=0: continue
            co,i,dd=KB.find(Q[k]); wb_={g_:x for g_,x in bvs[i][dl].items()}; w=GW[k]
            w={g_:(1-f_)*w.get(g_,0)+f_*wb_.get(g_,0) for g_ in set(w)|set(wb_)}
            top=sorted(w.items(),key=lambda x:-x[1])[:4]; sm=sum(x for _,x in top); GW[k]={g_:x/sm for g_,x in top if x>1e-4}
        print('UR Strumpfband-Gewichte',s_,'Punkte',int((fbw>0).sum()))
    # danach raeumlich glaetten (Band bis 8 cm darueber), sonst knittert die Haut beim Anheben des Schenkels
    daB=np.where(sQ==0,-schnitt_abst(Q,'R'),-schnitt_abst(Q,'L')); wB=ss((.08-daB)/.03)*ss((daB+.01)/.01); rB=np.nonzero(wB>0)[0]
    gl_=sorted({g_ for w in GW for g_ in w}); gix={g_:i for i,g_ in enumerate(gl_)}; WM=np.zeros((len(GW),len(gl_)))
    for k,w in enumerate(GW):
        for g_,x in w.items(): WM[k,gix[g_]]=x
    for _ in range(15):
        G=np.array([WM[nb[k]].mean(0) for k in rB]); WM[rB]+=(G-WM[rB])*(wB[rB]*.6)[:,None]
    for k in rB:
        top=np.argsort(-WM[k])[:4]; sm=WM[k,top].sum(); GW[k]={gl_[j]:float(WM[k,j]/sm) for j in top if WM[k,j]>1e-4}
    print('UR Band-Gewichte geglaettet: Punkte',len(rB))
if SCHRITT_GL>0:
    # Gewichte im Schritt und in der unteren Pospalte raeumlich glaetten (sonst knittert die Haut zwischen den Schenkeln)
    wS2=ss((.07-np.abs(Q[:,0]))/.03)*ss((.90-Q[:,2])/.05)*ss((Q[:,1]-(-.08))/.04); rS=np.nonzero(wS2>0)[0]
    gl_=sorted({g_ for w in GW for g_ in w}); gix={g_:i for i,g_ in enumerate(gl_)}; WM=np.zeros((len(GW),len(gl_)))
    for k,w in enumerate(GW):
        for g_,x in w.items(): WM[k,gix[g_]]=x
    for _ in range(25):
        G=np.array([WM[nb[k]].mean(0) for k in rS]); WM[rS]+=(G-WM[rS])*(wS2[rS]*.6)[:,None]
    for k in rS:
        top=np.argsort(-WM[k])[:4]; sm=WM[k,top].sum(); GW[k]={gl_[j]:float(WM[k,j]/sm) for j in top if WM[k,j]>1e-4}
    print('UR Schritt-Gewichte geglaettet: Punkte',len(rS))
print('UR Gewichte: Uebergang Obi',int((ft>0).sum()),'Punkte; Einfluesse max',max(len(w) for w in GW))

# ---------------------------------------------------------------- 8. Farbe: genau die Vertexfarbe "Farbe" des Ult-Koerpers (Hautschattierung wie im zweiten Skin, Material
# Haut_Ult wie dort). Keine Angleichung an die Textur: keine eingebackenen Schatten, keine Flecken; die Farbe laeuft ueber Bund und Strumpfband
# ohne Kante weiter, weil sie dort dieselbe ist wie am Ult-Koerper.
FARBE=np.clip(FU[vi],0,1)
print('UR Farbe: wie UltKoerper (Farbe unveraendert), Albedo median',np.round(np.median(HB*FARBE,0),3).tolist(),'min',np.round((HB*FARBE).min(0),3).tolist(),'Ult-Koerper gesamt median',np.round(np.median(HB*FU,0),3).tolist())
# ---------------------------------------------------------------- 9. Materialien, Farbattribut, neue Haut einsetzen
mh=bpy.data.materials['Haut_Ult']
if mh.name not in [m.name for m in me.materials if m]: me.materials.append(mh)
MI_H=[m.name for m in me.materials].index(mh.name)
rf=fcol[(lab==K['rock'])&~boden&rot]; ROT=lin(np.median(rf,0))*.95
mr=bpy.data.materials.get('Rock_Innen') or bpy.data.materials.new('Rock_Innen'); mr.use_nodes=True
br=[nd for nd in mr.node_tree.nodes if nd.type=='BSDF_PRINCIPLED'][0]; br.inputs['Base Color'].default_value=(*ROT,1.0); br.inputs['Roughness'].default_value=.65
for k_ in ('Specular IOR Level','Specular'):
    if k_ in br.inputs: br.inputs[k_].default_value=.35; break
mr.use_backface_culling=True
if mr.name not in [m.name for m in me.materials if m]: me.materials.append(mr)
MI_R=[m.name for m in me.materials].index(mr.name)
print('UR Rock_Innen Grundfarbe linear',np.round(ROT,3).tolist())
cl=bm.verts.layers.float_color.new('Farbe')
for v in bm.verts: v[cl]=(1.0,1.0,1.0,1.0)
la_=bm.verts.layers.int.get('alt')
uvU=mu.uv_layers[0].data if len(mu.uv_layers) else None
nv=[]
for k in range(len(vi)):
    v=bm.verts.new(Q[k]); nv.append(v); v[cl]=(*FARBE[k],1.0)
    for g_,x in GW[k].items(): v[dl][g_]=x
    if la_: v[la_]=-1
n_f=0
for i in FL:
    p=mu.polygons[i]
    try: f=bm.faces.new([nv[neu_i[int(j)]] for j in p.vertices])
    except ValueError: continue
    f.material_index=MI_H; f.smooth=True; f[ll]=LAB_UL; n_f+=1
    if uvU:
        for l_,li_ in zip(f.loops,p.loop_indices): l_[uvl].uv=uvU[li_].uv
print('UR neue Haut: Punkte',len(nv),'Flaechen',n_f)

# ---------------------------------------------------------------- 9b. Rockflaechen mit aufgemalter Haut (aus dem Bild-zu-3D-Modell: dort waren die Beine
# hinter dem Rock in die Rocktextur gemalt). Seit der Klumpen weg ist, sieht man sie als orange Fetzen am Po und im Schritt: sie werden roter Stoff
# (Material Rock_Stoff = Rock_Innen ohne Backface Culling, beide Seiten sichtbar).
ms=bpy.data.materials.get('Rock_Stoff') or mr.copy(); ms.name='Rock_Stoff'; ms.use_backface_culling=False
if ms.name not in [m.name for m in me.materials if m]: me.materials.append(ms)
MI_S=[m.name for m in me.materials].index(ms.name)
n_s=0
for f in bm.faces:
    if f[ll]!=K['rock']: continue
    c=f.calc_center_median()
    if c.z<.84 or c.z>1.06: continue
    u_=sum((l[uvl].uv for l in f.loops),Vector((0,0)))/len(f.loops)
    q=CI[min(h_-1,max(0,int(u_.y*h_))),min(w_-1,max(0,int(u_.x*w_)))]
    hautf=(q[0]>.55) and (q[0]-q[2]>.12) and (q[1]>.35) and (min(q)<=.72)
    if hautf: f.material_index=MI_S; n_s+=1
print('UR Rock mit aufgemalter Haut -> roter Stoff:',n_s)

# ---------------------------------------------------------------- 10. Rock-Innenseite: umgedrehte Kopie der Rockflaechen, INNEN nach innen
bm.normal_update()
rf_=[f for f in bm.faces if f[ll]==K['rock']]
rv=sorted({v for f in rf_ for v in f.verts},key=lambda v:v.index)
offen=[e for e in {e for f in rf_ for e in f.edges} if len(e.link_faces)==1]
kopie={}
for v in rv:
    w=bm.verts.new(v.co-v.normal*INNEN); kopie[v]=w
    for g_,x in v[dl].items(): w[dl][g_]=x
    z=v.co.z; g=.82+.18*float(ss((1.06-z)/.16)); w[cl]=(g,g,g,1.0)
    if la_: w[la_]=-1
n_i=0
for f in rf_:
    try: g=bm.faces.new([kopie[v] for v in reversed(f.verts)])
    except ValueError: continue
    g.material_index=MI_R; g.smooth=f.smooth; g[ll]=LAB_RI; n_i+=1
    for l_,l0 in zip(g.loops,reversed(f.loops)): l_[uvl].uv=l0[uvl].uv
n_b=0
for e in offen:
    a_,b_=e.verts; f0=e.link_faces[0]
    # Reihenfolge wie in der Aussenflaeche, damit die Randflaeche nach aussen (unten) zeigt
    lp=[l for l in f0.loops if l.edge==e][0]
    a_,b_=(lp.vert,lp.link_loop_next.vert)
    try: g=bm.faces.new([b_,a_,kopie[a_],kopie[b_]])
    except ValueError: continue
    g.material_index=MI_R; g.smooth=True; g[ll]=LAB_RI; n_b+=1
print('UR Rock innen: Flaechen',n_i,'Rand',n_b,'(offene Kanten',len(offen),')')

bm.to_mesh(me); bm.free(); me.update()
me.color_attributes.active_color=me.color_attributes['Farbe']
try: me.color_attributes.render_color_index=me.color_attributes.active_color_index
except Exception: pass
# Kontrolle: Einfluesse je Punkt, Materialien
cnt=np.array([len([e for e in v.groups if e.weight>0]) for v in me.vertices])
print('UR Netz Flamme: Punkte',len(me.vertices),'Flaechen',len(me.polygons),'Materialien',[m.name[:14] for m in me.materials],'Einfluesse max',int(cnt.max()),'Punkte >4:',int((cnt>4).sum()))
bpy.ops.wm.save_as_mainfile(filepath=WORK+'flamme_unterrock.blend',compress=True); print('UR gespeichert')
