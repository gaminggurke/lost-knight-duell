# Schritt 5 (Frostschuetzin, nach flamme_anim.py): Animationen. Geruest wie daemon_anim.py (Beine per IK zu Knoechelzielen, Arme als Richtungen im Brustraum),
# neu: Bogen-Rahmen (die linke Faust haelt den Bogen), Zugfaust rechts, Zwei-Knochen-IK beim Spannen (Anker unter dem Kinn wie bogen.gd),
# Sehne (Knochen "sehne") und Pfeil (Knochen "pfeil") folgen der Zughand, Wurfarme biegen sich, Stoff-Steuerknochen wing<S>1/2 wie bei der Daemonin.
# Aufruf: blender -b -Y --python frost_anim.py -- <work/frost> [nur,diese,animationen|-]
# Frost: Ruhe-Verdrehung von Becken/Brust am Netz gemessen (nicht aus den Gelenkpunkten), Becken in den Animationen ueber den Ursprung wie bei der
# Flammenschuetzin (Ruhelage steht 9,5 cm weiter vorn), Kniebezug aus der Fussrichtung, Rockmitte (0,-0.10).
import bpy, math, sys, os, json
from mathutils import Matrix, Vector, Quaternion
ARG=sys.argv[sys.argv.index('--')+1:]; W=ARG[0].rstrip('/')+'/'; NUR=set(ARG[1].split(',')) if len(ARG)>1 and ARG[1] not in ('-','') else None
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from frost_masse import J as J_
bpy.ops.wm.open_mainfile(filepath=W+'frost_bogen.blend')
sc=bpy.context.scene; sc.render.fps=120; ao=bpy.data.objects['Skelett']; BJ=json.load(open(W+'bogen.json'))
rad=math.radians; BN=ao.data.bones; FEHL=[]
RB={b.name:b.matrix_local.to_3x3() for b in BN}; HD={b.name:b.head_local.copy() for b in BN}; TL={b.name:b.tail_local.copy() for b in BN}
PA={b.name:(b.parent.name if b.parent else None) for b in BN}; order=[b.name for b in BN]
for pb in ao.pose.bones: pb.rotation_mode='QUATERNION'
J=dict(pel=HD['hips'].copy())
for s in 'RL': J.update({'sh'+s:HD['upperarm'+s].copy(),'el'+s:HD['forearm'+s].copy(),'wr'+s:HD['hand'+s].copy(),'hip'+s:HD['thigh'+s].copy(),'knee'+s:HD['shin'+s].copy(),'ank'+s:HD['foot'+s].copy()})
def V(r,f,u,s=1): return Vector((-r*s,-f,u)) # s=1 rechts, -1 links (r = nach aussen, f = nach vorn, u = nach oben)
def frame(d,ref):
    y=d.normalized(); zz=(ref-y*ref.dot(y)).normalized(); x=y.cross(zz); return Matrix((x,y,zz)).transposed()
def eul(p,yaw,roll): # p = vor (nicken), yaw = nach links (+), roll = nach rechts kippen (+)
    return Matrix.Rotation(rad(yaw),3,'Z')@Matrix.Rotation(rad(p),3,'X')@Matrix.Rotation(rad(-roll),3,'Y')
def flex(u,f): return f-u.normalized()*f.dot(u.normalized())
def ss(k): k=max(0.,min(1.,k)); return k*k*(3-2*k)
def gier(v): return math.degrees(math.atan2(v.y,v.x))
def sl(a,b,w): return Matrix(a.to_quaternion().slerp(b.to_quaternion(),w).to_matrix()) if w>0 else a.copy()
# Ruhehaltung gerade stellen: Huefte und Schultern stehen im Modell gedreht (linke Seite weiter hinten)
HW_J=gier(J['hipL']-J['hipR']); SW_J=gier(J['shL']-J['shR'])
# am Netz gemessen (frost: Beckenkamm vorn 14-25, Taille 16-20, Brustspitzen 12, Schulterblaetter 12-16 Grad); die Gelenkpunkte allein ergeben 21/4 Grad
HW=15.0; SW=12.0
DY=-.045-J['pel'].y  # Becken in den Animationen ueber den Ursprung schieben (wie Flammenschuetzin)
C_h=Matrix.Rotation(rad(-HW),3,'Z'); C_c=Matrix.Rotation(rad(-SW),3,'Z'); C_sp=Matrix.Rotation(rad(-(HW+SW)/2),3,'Z'); C_n=Matrix.Rotation(rad(-SW/2),3,'Z')
FUSS={s:-90-gier(TL['foot'+s]-HD['foot'+s]) for s in 'RL'}
FWD={s:Vector(((TL['foot'+s]-HD['foot'+s]).x,(TL['foot'+s]-HD['foot'+s]).y,0)).normalized() for s in 'RL'}  # Knie zeigen in Ruhe etwa wie die Fuesse
ANK={s:J['ank'+s].z for s in 'RL'}
print('RUHE Huefte',round(HW,1),'(Gelenke',round(HW_J,1),') Schultern',round(SW,1),'(Gelenke',round(SW_J,1),') Fuesse',{k:round(v,1) for k,v in FUSS.items()},'Knie-Bezug',{k:[round(c,2) for c in v] for k,v in FWD.items()},'DY',round(DY,3))
REST={}; L1={}; L2={}
for s in 'RL':
    u=J['el'+s]-J['sh'+s]; f=J['wr'+s]-J['el'+s]; p=flex(u,f); REST['ua'+s]=frame(u,p); REST['fa'+s]=frame(f,p); L1[s]=u.length; L2[s]=f.length
    REST['th'+s]=frame(J['knee'+s]-J['hip'+s],FWD[s]); REST['sh'+s]=frame(J['ank'+s]-J['knee'+s],FWD[s])
LT={s:(J['knee'+s]-J['hip'+s]).length for s in 'RL'}; LS={s:(J['ank'+s]-J['knee'+s]).length for s in 'RL'}
# Bogen: Achse EU (oben), Ruecken EB (weg von der Sehne), Griff GR in der linken Faust
EU=Vector(BJ['achse']).normalized(); EB=Vector(BJ['ruecken']).normalized(); ES=EU.cross(EB); GR=Vector(BJ['griff']); STAND=abs(BJ['sehne_b'])
REST['bow']=frame(EU,-EB)
# Zugfaust (ZugR = gespiegelte linke Faust, wie flamme_rig.py): Loch-Achse AXR, Zugpunkt ZP, Knoechelrichtung KD
WR_,WL_=Vector(J_['wrR']),Vector(J_['wrL']); HRd=(Vector(J_['haR'])-WR_).normalized(); HLd=(Vector(J_['haL'])-WL_).normalized()
m2=Matrix.Diagonal((-1,1,1)); r2=(m2@HLd).rotation_difference(HRd).to_matrix()
ZP=WR_+r2@(m2@(GR-WL_)); AXR=(r2@(m2@EU)).normalized(); KD=(TL['handR']-HD['handR']).normalized()
REST['zug']=frame(AXR,KD)
REST['pfeil']=frame(TL['pfeil']-HD['pfeil'],Vector((1,0,0)))
FR={s:(J['wr'+s]-J['el'+s]).normalized() for s in 'RL'}
REICH=L1['L']+L2['L']; GRW=(GR-HD['handL']).length
print('ARME',{s:(round(L1[s],3),round(L2[s],3)) for s in 'RL'},'Griff-Handgelenk',round(GRW,3),'Zugpunkt',[round(c,3) for c in ZP])
# Rockketten: Winkel ab vorn (-Y) zur linken Seite (+X)
RC=[]
for k in range(40):
    n=f'rock{k}_0'
    if n in HD: d=HD[n]-Vector((0,-.10,HD[n].z)); RC.append((k,math.atan2(d.x,-d.y)))
RJ={k:[j for j in range(10) if f'rock{k}_{j}' in HD] for k,_ in RC}
# Stoff: wing<S>1 folgt dem Oberarm (Groesse = wie weit offen), wing<S>2 zeigt die Richtung vom Arm zum Saum (wie umhang.gd liest)
def auf(P): k=max(0,min(1,(P['wgr']-1.12)/.43)); return k*k*(3-2*k)
W2R=frame(Vector((0,0,-1)),Vector((0,1,0))).transposed()
BASE=dict(hip=(0,0,0),hr=(0,0,0),sp=(0,0,0),ch=(0,0,0),hd=(0,0,0),
 uR=(.14,.02,-1),fR=(.30,.30,-1),uL=(.22,.06,-1),fL=(.70,.62,-.40),clR=0,clL=0,aR=(.095,-.03,0,0),aL=(.085,.06,0,0),fm=0,
 bogenL=0,bu=(0,0,1),bb=(0,1,0),
 ziel=0,aim=(40,0),reich=.96,anker=(0,0,0),k=0,ks=0,cant=-6,gv=(0,0,0),pf=0,pfs=1,
 skirt=1.0,wgr=1.0,tuch=(0,0,-1),schl=0,welle=(0,0))
def ik2(a,w,l1,l2,pol):
    D=w-a; l=D.length; mx=(l1+l2)*.998
    if l>mx: FEHL.append(l-mx); D=D*(mx/l); l=mx
    l=max(l,abs(l1-l2)+.01); dn=D.normalized(); pol=(pol-dn*pol.dot(dn)).normalized()
    ac=math.acos(max(-1,min(1,(l1*l1+l*l-l2*l2)/(2*l1*l)))); u=dn*math.cos(ac)+pol*math.sin(ac); el=a+u*l1; f=(a+D-el).normalized(); p=dn*math.sin(ac)-pol*math.cos(ac)
    return u,f,p
def halb_drall(Rf,Rh,ax):
    q=(Rf.transposed()@Rh).to_quaternion(); v=Vector((q.x,q.y,q.z)); pr=ax*v.dot(ax); tw=Quaternion((q.w,pr.x,pr.y,pr.z))
    if tw.magnitude<1e-6: return Rf
    tw.normalize(); return Rf@Quaternion().slerp(tw,.5).to_matrix()
def pose(P):
    R={}; H=eul(*P['hr']); R['root']=Matrix.Identity(3); R['hips']=H@C_h
    sp=H@eul(*P['sp']); R['spine']=sp@C_sp; ch=sp@eul(*P['ch']); R['chest']=ch@C_c
    hd=eul(*P['hd']); R['neck']=sl(ch,hd,.5)@C_n; R['head']=hd.copy()
    for s,sg in (('R',1),('L',-1)):
        R['clav'+s]=ch@Matrix.Rotation(rad(P['cl'+s])*sg,3,'Y')@C_c
        u=(ch@V(*P['u'+s],sg)).normalized(); f=(ch@V(*P['f'+s],sg)).normalized(); p=flex(u,f)
        dflt=ch@Vector((0,-1,0)); k=min(1,p.length/.35); dp=dflt-u*dflt.dot(u); p=(p.normalized()*k+dp*(1-k)) if p.length>1e-4 else dp
        R['upperarm'+s]=frame(u,p)@REST['ua'+s].transposed(); R['forearm'+s]=frame(f,p)@REST['fa'+s].transposed(); R['hand'+s]=R['forearm'+s].copy()
    if P['bogenL']>0:
        Rb=frame(ch@V(*P['bu'],-1),ch@V(*P['bb'],-1))@REST['bow'].transposed(); R['handL']=sl(R['handL'],Rb,P['bogenL']); R['forearmL']=sl(R['forearmL'],halb_drall(R['forearmL'],R['handL'],FR['L']),P['bogenL'])
    pel=J['pel']+Vector((-P['hip'][0],-P['hip'][1]+DY,P['hip'][2]))
    pos={'hips':pel}
    def fk(b): p_=PA[b]; pos[b]=pos[p_]+R[p_]@(HD[b]-HD[p_])
    for b in ('spine','chest','neck','head','clavR','clavL','upperarmR','upperarmL'): fk(b)
    ZI=None
    if P['ziel']>0:
        yaw,pit=P['aim']; A=Vector((math.sin(rad(yaw))*math.cos(rad(pit)),-math.cos(rad(yaw))*math.cos(rad(pit)),math.sin(rad(pit)))); up=Vector((0,0,1)); rz=A.cross(up).normalized(); upa=rz.cross(A).normalized()
        an=P['anker']; anker=pos['head']+A*(.07+an[0])+rz*(.05+an[1])-up*(.04-an[2])
        a=anker-pos['upperarmL']; ad=a.dot(A); reich=P['reich']*(.72+.28*max(0.,min(1.,P['k'])))*REICH+GRW; w_=ad*ad-a.length_squared+reich*reich
        auszug=max(.35,min(.85,-ad+math.sqrt(max(w_,0)))); gv=P['gv']; G=anker+A*auszug+A*gv[0]+rz*gv[1]+upa*gv[2]
        bu=Matrix.Rotation(rad(P['cant']),3,A)@upa; Rb=frame(bu,-A)@REST['bow'].transposed(); Rz_=frame(bu,A)@REST['zug'].transposed()
        Sh=G-A*(STAND+(auszug-STAND)*P['k']); Ss=G-A*(STAND+(auszug-STAND)*P['ks'])
        wL=G-Rb@(GR-HD['handL']); wR=Sh-Rz_@(ZP-HD['handR'])
        polL=(-up*.35-rz*.20+A*.2).normalized(); polR=(-A*.5+rz*.15+up*.08).normalized()
        for s,wt,pol,Rh in (('L',wL,polL,Rb),('R',wR,polR,Rz_)):
            u,f,p=ik2(pos['upperarm'+s],wt,L1[s],L2[s],pol); Ru=frame(u,p)@REST['ua'+s].transposed(); Rf=frame(f,p)@REST['fa'+s].transposed(); Rf=halb_drall(Rf,Rh,FR[s])
            for n_,M in (('upperarm',Ru),('forearm',Rf),('hand',Rh)): R[n_+s]=sl(R[n_+s],M,P['ziel'])
        ZI=dict(A=A,rz=rz,bu=bu,G=G,Ss=Ss,Sh=Sh)
    for b in ('forearmR','forearmL','handR','handL'): fk(b)
    # Bogen mit Wurfarmen (biegen sich beim Spannen zur Sehne)
    R['bogen']=R['handL'].copy(); fl=max(0.,min(1.2,P['ks']))*P['ziel']; t1,t2=rad(3.0*fl),rad(5.0*fl)
    R['bogen_o1']=R['handL']@Matrix.Rotation(-t1,3,ES); R['bogen_o2']=R['handL']@Matrix.Rotation(-(t1+t2),3,ES)
    R['bogen_u1']=R['handL']@Matrix.Rotation(t1,3,ES); R['bogen_u2']=R['handL']@Matrix.Rotation(t1+t2,3,ES)
    R['sehne']=R['bogen'].copy(); fk('bogen'); fk('sehne'); R['pfeil']=R['handR'].copy(); fk('pfeil')
    LOC={}
    if ZI:
        LOC['sehne']=pos['sehne'].lerp(ZI['Ss'],P['ziel'])
        if P['pf']>0:
            nock=ZI['Sh']+ZI['bu']*.035; Rp=frame(ZI['A'],ZI['rz'])@REST['pfeil'].transposed(); R['pfeil']=sl(R['handR'],Rp,P['pf']); LOC['pfeil']=pos['pfeil'].lerp(nock,P['pf'])
    # Beine: Knoechelziele (fm=1: drehen mit der Huefte, fuer Drehungen und Salto)
    for s,sg in (('R',1),('L',-1)):
        hj=pel+R['hips']@(J['hip'+s]-J['pel']); ax,af,az,pit=P['a'+s]; an=Vector((-ax*sg,-af,ANK[s]+az))
        if P['fm']>0: an=an.lerp(pel+H@(an-(J['pel']+Vector((0,DY,0)))),P['fm'])
        D=an-hj; l=D.length; mx=(LT[s]+LS[s])*.998
        if l>mx: D*=mx/l; l=mx
        a=math.acos(max(-1,min(1,(LT[s]**2+l*l-LS[s]**2)/(2*LT[s]*l)))); dn=D.normalized(); fw=H@Vector((-.10*sg,-1,0)); fw=(fw-dn*fw.dot(dn)).normalized()
        td=dn*math.cos(a)+fw*math.sin(a); kn=hj+td*LT[s]; sd=(hj+D)-kn; ref=lambda q:(fw-q.normalized()*fw.dot(q.normalized()))
        R['thigh'+s]=frame(td,ref(td))@REST['th'+s].transposed(); R['shin'+s]=frame(sd,ref(sd))@REST['sh'+s].transposed()
        Ff=eul(pit,-6*sg,0)@Matrix.Rotation(rad(FUSS[s]),3,'Z'); R['foot'+s]=sl(Ff,H@Ff,P['fm']) if P['fm']>0 else Ff
    # Stoff-Steuerknochen
    for s,sg in (('R',1),('L',-1)):
        d=(ch@V(*P['tuch'],sg)).normalized(); R['wing%s1'%s]=R['upperarm'+s].copy(); R['wing%s2'%s]=frame(d,ch@Vector((0,1,.25)))@W2R
    # Rock folgt den Oberschenkeln teilweise (wie Daemonin)
    qh=R['hips'].to_quaternion()
    for k,phi in RC:
        side=math.sin(phi); wl=.5+.5*max(-1,min(1,side*1.6)); amt=(.62 if math.cos(phi)>.3 else .42)*P['skirt']; q=[]
        for s in 'RL':
            cur=R['thigh'+s]@(J['knee'+s]-J['hip'+s]).normalized(); hd2=Vector((cur.x*.4,cur.y,cur.z)).normalized(); q.append(Vector((0,0,-1)).rotation_difference(hd2))
        dq=q[0].slerp(q[1],wl); fwd=dq@Vector((0,0,-1)); front=math.cos(phi); a_=amt if (-fwd.y)*front>0 else amt*.25
        zu=.35 if front>.3 else 1.0; g0=(Quaternion().slerp(dq,a_)@qh).to_matrix()
        for j in RJ[k]: R[f'rock{k}_{j}']=Matrix.Rotation(rad(P['schl']*zu*(1+.10*j)+P['welle'][0]*zu*math.sin(P['welle'][1]-j*.8)*min(1,.3+j*.2)),3,'X')@g0
    return R,pel,pos,LOC
ANIM={}
def bake(name,n,fn,loop):
    act=bpy.data.actions.new(name); ao.animation_data_create(); ao.animation_data.action=act; prev={}
    for fr in range(n+1):
        t=fr/n; P=fn(t); R,pel,pos,LOC=pose(P)
        for b in order:
            if b=='root' or b not in R: continue
            q=PA[b]
            while q and q not in R: q=PA[q]
            Rl=R[q].transposed()@R[b]; B=RB[b]; bq=(B.transposed()@Rl@B).to_quaternion()
            if b in prev and prev[b].dot(bq)<0: bq.negate()
            prev[b]=bq.copy(); pb=ao.pose.bones[b]; pb.rotation_quaternion=bq; pb.keyframe_insert('rotation_quaternion',frame=fr)
            if b in ('wingR1','wingL1'): g_=1+.30*auf(P); pb.scale=(g_,g_,g_); pb.keyframe_insert('scale',frame=fr)
            if b=='hips': pb.location=B.transposed()@(pel-HD['hips']); pb.keyframe_insert('location',frame=fr)
            if b in ('sehne','pfeil'):
                X=LOC.get(b,pos[b]); pb.location=B.transposed()@(R[q].transposed()@(X-pos[b])) if b in LOC else Vector(); pb.keyframe_insert('location',frame=fr)
            if b=='pfeil': g_=max(.001,P['pfs']); pb.scale=(g_,g_,g_); pb.keyframe_insert('scale',frame=fr)
    tr=ao.animation_data.nla_tracks.new(); tr.name=name; st=tr.strips.new(name,0,act); st.name=name; ao.animation_data.action=None; tr.mute=True
    for pb in ao.pose.bones: pb.matrix_basis=Matrix()
    ANIM[name]=dict(sekunden=round(n/sc.render.fps,3),bilder=n,schleife=bool(loop)); return tr
import time
T0=time.time()
def neu(name,sek,fn,loop=0):
    if NUR is None or name in NUR: bake(name,round(sek*sc.render.fps),fn,loop); print('GEBACKEN',name,sek,'s',round(time.time()-T0,1))
S=lambda t,ph=0: math.sin(2*math.pi*(t+ph))
def mix(a,b,k):
    out={}
    for key in a:
        x,y=a[key],b[key]; out[key]=tuple(p+(q-p)*k for p,q in zip(x,y)) if isinstance(x,tuple) else x+(y-x)*k
    return out
def mk(base=BASE,**k): d=dict(base); d.update(k); return d
def keyed(keys):
    ts=[k[0] for k in keys]
    def f(t):
        for i in range(len(ts)-1):
            if t<=ts[i+1]:
                k=(t-ts[i])/max(1e-9,ts[i+1]-ts[i]); m=keys[i+1][2] if len(keys[i+1])>2 else 's'
                k={'s':k*k*(3-2*k),'in':k**1.8,'lin':k,'out':1-(1-k)**2.2}[m]; return mix(keys[i][1],keys[i+1][1],k)
        return keys[-1][1]
    return f
def zeit(keys,sek): f=keyed(keys); return lambda t: f(t*sek)
def gait(t,st,xf,xb,lift,toe,heel):
    t%=1
    if t<st:
        k=t/st; f=xf+(xb-xf)*k; pit=0; az=0
        if k<.18: pit=-heel*(1-k/.18)
        if k>.62: j=(k-.62)/.38; pit=toe*j*j; az=.075*j*j*toe/40
        return f,az,pit
    k=(t-st)/(1-st); e=k*k*(3-2*k); f=xb+(xf-xb)*e; az0=.075*toe/40*(1-k)**2; az=az0+lift*math.sin(math.pi*min(1,k*1.05))**1.2; pit=toe*(1-k)**1.5+(-heel)*max(0,(k-.6)/.4); return f,az,pit
def schlag(t,ph=0):
    t=(t+ph)%1; return math.cos(math.pi*t/.42) if t<.42 else -math.cos(math.pi*(t-.42)/.58)
def air_legs(t): return dict(aR=(.07,-.10+.03*S(t),.20,34),aL=(.06,-.30+.04*S(t,.3),.15,52))
# ---------------------------------------------------------------- Grundhaltungen
def idle(t):
    b=S(t); return mk(hip=(.010,0,-.022+.005*b),hr=(1,3,1),sp=(-1+.8*b,1,-1),ch=(-1+.8*b,1,0),hd=(1-.8*S(t,-.1),0,1),
      uR=(.14,.02+.01*b,-1),fR=(.28,.30,-1),uL=(.22,.06+.01*b,-1),fL=(.70,.62,-.40),clR=.6*b,clL=.6*b,welle=(1.5,2*math.pi*t))
I=idle(0)
# Zielhaltung: Blick 40 Grad nach links (das Spiel dreht das Modell beim Zielen um 40 Grad nach rechts), Schultern zur Schussrichtung
def zh(nick=0,k=0,**x):
    lean=-.25*nick
    return mk(hip=(.0,.0,-.04),hr=(0,-14,0),sp=(lean*.4,-12,0),ch=(lean*.6,-20,2),hd=(-nick*.85,36,-6),aR=(.13,-.02,0,0),aL=(.12,.04,0,0),
      ziel=1,aim=(40,nick),k=k,ks=k,pf=1,clR=4*k,clL=2,skirt=.9,**x)
def bogen_idle(t):
    b=S(t); return mk(zh(-38,0),hip=(.008,0,-.03+.005*b),hr=(1,2,1),sp=(-1+.8*b,-4,-1),ch=(-1+.8*b,-10,0),hd=(4-.8*S(t,-.1),6,1),
      aR=(.10,-.03,0,0),aL=(.09,.06,0,0),aim=(30,-32),reich=1.0,anker=(.03,.05,-.20),cant=16,clR=.6*b,clL=.6*b,welle=(1.5,2*math.pi*t))
def walk(t):
    fR,zR,pR=gait(t,.6,.33,-.35,.07,38,14); fL,zL,pL=gait(t+.5,.6,.33,-.35,.07,38,14); c=math.cos(2*math.pi*(t-.06)); d=math.cos(4*math.pi*(t-.06))
    return mk(hip=(.015*S(t,-.05),0,-.045-.016*d),hr=(3,8*c,2*S(t,-.05)),sp=(0,-7*c,-1.5*S(t,-.05)),ch=(0,-7*c,0),hd=(2,0,0),aR=(.055,fR,zR,pR),aL=(.055,fL,zL,pL),
      uR=(.16,-.10-.30*c,-1),fR=(.24,.22-.32*c,-1),uL=(.24,.05+.14*c,-1),fL=(.70,.62+.12*c,-.42),schl=5,welle=(4,2*math.pi*t),tuch=(0,-.08-.04*d,-1))
def run(t):
    fR,zR,pR=gait(t,.36,.34,-.44,.26,58,6); fL,zL,pL=gait(t+.5,.36,.34,-.44,.26,58,6); c=math.cos(2*math.pi*(t-.02)); d=math.cos(4*math.pi*(t-.16))
    return mk(hip=(.01*S(t),.02,-.075-.028*d),hr=(11,11*c,1.5*S(t)),sp=(3,-11*c,0),ch=(2,-9*c,0),hd=(5,0,0),aR=(.045,fR,zR,pR),aL=(.045,fL,zL,pL),
      uR=(.34,-.42-.42*c,-1),fR=(.40,.35-.45*c,-.8),uL=(.36,.10+.30*c,-1),fL=(.62,.80+.10*c,-.25),skirt=.9,schl=20,welle=(9,4*math.pi*t),tuch=(.05,-.45-.08*d,-1))
def air(t):
    b=S(t); return mk(hip=(0,0,0),hr=(5,4,0),sp=(-2,0,0),ch=(-3,0,0),hd=(4,0,0),aR=(.07,.20,.26,18),aL=(.07,-.20,.10,42),
      uR=(.75,-.15,-.6),fR=(.7,.3,-.45),uL=(.7,.15,-.55),fL=(.75,.55,-.05),skirt=.8,wgr=1.20,schl=12,welle=(8,2*math.pi*t),tuch=(.25,-.2,-1+.1*b))
# Fliegen: Arme weit ausgebreitet, die Aermel sind die Fluegel (Schlag mit den Armen), Bogen in der linken Faust nach vorn
def fluegelarm(phi,vor,knick):
    c,s_=math.cos(rad(phi)),math.sin(rad(phi)); return (c,vor,s_),(math.cos(rad(phi-knick)),vor+.08,math.sin(rad(phi-knick)))
def fly(t):
    s=schlag(t); s2=schlag(t,-.10); uR,fR=fluegelarm(8+30*s,.05,12*s2); uL,fL=fluegelarm(8+30*s,.05,12*s2)
    return mk(hip=(0,0,.02-.035*s),hr=(16-2*s,0,0),sp=(-4+2*s,0,0),ch=(-6+2*s,0,0),hd=(-8,0,0),uR=uR,fR=fR,uL=uL,fL=fL,bogenL=.85,bu=(.05,1,.12),bb=(0,0,-1),
      clR=6*s,clL=6*s,pfs=0,wgr=1.55,skirt=.5,schl=34-5*s,welle=(9,2*math.pi*t),tuch=(.10,-.55+.30*s,-.75),**air_legs(t))
def glide(t):
    b=S(t); uR,fR=fluegelarm(-8+2*b,-.10,4); uL,fL=fluegelarm(-8+2*b,-.10,4)
    return mk(hip=(0,0,.01*b),hr=(20,2*S(t,.2),0),sp=(-4,0,0),ch=(-7,0,0),hd=(-10,0,0),uR=uR,fR=fR,uL=uL,fL=fL,bogenL=.85,bu=(.05,1,.12),bb=(0,0,-1),
      pfs=0,wgr=1.45,skirt=.5,schl=44+2*b,welle=(8,4*math.pi*t),tuch=(.08,-.80,-.55+.04*b),**air_legs(t))
def flug_spannen(t):
    k=ss(t/1.0); b=S(t*.6)
    return mk(zh(0,k),hip=(0,0,.02),hr=(8,-12,0),sp=(-2,-12,0),ch=(-3,-20,2),hd=(-2,36,-6),wgr=1.25,skirt=.5,schl=30,welle=(9,2*math.pi*t),tuch=(.15,-.35+.15*b,-.8),**air_legs(t))
# ---------------------------------------------------------------- Spannen, Schuss, Nachlegen, X
NICK={'oben':32,'mitte':0,'unten':-30}
def spannen(nick): return lambda t: zh(nick,ss(t))
def schuss(t):
    s=t*.45; Z=zh(0,1)
    ks=1-ss(s/.022) if s<.022 else -.10*math.exp(-(s-.022)/.05)*math.cos(2*math.pi*(s-.022)/.045)
    kh=1+.16*ss(s/.07)-.10*ss((s-.18)/.27); gv=(.03*math.sin(math.pi*min(1,s/.16)),0,-.035*math.sin(math.pi*min(1,s/.22)))
    return mk(Z,k=kh,ks=ks,gv=gv,cant=-6-7*math.sin(math.pi*min(1,s/.25)),pfs=1 if s<.004 else 0,anker=(0,.03*ss(s/.08),.0),hd=(1,36,-6+2*ss(s/.2)))
NL0=schuss(1.0)
def nachlegen(t):
    s=t*.25; k=ss(s/.25); Z=zh(0,0)
    return mk(mix(NL0,Z,k),pfs=max(.02,ss((s-.04)/.16)),pf=1)
def x_spannen(t):
    s=t*.8; Z=zh(0,0); hoch=ss(s/.18)*(1-ss((s-.62)/.18))
    return mk(Z,aim=(40,14*hoch),hd=(-12*hoch,36-8*hoch,-6-6*hoch),cant=-6-10*hoch,anker=(-.02*hoch,0,.03*hoch),ch=(-3*hoch,-20,2),k=0,ks=0)
# ---------------------------------------------------------------- Dashes (0,2 s Weg im Spiel, hier mit Ausklang)
DZ=[(0,I),
 (.05,mk(I,hip=(0,-.04,-.20),hr=(18,0,0),sp=(10,0,0),ch=(8,0,0),hd=(-14,0,0),aR=(.12,.10,.06,10),aL=(.10,-.26,0,-10),uR=(.70,.30,-.60),fR=(.75,.35,-.30),uL=(.70,.30,-.55),fL=(.80,.45,-.20),tuch=(.20,.70,-.5),skirt=.6),'out'),
 (.20,mk(I,hip=(0,-.06,-.30),hr=(24,0,0),sp=(12,0,0),ch=(10,0,0),hd=(-18,0,0),aR=(.14,.18,.04,16),aL=(.11,-.40,0,-16),uR=(.75,.35,-.50),fR=(.80,.40,-.20),uL=(.75,.35,-.45),fL=(.82,.50,-.10),tuch=(.25,.85,-.4),skirt=.5),'lin'),
 (.35,I)]
def dreh(sg):
    return [(0,I),(.04,mk(I,hip=(0,0,-.06),hr=(0,0,6*sg),aR=(.08,0,0,0),aL=(.08,0,0,0)),'out'),
     (.12,mk(I,hip=(0,0,.06),hr=(0,140*sg,10*sg),sp=(0,0,0),uR=(.20,.45,-.80),fR=(-.10,.80,.30),uL=(.25,.50,-.75),fL=(-.05,.85,.30),aR=(.05,0,.10,30),aL=(.05,0,.14,30),fm=1,tuch=(.8,0,-.4),skirt=1.3,schl=20),'lin'),
     (.22,mk(I,hip=(0,0,.05),hr=(0,290*sg,6*sg),uR=(.20,.45,-.80),fR=(-.10,.80,.30),uL=(.25,.50,-.75),fL=(-.05,.85,.30),aR=(.05,0,.08,24),aL=(.05,0,.10,24),fm=1,tuch=(.8,0,-.4),skirt=1.3,schl=20),'lin'),
     (.29,mk(I,hip=(0,0,-.05),hr=(0,360*sg,0),fm=1,aR=(.10,0,0,0),aL=(.09,0,0,0)),'out'),(.36,mk(I,hr=(0,360*sg,0),fm=1),'s')]
def lauf_drall(keys,sek):
    f=keyed(keys)
    def g(t):
        P=f(t*sek); y=P['hr'][1]
        if abs(y)>=359.9: P=dict(P,hr=(P['hr'][0],0,P['hr'][2]),fm=0)
        return P
    return g
DV=[(0,I),
 (.06,mk(I,hip=(0,.02,-.12),hr=(14,0,0),sp=(6,0,0),ch=(4,0,0),hd=(-8,0,0),aR=(.08,-.04,0,0),aL=(.08,.16,0,0),uR=(.30,-.40,-.85),uL=(.30,.40,-.80),fL=(.55,.80,-.10)),'out'),
 (.16,mk(I,hip=(0,.10,.12),hr=(28,0,0),sp=(4,0,0),ch=(0,0,0),hd=(-22,0,0),aR=(.07,-.40,.30,40),aL=(.07,.36,.24,10),uR=(.40,-.70,-.40),fR=(.40,-.60,-.20),uL=(.40,.80,.10),fL=(.30,.95,.20),tuch=(.10,-.80,-.4),wgr=1.2,skirt=.6,schl=24),'lin'),
 (.26,mk(I,hip=(0,.06,-.10),hr=(12,0,0),sp=(4,0,0),ch=(2,0,0),hd=(-6,0,0),aR=(.09,-.12,0,0),aL=(.09,.18,0,0),uR=(.30,-.30,-.85),uL=(.30,.40,-.80),fL=(.60,.75,-.20),skirt=.8),'out'),
 (.36,I)]
DS=[(0,I),
 (.06,mk(I,hip=(0,0,-.16),hr=(-8,0,0),sp=(-4,0,0),hd=(-6,0,0),aR=(.10,0,0,0),aL=(.10,0,0,0),uR=(.30,-.50,-.70),uL=(.30,-.45,-.70)),'out'),
 (.13,mk(I,hip=(0,0,.22),hr=(-110,0,0),sp=(10,0,0),ch=(10,0,0),hd=(-20,0,0),aR=(.08,.30,.42,40),aL=(.08,.30,.44,40),fm=1,uR=(.40,.60,-.30),fR=(.0,.90,.20),uL=(.40,.60,-.30),fL=(.10,.90,.20),tuch=(.4,0,1),skirt=1.3,schl=30),'lin'),
 (.21,mk(I,hip=(0,0,.30),hr=(-215,0,0),sp=(14,0,0),ch=(12,0,0),hd=(-24,0,0),aR=(.08,.34,.46,44),aL=(.08,.34,.48,44),fm=1,uR=(.40,.60,-.30),fR=(.0,.90,.20),uL=(.40,.60,-.30),fL=(.10,.90,.20),tuch=(.4,0,1),skirt=1.3,schl=30),'lin'),
 (.30,mk(I,hip=(0,0,.06),hr=(-320,0,0),sp=(6,0,0),ch=(4,0,0),hd=(-8,0,0),aR=(.09,.10,.20,24),aL=(.09,.12,.20,24),fm=1,uR=(.50,.20,-.70),uL=(.50,.20,-.70)),'lin'),
 (.36,mk(I,hip=(0,0,-.14),hr=(-354,0,0),sp=(8,0,0),ch=(6,0,0),aR=(.11,.02,0,0),aL=(.10,.06,0,0),fm=1),'out'),
 (.46,mk(I,hr=(-360,0,0),fm=1),'s')]
def salto(sek):
    f=keyed(DS)
    def g(t):
        P=f(t*sek)
        if P['hr'][0]<=-359.9: P=dict(P,hr=(0,P['hr'][1],P['hr'][2]),fm=0)
        return P
    return g
# ---------------------------------------------------------------- Treffer, Tod, Landung, Sturz
def treffer(t):
    k=math.sin(min(1,t*5)*math.pi/2)*(1-max(0,(t-.2)/.8))**1.6
    return mix(I,mk(I,hip=(0,-.09,-.07),hr=(-9,16,3),sp=(-8,8,3),ch=(-8,8,3),hd=(14,-10,4),aR=(.10,-.25,.02,16),aL=(.10,.10,0,0),uR=(.55,-.35,-.8),fR=(.55,.1,-.8),uL=(.55,.2,-.8),fL=(.7,.5,-.1),clR=10,clL=10,tuch=(.3,.3,-.8)),k)
KN=mk(I,hip=(0,-.02,-.50),hr=(4,0,0),sp=(16,0,0),ch=(18,0,2),hd=(30,8,4),aR=(.11,-.44,-.02,72),aL=(.09,-.42,-.02,72),uR=(.45,-.05,-.9),fR=(.42,.30,-.85),uL=(.45,.0,-.9),fL=(.55,.55,-.6),skirt=.9)
ENDE=[(0,I),(.18,mk(I,hip=(0,-.07,-.10),hr=(-6,8,2),sp=(-6,4,2),ch=(-6,4,2),hd=(-6,-6,2),aR=(.10,-.24,.03,20),aL=(.09,-.02,0,4),uR=(.5,-.2,-.85),uL=(.5,.1,-.85)),'out'),
 (.55,mk(KN,hip=(0,0,-.47),sp=(8,0,0),ch=(8,0,0),hd=(12,4,2)),'in'),(.68,mk(KN,hip=(0,-.01,-.485),sp=(12,0,0),ch=(14,0,0)),'out'),(1,KN)]
LA_=[(0,mk(I,hip=(0,0,-.02),**air_legs(0))),(.08,mk(I,hip=(0,-.03,-.20),hr=(12,0,0),sp=(8,0,0),ch=(6,0,0),hd=(-6,0,0),aR=(.10,-.02,0,0),aL=(.10,.08,0,0),uR=(.45,.10,-.85),uL=(.45,.15,-.80),skirt=1.2),'out'),(.45,I)]
STZ=[(0,mk(air(0))),(.25,mk(I,hip=(0,0,.02),hr=(-6,0,0),sp=(-6,0,0),ch=(-8,0,0),hd=(10,0,0),uR=(.70,.10,.70),fR=(.50,.10,.85),uL=(.70,.10,.65),fL=(.60,.30,.70),tuch=(.2,0,1),wgr=1.0,skirt=1.3,schl=30,pfs=0,**air_legs(.2)),'s'),
 (1.6,mk(I,hip=(0,0,.02),hr=(-8,0,0),sp=(-6,0,0),ch=(-8,0,0),hd=(12,0,0),uR=(.72,.10,.68),fR=(.50,.10,.86),uL=(.72,.10,.62),fL=(.60,.30,.72),tuch=(.2,0,1),wgr=1.0,skirt=1.3,schl=34,pfs=0,**air_legs(.5)),'lin')]
AUF=[(0,mk(I,hip=(0,0,-.36),hr=(22,0,0),sp=(16,0,0),ch=(14,0,0),hd=(-8,0,0),aR=(.14,-.30,.04,40),aL=(.13,.24,0,0),uR=(.60,.30,-.70),uL=(.60,.30,-.65),skirt=1.2)),
 (.08,mk(I,hip=(0,0,-.42),hr=(26,0,0),sp=(18,0,0),ch=(16,0,0),hd=(-12,0,0),aR=(.14,-.32,.04,44),aL=(.13,.26,0,0),uR=(.65,.35,-.60),uL=(.65,.35,-.55),skirt=1.2),'out'),
 (.55,mk(I,hip=(0,0,-.14),hr=(8,0,0),sp=(4,0,0),aR=(.12,-.12,0,10),aL=(.11,.12,0,0)),'s'),(1.0,I)]
# ---------------------------------------------------------------- Ult: aufsteigen, Verwandlung, Staub in den Pfeil, zielen, Schuss, Nachleuchten
SCHWEB=dict(aR=(.07,-.06,.10,40),aL=(.07,.06,.12,46))
U0=mk(I,hip=(0,0,.02),hr=(-2,0,0),hd=(-4,0,0),**SCHWEB)
U1=mk(I,hip=(0,0,.03),hr=(-3,0,0),hd=(-4,0,0),uR=(.25,.60,-.55),fR=(-.45,.85,.30),uL=(.25,.65,-.50),fL=(-.30,.90,.25),bogenL=1,bu=(-.05,0,1),bb=(0,-1,0),tuch=(.2,.3,-.8),wgr=1.2,**SCHWEB)
U2=mk(I,hip=(0,0,.05),hr=(-8,0,0),sp=(-8,0,0),ch=(-12,0,0),hd=(-28,0,0),uR=(.95,.15,.30),fR=(.95,.05,.45),uL=(.95,.15,.30),fL=(.95,.10,.45),bogenL=.6,bu=(0,0,1),bb=(-1,0,0),tuch=(.5,0,-.3),wgr=1.6,skirt=1.2,schl=20,**SCHWEB)
U3=mk(zh(0,.18),hip=(0,0,.04),hr=(-2,-6,0),sp=(-2,-6,0),ch=(-3,-8,0),hd=(10,20,-4),aim=(22,-12),reich=.70,anker=(.05,.0,-.10),cant=-2,tuch=(.3,.2,-.7),wgr=1.35,**SCHWEB)
U4=mk(zh(0,1),hip=(0,0,.04),tuch=(.3,.1,-.8),wgr=1.4,**SCHWEB)
UB=[(0,I),(.5,U0,'s'),(.62,mk(U1,hd=(-10,0,0)),'s'),(.80,U2,'out'),(1.10,mk(U2,hd=(-32,0,0),uR=(1,.10,.36),uL=(1,.10,.36)),'lin'),(1.40,U3,'s'),(2.60,mk(U3,k=.30,ks=.30,hd=(14,24,-4)),'lin'),
    (3.0,mk(U4,k=1,ks=1),'s'),(5.0,mk(U4,k=1,ks=1),'lin')]
fub=keyed(UB)
def ult_bogen_bis5(s):
    P=fub(s)
    if 3.0<=s<=5.0: b=math.sin(2*math.pi*(s-3.0)/1.3); P=dict(P,hd=(P['hd'][0]+.6*b,P['hd'][1],P['hd'][2]),hip=(0,0,.04+.008*b))
    return P
def ult_schuss_t(s):
    P0=U4
    if s<.45: return mk(schuss(s/.45),**SCHWEB,hip=(0,0,.04),wgr=1.4)
    return mix(mk(schuss(1),**SCHWEB,hip=(0,0,.04)),I,ss((s-.45)/.15*1.0))
def ult_bogen(t):
    s=t*5.6
    return ult_bogen_bis5(s) if s<5.0 else ult_schuss_t((s-5.0)/.6*.6)
def ult_schuss(t): return ult_schuss_t(t*.6)
# Stoff ein- und ausklappen (nur wing-Spuren zaehlen, wie bei der Daemonin)
def klapp(t):
    s=t*2.0; k=ss(s/.95) if s<.95 else 1-ss((s-.95)/1.05)
    return mk(I,pfs=0,wgr=1.55-.55*k,tuch=(.1-.1*k,-.55+.55*k,-.75-.25*k))
# Ersatz fuer Schwert-Animationen (der Baum im Spiel braucht die Namen): Schuss-Folgen, Bogen-Abwehr
def schussfolge(d,nick):
    f=keyed([(0,bogen_idle(0)),(.22*d,zh(nick,0),'s'),(.55*d,zh(nick,1),'s'),(.58*d,mk(schuss(.06),aim=(40,nick)),'lin'),(.80*d,mk(schuss(.6),aim=(40,nick)),'out'),(d,bogen_idle(0),'s')])
    return lambda t: f(t*d)
def block(t): return mk(bogen_idle(t),reich=.68,anker=(.0,.0,-.10),aim=(10,-20),cant=60,hd=(2,0,0))
def blockhit(t):
    k=math.exp(-5*t)*math.sin(min(1,t*7)*math.pi/2); B=block(0); return mix(B,mk(B,hip=(0,-.10,-.11),hr=(-7,-14,0),sp=(-5,-8,0),ch=(-5,-9,0),hd=(8,6,0)),min(1,k*1.25))
SPZ=[(0,I),(.25,mk(I,hip=(0,0,-.16),hr=(12,0,0),aR=(.10,0,0,0),aL=(.10,.05,0,0)),'out'),(.55,mk(zh(-35,0),hip=(0,0,.20),**air_legs(.3)),'s'),(1.2,mk(zh(-35,1),hip=(0,0,.20),**air_legs(.6)),'s'),
     (1.26,mk(schuss(.1),aim=(40,-35),hip=(0,0,.20),**air_legs(.7)),'lin'),(1.7,mk(schuss(.7),aim=(40,-35),hip=(0,0,.05),**air_legs(.8)),'s'),(1.85,mk(I,hip=(0,0,-.20),hr=(12,0,0)),'out'),(2.15,I,'s')]
# ---------------------------------------------------------------- backen
neu('idle',3.0,idle,1); neu('bogen_idle',3.0,bogen_idle,1); neu('walk',1.0,walk,1); neu('run',.60,run,1); neu('air',1.0,air,1)
neu('fly',1.15,fly,1); neu('glide',2.4,glide,1); neu('flug_spannen',.6,flug_spannen,0)
for n_,v_ in NICK.items(): neu('spannen_'+n_,.6,spannen(v_),0)
neu('schuss',.45,schuss,0); neu('nachlegen',.25,nachlegen,0); neu('x_spannen',.8,x_spannen,0)
neu('dash_zurueck',.35,zeit(DZ,.35),0); neu('dash_links',.36,lauf_drall(dreh(1),.36),0); neu('dash_rechts',.36,lauf_drall(dreh(-1),.36),0); neu('dash_vor',.36,zeit(DV,.36),0); neu('dash_salto',.46,salto(.46),0)
neu('hit',.42,treffer,0); neu('death',1.7,lambda t: keyed(ENDE)(t),0); neu('landung',.45,zeit(LA_,.45),0); neu('sturz',1.6,zeit(STZ,1.6),0); neu('aufprall',1.0,zeit(AUF,1.0),0)
neu('ult_bogen',5.6,ult_bogen,0); neu('ult',5.6,ult_bogen,0); neu('ult_schuss',.6,ult_schuss,0); neu('fluegel',2.0,klapp,0)
neu('block',2.0,block,1); neu('blockhit',.42,blockhit,0)
for n_,d_,v_ in (('attack1',.74,0),('attack2',.72,-12),('attack3',1.0,14)): neu(n_,d_,schussfolge(d_,v_),0)
neu('spezial',2.15,zeit(SPZ,2.15),0)
print('REICHWEITE ueberschritten',len(FEHL),round(max(FEHL or [0]),3))
for pb in ao.pose.bones: pb.matrix_basis=Matrix()
if NUR is None: json.dump(ANIM,open(W+'anim.json.neu','w'),indent=1); os.replace(W+'anim.json.neu',W+'anim.json')
bpy.ops.wm.save_as_mainfile(filepath=W+('frost_anim.blend' if NUR is None else 'frost_anim_test.blend'),compress=True); print('ANIMATIONEN',len(ANIM),sorted(ANIM))