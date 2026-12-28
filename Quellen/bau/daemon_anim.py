# Schritt 4: Animationen der Daemonenkoenigin. Bewegungen stammen aus minigame/Quellen/bau/anim_neu.py (Ritterin), Umhang-Schwingen sind neu.
# Aufruf: blender -b --python daemon_anim.py -- <work>
import bpy, numpy as np, math, sys, os, json
from mathutils import Matrix, Vector, Quaternion, Euler
W=sys.argv[-1]+'/'; bpy.ops.wm.open_mainfile(filepath=W+'daemon_schild.blend')
sc=bpy.context.scene; sc.render.fps=120; ao=bpy.data.objects['Skelett']; o=bpy.data.objects['Daemonin']
from pathlib import Path; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from daemon_masse import J as J_
h=lambda n: ao.data.bones[n].head_local.copy()
J=dict(pel=h('hips'))
for s in 'RL': J.update({'sh'+s:h('upperarm'+s),'el'+s:h('forearm'+s),'wr'+s:h('hand'+s),'hip'+s:h('thigh'+s),'knee'+s:h('shin'+s),'ank'+s:h('foot'+s)})
NR=18; ZO=ENG=False; ZH=json.load(open(W+'zweihand.json')); FEHL=[]; ANK=J['ankR'].z
RB={b.name:b.matrix_local.copy() for b in ao.data.bones}; HD={b.name:b.head_local.copy() for b in ao.data.bones}; TL={b.name:b.tail_local.copy() for b in ao.data.bones}; PA={b.name:(b.parent.name if b.parent else None) for b in ao.data.bones}
order=[b.name for b in ao.data.bones]
for pb in ao.pose.bones: pb.rotation_mode='QUATERNION'
def V(r,f,u,s=1): return Vector((-r*s,-f,u)) # s=1 rechts, -1 links (r=nach aussen)
def frame(d,ref):
    y=d.normalized(); zz=(ref-y*ref.dot(y)).normalized(); x=y.cross(zz); return Matrix((x,y,zz)).transposed()
rad=math.radians
def eul(p,yaw,roll): # p=vor, yaw=nach links(+), roll=nach rechts kippen(+)
    return Matrix.Rotation(rad(yaw),3,'Z')@Matrix.Rotation(rad(p),3,'X')@Matrix.Rotation(rad(-roll),3,'Y')
# Ruhehaltung des Modells gerade stellen: Huefte ist 25 Grad, Schultern 14 Grad nach rechts gedreht
C_h=Matrix.Rotation(rad(-25),3,'Z'); C_c=Matrix.Rotation(rad(-14),3,'Z'); C_head=Matrix.Identity(3)
FUSS={'R':13.5,'L':-41.0}; FWD={'R':Vector((-.17,-.985,0)),'L':Vector((.55,-.83,0))}
def flex(u,f): return f-u.normalized()*f.dot(u.normalized())
REST={}
for s in 'RL':
    u=J['el'+s]-J['sh'+s]; f=J['wr'+s]-J['el'+s]; p=Vector((0.1,-1,0)); REST['ua'+s]=frame(u,p); REST['fa'+s]=frame(f,p)
    REST['th'+s]=frame(J['knee'+s]-J['hip'+s],FWD[s]); REST['sh'+s]=frame(J['ank'+s]-J['knee'+s],FWD[s])
REST['sw']=frame(Vector(J_['tip']-J_['griff']),Vector((-1,0,0))); REST['shd']=frame(Vector(ZH['n']),Vector((0,0,1)))
LT={s:(J['knee'+s]-J['hip'+s]).length for s in 'RL'}; LS={s:(J['ank'+s]-J['knee'+s]).length for s in 'RL'}
# Umhang: die Animation gibt nur die Leitkante vor (wing<S>2 = Richtung, Groesse von wing<S>1 = wie weit offen, 1..1.3). Den Stoff rechnet daemon_tuch.py
def auf(P): k=max(0,min(1,(P['wgr']-1.12)/.43)); return k*k*(3-2*k)
def schwingen(R,P,ch):
    e=P['flug']; phi=e[0]-12
    for s,sg in (('R',-1),('L',1)):
        th=rad(100+.95*phi); sw=rad(16+e[3]*.7); d=Vector((sg*math.sin(th)*math.cos(sw),math.sin(th)*math.sin(sw),-math.cos(th))); R['wing%s1'%s]=ch.copy(); R['wing%s2'%s]=ch@frame(d,Vector((0,1,.25)))@frame(Vector((0,0,-1)),Vector((0,1,0))).transposed()
BASE=dict(hip=(0,0,0),hr=(0,0,0),sp=(0,0,0),ch=(0,0,0),hd=(0,0,0),
 uR=(.28,-.05,-1),fR=(.3,.35,-1),sw=(.18,.5,-.85),ed=(1,0,0), uL=(.3,.05,-1),fL=(.45,.7,-.7),
 clR=0,clL=0, aR=(.075,-.03,0,0),aL=(.075,.05,0,0),wing=0,skirt=1.0,flug=(0,0,0,0,0),wgr=1.0,shd=(0,0,1,0),jaw=0,zwei=0,zl=0,griff=(0,.3,-.2),sst=0,weh=0,schl=0,welle=(0,0))
def pose(P):
    """liefert Rotation (Armatureraum, relativ zur Ruhe) je Knochen und Huftposition"""
    R={}; H=eul(*P['hr']); R['root']=Matrix.Identity(3); R['hips']=H@C_h
    sp=H@eul(*P['sp']); R['spine']=sp@Matrix.Rotation(rad(-19),3,'Z'); ch=sp@eul(*P['ch']); R['chest']=ch@C_c
    hd=eul(*P['hd']); R['neck']=Matrix(ch.to_quaternion().slerp(hd.to_quaternion(),.5).to_matrix())@Matrix.Rotation(rad(-6),3,'Z'); R['head']=hd@C_head
    for s,sg in (('R',1),('L',-1)):
        cl=Matrix.Rotation(rad(P['cl'+s])*sg,3,'Y'); R['clav'+s]=ch@cl@C_c
        u=ch@V(*P['u'+s],sg); f=ch@V(*P['f'+s],sg); u.normalize(); f.normalize(); p=flex(u,f)
        dflt=ch@Vector((0,-1,.0)); k=min(1,p.length/.35); p=(p.normalized()*k+(dflt-u*dflt.dot(u))*(1-k)) if p.length>1e-4 else dflt
        R['upperarm'+s]=frame(u,p)@REST['ua'+s].transposed(); R['forearm'+s]=frame(f,p)@REST['fa'+s].transposed(); R['hand'+s]=R['forearm'+s].copy()
    d=ch@V(*P['sw']); ed=ch@V(*P['ed']); R['handR']=frame(d,ed)@REST['sw'].transposed()
    if ZH and P['shd'][0]>0:
        nq=(ch@Vector((-P['shd'][1],-P['shd'][2],P['shd'][3]))).normalized(); a_=R['handL'].to_quaternion(); b_=(frame(nq,Vector((0,0,1)))@REST['shd'].transposed()).to_quaternion(); R['handL']=a_.slerp(b_,min(1,P['shd'][0])).to_matrix()
    if ZH and P['zwei']>0:
        # Beidhaendiger Griff: beide Arme greifen zum Schwertgriff
        pel_=Vector((P['hip'][0]*-1,-P['hip'][1],J['pel'].z+P['hip'][2]-.012)); pos={'hips':pel_}
        for b,p in (('spine','hips'),('chest','spine'),('clavR','chest'),('clavL','chest'),('upperarmR','clavR'),('upperarmL','clavL')): pos[b]=pos[p]+R[p]@(HD[b]-HD[p])
        mitte=pos['chest']+R['chest']@((J['shR']+J['shL'])/2-HD['chest']); G=mitte+ch@V(*P['griff']); H_=R['handR']
        for s,sg,w in (('R',1,P['zwei']),('L',-1,P['zl'])):
            if w<=0: continue
            wr=G+H_@((J['wrR'] if s=='R' else Vector(ZH['wrL']))-Vector(ZH['griff'])); a_=pos['upperarm'+s]; D=wr-a_; l1=(J['el'+s]-J['sh'+s]).length; l2=(J['wr'+s]-J['el'+s]).length; l=D.length
            if l>(l1+l2)*.998: FEHL.append(l-(l1+l2)); l=(l1+l2)*.998
            dn=D.normalized(); pol=ch@V(.75,-.25,-.8,sg); pol=(pol-dn*pol.dot(dn)).normalized(); ca=max(-1,min(1,(l1*l1+l*l-l2*l2)/(2*l1*l))); ac=math.acos(ca)
            u=(dn*math.cos(ac)+pol*math.sin(ac)); f=(dn*l-u*l1).normalized(); pf=lambda q:(-pol-q*(-pol).dot(q))
            for nm,ref,q in (('upperarm','ua',u),('forearm','fa',f)):
                n_=(frame(q,pf(q))@REST[ref+s].transposed()).to_quaternion(); R[nm+s]=R[nm+s].to_quaternion().slerp(n_,w).to_matrix()
            if s=='L': R['handL']=R['handL'].to_quaternion().slerp(R['forearmL'].to_quaternion(),w).to_matrix()
    if ZO: R['jaw']=R['head']@Matrix.Rotation(rad(P['jaw']),3,'X')
    pel=Vector((P['hip'][0]*-1,-P['hip'][1],J['pel'].z+P['hip'][2]-.012)) # Huftknochenkopf
    for s,sg in (('R',1),('L',-1)):
        hj=pel+R['hips']@(J['hip'+s]-J['pel']); ax,af,az,pit=P['a'+s]; an=Vector((-ax*sg,-af,ANK+az)); D=an-hj; l=D.length; mx=(LT[s]+LS[s])*.998
        if l>mx: D*=mx/l; l=mx
        a=math.acos(max(-1,min(1,(LT[s]**2+l*l-LS[s]**2)/(2*LT[s]*l)))); dn=D.normalized(); fw=H@Vector((-.10*sg,-1,0)); fw=(fw-dn*fw.dot(dn)).normalized()
        td=dn*math.cos(a)+fw*math.sin(a); kn=hj+td*LT[s]; sd=(hj+D)-kn
        ref=lambda q:(fw-q.normalized()*fw.dot(q.normalized()))
        R['thigh'+s]=frame(td,ref(td))@REST['th'+s].transposed(); R['shin'+s]=frame(sd,ref(sd))@REST['sh'+s].transposed()
        R['foot'+s]=eul(pit,-6*sg,0)@Matrix.Rotation(rad(FUSS[s]),3,'Z')
    schwingen(R,P,ch)
    # Rock folgt den Oberschenkeln teilweise
    N=NR
    for k in range(N):
        phi=k*2*math.pi/N; side=math.sin(phi) # + = links
        wl=.5+.5*max(-1,min(1,side*1.6)); amt=(.62 if math.cos(phi)>.3 else .42)*P['skirt']
        qh=R['hips'].to_quaternion(); q=[]
        for s in 'RL':
            t=(R['thigh'+s]); hd_=(J['knee'+s]-J['hip'+s]).normalized(); cur=(t@hd_); base=Vector((0,0,-1)); 
            hd2=Vector((cur.x*.4,cur.y,cur.z)).normalized(); q.append(base.rotation_difference(hd2))
        dq=q[0].slerp(q[1],wl); 
        fwdness=dq@Vector((0,0,-1)); front=math.cos(phi)
        a=amt if (-fwdness.y)*front>0 else amt*.25
        zu=.35 if front>.3 else 1.0; ws=P['schl']; g0=(Quaternion().slerp(dq,a)@qh).to_matrix()
        for j in range(10):
            if f'rock{k}_{j}' in RB: R[f'rock{k}_{j}']=Matrix.Rotation(rad(ws*zu*(1+.10*j)+P['welle'][0]*zu*math.sin(P['welle'][1]-j*.8)*min(1,.3+j*.2)),3,'X')@g0
    return R,pel
def bake(name,n,fn,loop):
    act=bpy.data.actions.new(name); ao.animation_data_create(); ao.animation_data.action=act; prev={}
    for fr in range(n+1):
        t=fr/n; R,pel=pose(fn(t))
        for b in order:
            if b=='root' or b not in R: continue
            p=PA[b]; q=p
            while q and q not in R: q=PA[q]
            Rl=R[q].transposed()@R[b]; B=RB[b].to_3x3(); bq=(B.transposed()@Rl@B).to_quaternion()
            if b in prev and prev[b].dot(bq)<0: bq.negate()
            prev[b]=bq.copy(); pb=ao.pose.bones[b]; pb.rotation_quaternion=bq; pb.keyframe_insert('rotation_quaternion',frame=fr)
            if b in('wingR1','wingL1') and not ZO: g_=1+.30*auf(fn(t)); pb.scale=(g_,g_,g_); pb.keyframe_insert('scale',frame=fr)
            if b=='hips': pb.location=B.transposed()@(pel-HD['hips']); pb.keyframe_insert('location',frame=fr)
        if 'schild' in ao.pose.bones and not ZO:
            P_=fn(t); pos={'hips':pel}; 
            for b in order:
                p=PA[b]
                if b in R and p in pos and b not in pos: pos[b]=pos[p]+R[p]@(HD[b]-HD[p])
            def Dl(b): m=R[b].to_4x4(); m.translation=pos[b]-R[b]@HD[b]; return m
            DL=Dl('handL'); 
            def setz(b,Z):
                pb=ao.pose.bones[b]; m=RB[b].inverted()@DL.inverted()@Z@RB[b]; q=m.to_quaternion()
                if b in prev and prev[b].dot(q)<0: q.negate()
                prev[b]=q.copy(); pb.rotation_quaternion=q; pb.location=m.translation; pb.keyframe_insert('rotation_quaternion',frame=fr); pb.keyframe_insert('location',frame=fr)
            if name in ('spezial','sturz','aufprall'):
                k=P_['sst']; C=Vector(ZH['c']); DC=Dl('chest'); qh=DL.to_quaternion(); ph=DL@C
                # Ziel auf dem Ruecken, Vorderseite nach hinten
                qz=(R['chest']@frame(Vector((.0,1,.10)),Vector((0,0,1)))@frame(Vector(ZH['n']),Vector((0,0,1))).transposed()).to_quaternion(); pz=DC@Vector((.0,.045,1.14)); pm=(ph+pz)/2+R['chest']@Vector((.34,.10,.22))
                pp=ph*(1-k)**2+pm*2*k*(1-k)+pz*k*k; q=qh.slerp(qz,k); Z=q.to_matrix().to_4x4(); Z.translation=pp-q@C; setz('schild',Z)
                X=Matrix(ZH['X']); DR=Dl('handR')@X; kl=P_['zl']; qf_=DL.to_quaternion().slerp(DR.to_quaternion(),kl); w=HD['handL']; pf_=(DL@w).lerp(DR@w,kl); Z=qf_.to_matrix().to_4x4(); Z.translation=pf_-qf_@w; setz('faustL',Z)
    tr=ao.animation_data.nla_tracks.new(); tr.name=name; st=tr.strips.new(name,0,act); st.name=name; ao.animation_data.action=None; tr.mute=True
    for pb in ao.pose.bones: pb.matrix_basis=Matrix()
    return tr
S=lambda t,ph=0: math.sin(2*math.pi*(t+ph))
def mix(a,b,k):
    out={}
    for key in a:
        x,y=a[key],b[key]; out[key]=tuple(p+(q-p)*k for p,q in zip(x,y)) if isinstance(x,tuple) else x+(y-x)*k
    return out
def mk(base=BASE,**k): d=dict(base); d.update(k); return d
def idle(t):
    b=S(t); return mk(hip=(.012,0,-.022+.005*b),hr=(1,6,1.5),sp=(-1+.8*b,2,-1),ch=(-1+.8*b,2,0),hd=(1-.8*S(t,-.1),0,1),aR=(.095,-.05,0,0),aL=(.085,.07,0,0),
      uR=(.30,-.06+.01*b,-1),uL=(.32,.02+.01*b,-1),clR=.6*b,clL=.6*b,wing=3*S(t,-.15),weh=1.5*S(t,-.2),welle=(1.5,2*math.pi*t))
def gait(t,st,xf,xb,lift,toe,heel):
    t%=1
    if t<st:
        k=t/st; f=xf+(xb-xf)*k; pit=0; az=0
        if k<.18: pit=-heel*(1-k/.18); 
        if k>.62: j=(k-.62)/.38; pit=toe*j*j; az=.075*j*j*toe/40
        return f,az,pit
    k=(t-st)/(1-st); e=k*k*(3-2*k); f=xb+(xf-xb)*e; az0=.075*toe/40*(1-k)**2; az=az0+lift*math.sin(math.pi*min(1,k*1.05))**1.2; pit=toe*(1-k)**1.5*(1)+(-heel)*max(0,(k-.6)/.4); return f,az,pit
def walk(t):
    fR,zR,pR=gait(t,.6,.33,-.35,.07,38,14); fL,zL,pL=gait(t+.5,.6,.33,-.35,.07,38,14); c=math.cos(2*math.pi*(t-.06)); d=math.cos(4*math.pi*(t-.06))
    return mk(hip=(.015*S(t,-.05),0,-.045-.016*d),hr=(3,8*c,2*S(t,-.05)),sp=(0,-7*c,-1.5*S(t,-.05)),ch=(0,-7*c,0),hd=(2,0,0),aR=(.055,fR,zR,pR),aL=(.055,fL,zL,pL),
      uR=(.28,-.08-.30*c,-1),fR=(.32,.30-.32*c,-1),sw=(.22,.42-.30*c,-.85),uL=(.3,.05+.18*c,-1),fL=(.42,.72+.14*c,-.62),wing=3*d,weh=8+3*d,schl=5,welle=(4,2*math.pi*t))
def run(t):
    fR,zR,pR=gait(t,.36,.34,-.44,.26,58,6); fL,zL,pL=gait(t+.5,.36,.34,-.44,.26,58,6); c=math.cos(2*math.pi*(t-.02)); d=math.cos(4*math.pi*(t-.16))
    return mk(hip=(.01*S(t),.02,-.075-.028*d),hr=(11,11*c,1.5*S(t)),sp=(3,-11*c,0),ch=(2,-9*c,0),hd=(5,0,0),aR=(.045,fR,zR,pR),aL=(.045,fL,zL,pL),
      uR=(.38,-.42-.42*c,-1),fR=(.42,.35-.45*c,-.8),sw=(.42,-.42-.18*c,-.62),uL=(.34,.02+.32*c,-1),fL=(.30,.95+.1*c,-.25),wing=-10+4*d,skirt=.9,weh=34+6*d,schl=20,welle=(9,4*math.pi*t))
def air(t):
    b=S(t); return mk(hip=(0,0,.0),hr=(5,4,0),sp=(-2,0,0),ch=(-3,0,0),hd=(4,0,0),aR=(.07,.20,.26,18),aL=(.07,-.20,.10,42),
      uR=(.75,-.15,-.6),fR=(.7,.3,-.45),sw=(.75,.15,-.35),uL=(.7,.15,-.55),fL=(.55,.8,.0),wing=-22+9*b,skirt=.8,wgr=1.30,flug=(14+8*b,16,0,6,0),weh=14,schl=12,welle=(8,2*math.pi*t))
def keyed(keys):
    ts=[k[0] for k in keys]
    def f(t):
        for i in range(len(ts)-1):
            if t<=ts[i+1]:
                k=(t-ts[i])/(ts[i+1]-ts[i]); m=keys[i+1][2] if len(keys[i+1])>2 else 's'
                k={'s':k*k*(3-2*k),'in':k**1.8,'lin':k,'out':1-(1-k)**2.2}[m]; return mix(keys[i][1],keys[i+1][1],k)
        return keys[-1][1]
    return f

def air_legs(t,k=1): return dict(aR=(.07,-.10+.03*S(t),.20,34),aL=(.06,-.30+.04*S(t,.3),.15,52))
def schlag(t,ph=0): # Fluegelschlag: Abschlag schneller als Aufschlag, -1..1
    t=(t+ph)%1; return math.cos(math.pi*t/.42) if t<.42 else -math.cos(math.pi*(t-.42)/.58)
def neu(name,sek,fn,loop): bake(name,round(sek*sc.render.fps),fn,loop)
def fly(t):
    s=schlag(t); s2=schlag(t,-.10); v=(schlag(t+.01)-schlag(t-.01))*3
    return mk(hip=(0,0,.02-.035*s),hr=(9-2*s,3,0),sp=(-3+2*s,0,0),ch=(-5+2*s,0,0),hd=(3,0,0),uR=(.62,-.25,-.75),fR=(.6,.15,-.8),sw=(.55,-.35,-.75),uL=(.6,-.05,-.75),fL=(.45,.75,-.45),
        flug=(12+36*s,16+16*s2-10*s,0,8-14*(1-abs(s)),-16*v),wgr=1.55,skirt=.5,schl=34-5*s,welle=(9,2*math.pi*t),clR=5*s,clL=5*s,**air_legs(t))
def glide(t):
    b=S(t); return mk(hip=(0,0,.01*b),hr=(16,2,0),sp=(-4,0,0),ch=(-7,0,0),hd=(-4,0,0),uR=(.8,-.35,-.5),fR=(.8,-.1,-.6),sw=(.6,-.45,-.6),uL=(.8,-.15,-.5),fL=(.6,.6,-.35),flug=(20+4*b,14+3*S(t,-.12),0,4,4*b),wgr=1.55,skirt=.5,schl=44+2*b,welle=(8,4*math.pi*t),**air_legs(t))
def treffer(t):
    k=math.sin(min(1,t*5)*math.pi/2)*(1-max(0,(t-.2)/.8))**1.6; return mix(idle(0),mk(hip=(.0,-.09,-.07),hr=(-9,16,3),sp=(-8,8,3),ch=(-8,8,3),hd=(14,-10,4),aR=(.10,-.25,.02,16),aL=(.10,.10,0,0),uR=(.55,-.35,-.8),fR=(.55,.1,-.8),uL=(.55,.2,-.8),fL=(.4,.8,-.3),wing=-20,clR=10,clL=10),k)
KN=mk(hip=(0,-.02,-.50),hr=(4,0,0),sp=(16,0,0),ch=(18,0,2),hd=(30,8,4),aR=(.11,-.44,-.02,72),aL=(.09,-.42,-.02,72),uR=(.45,-.05,-.9),fR=(.42,.30,-.85),sw=(.65,.75,-.12),uL=(.45,.0,-.9),fL=(.40,.35,-.85),wing=-26,skirt=.9)
ende=keyed([(0,idle(0)),(.18,mk(hip=(0,-.07,-.10),hr=(-6,8,2),sp=(-6,4,2),ch=(-6,4,2),hd=(-6,-6,2),aR=(.10,-.24,.03,20),aL=(.09,-.02,0,4),uR=(.5,-.2,-.85),uL=(.5,.1,-.85),wing=-14),'out'),(.55,mk(KN,hip=(0,.0,-.47),sp=(8,0,0),ch=(8,0,0),hd=(12,4,2)),'in'),(.68,mk(KN,hip=(0,-.01,-.485),sp=(12,0,0),ch=(14,0,0)),'out'),(1,KN)])
# Fluegel: 0-0.95 s einklappen (erst aussen, dann innen), 0.95-2.0 s wieder ausklappen
def klapp(t):
    s=t*2.0; I=idle(0)
    A=[(0,(0,0,0,0,0),1.0),(.22,(26,14,0,-6,-4),1.12),(.50,(-6,-34,0,16,4),1.0),(.74,(-34,-24,0,42,0),.90),(.84,(-29,-18,0,38,0),.92),(.95,(-31,-21,0,40,0),.91),
       (1.12,(-36,-26,0,44,2),.88),(1.38,(30,-10,0,6,-10),1.10),(1.56,(38,26,0,-14,-4),1.28),(1.74,(-10,-6,0,4,4),1.08),(1.88,(4,3,0,-2,0),1.0),(2.0,(0,0,0,0,0),1.0)]
    for x,y in zip(A,A[1:]):
        if s<=y[0]+1e-6:
            k=max(0,min(1,(s-x[0])/(y[0]-x[0]))); k=k*k*(3-2*k); return mk(I,flug=tuple(p+(q-p)*k for p,q in zip(x[1],y[1])),wgr=x[2]+(y[2]-x[2])*k)
    return I
I=idle(0)
H1=[(0,I),
 (.13,mk(hip=(.03,-.11,-.12),hr=(-3,-30,3),sp=(-4,-17,3),ch=(-5,-19,4),hd=(2,26,0),aR=(.14,-.34,0,4),aL=(.11,.20,0,-6),uR=(.80,-.35,.42),fR=(.35,-.45,.85),sw=(.40,-.80,.45),ed=(.6,.5,.6),uL=(.35,.80,-.35),fL=(-.15,.90,.30),clR=10,flug=(16,8,0,-10,0),wgr=1.15),'out'),
 (.205,mk(hip=(.03,-.13,-.14),hr=(-4,-33,3),sp=(-5,-19,3),ch=(-6,-21,4),hd=(2,30,0),aR=(.14,-.34,0,4),aL=(.11,.30,.07,-14),uR=(.80,-.42,.45),fR=(.32,-.55,.80),sw=(.36,-.88,.35),ed=(.6,.5,.6),uL=(.32,.84,-.30),fL=(-.18,.90,.32),clR=12,flug=(20,10,0,-12,0),wgr=1.2),'lin'),
 (.255,mk(hip=(.01,.02,-.15),hr=(4,-8,1),sp=(2,-6,0),ch=(2,-6,0),hd=(0,10,0),aR=(.13,-.40,.02,18),aL=(.10,.46,.03,-10),uR=(.88,.42,.20),fR=(.72,.62,.35),sw=(.70,.35,.62),ed=(-.6,.6,-.5),uL=(.55,.45,-.55),fL=(.15,.85,-.1),clR=8,flug=(6,0,0,6,0),wgr=1.2),'in'),
 (.300,mk(hip=(0,.13,-.19),hr=(12,14,-1),sp=(9,12,-2),ch=(8,13,-2),hd=(-4,-4,0),aR=(.12,-.46,.05,38),aL=(.10,.48,0,0),uR=(.20,.95,-.15),fR=(.0,1,-.12),sw=(-.10,1,-.08),ed=(-.8,.0,-.5),uL=(.70,-.10,-.60),fL=(.45,.45,-.40),clR=4,flug=(-10,-12,0,30,0),wgr=1.2,skirt=.9),'lin'),
 (.350,mk(hip=(-.01,.18,-.25),hr=(17,34,-3),sp=(13,22,-4),ch=(12,24,-5),hd=(-8,-22,0),aR=(.12,-.48,.06,46),aL=(.11,.48,0,0),uR=(-.30,.88,-.45),fR=(-.72,.55,-.45),sw=(-.86,.12,-.50),ed=(-.2,-.8,-.5),uL=(.80,-.50,-.45),fL=(.60,.0,-.40),flug=(-16,-16,0,40,0),wgr=1.2,skirt=.9),'lin'),
 (.450,mk(hip=(-.01,.19,-.27),hr=(18,38,-3),sp=(14,25,-4),ch=(13,28,-5),hd=(-8,-28,0),aR=(.12,-.48,.06,46),aL=(.11,.48,0,0),uR=(-.38,.84,-.50),fR=(-.82,.36,-.45),sw=(-.90,-.22,-.40),ed=(.2,-.8,-.5),uL=(.82,-.55,-.42),fL=(.62,-.05,-.38),flug=(-10,-12,0,34,0),wgr=1.18,skirt=.9),'out'),
 (.560,mk(hip=(0,.10,-.16),hr=(9,22,-1),sp=(7,14,-2),ch=(6,14,-2),hd=(-3,-14,0),aR=(.12,-.24,.03,16),aL=(.10,.28,0,0),uR=(-.02,.55,-.80),fR=(-.45,.60,-.60),sw=(-.62,.30,-.70),uL=(.55,-.10,-.80),fL=(.50,.40,-.50),wgr=1.08)),
 (.74,I)]
H2=[(0,I),
 (.11,mk(hip=(-.02,-.05,-.17),hr=(7,32,-2),sp=(6,20,-3),ch=(6,24,-3),hd=(0,-32,0),aR=(.12,-.24,0,0),aL=(.13,.26,0,0),uR=(-.45,.80,-.15),fR=(-.92,.05,.22),sw=(-.55,-.75,.35),ed=(-.6,.6,.2),uL=(.60,.10,-.70),fL=(.10,.70,-.30),flug=(10,6,0,-6,0),wgr=1.12),'out'),
 (.170,mk(hip=(-.02,-.07,-.19),hr=(8,36,-2),sp=(7,23,-3),ch=(7,27,-3),hd=(0,-38,0),aR=(.12,-.20,.05,20),aL=(.13,.26,0,0),uR=(-.50,.78,-.12),fR=(-.94,-.05,.25),sw=(-.42,-.85,.32),ed=(-.6,.6,.2),uL=(.60,.05,-.70),fL=(.10,.70,-.30),flug=(14,8,0,-8,0),wgr=1.16),'lin'),
 (.215,mk(hip=(0,.04,-.18),hr=(8,14,0),sp=(7,8,0),ch=(6,8,0),hd=(-2,-12,0),aR=(.12,.18,.07,0),aL=(.12,-.02,.0,10),uR=(-.10,.98,-.05),fR=(-.45,.88,.10),sw=(-.88,.45,.18),ed=(.4,.9,.1),uL=(.65,.0,-.70),fL=(.25,.60,-.45),flug=(4,0,0,10,0),wgr=1.18),'in'),
 (.255,mk(hip=(.01,.12,-.18),hr=(8,-8,1),sp=(6,-8,1),ch=(5,-8,2),hd=(-3,8,0),aR=(.12,.40,.02,-8),aL=(.12,-.30,.03,28),uR=(.42,.90,.02),fR=(.35,.93,.12),sw=(.22,.96,.20),ed=(.9,-.2,.1),uL=(.75,-.20,-.60),fL=(.50,.35,-.45),flug=(-8,-10,0,28,0),wgr=1.2),'lin'),
 (.305,mk(hip=(.02,.16,-.19),hr=(7,-34,3),sp=(4,-22,3),ch=(3,-24,4),hd=(-3,32,0),aR=(.13,.44,0,0),aL=(.12,-.46,.05,42),uR=(.95,.20,.12),fR=(.95,.05,.25),sw=(.92,-.25,.35),ed=(.2,-.9,.1),uL=(.80,-.45,-.45),fL=(.65,.10,-.35),clR=8,flug=(-14,-14,0,38,0),wgr=1.2),'lin'),
 (.410,mk(hip=(.02,.17,-.21),hr=(7,-39,3),sp=(4,-25,3),ch=(3,-28,4),hd=(-3,40,0),aR=(.13,.44,0,0),aL=(.12,-.46,.05,42),uR=(.95,-.05,.18),fR=(.88,-.32,.35),sw=(.62,-.65,.45),ed=(-.4,-.8,.1),uL=(.82,-.48,-.42),fL=(.65,.05,-.33),clR=9,flug=(-8,-10,0,32,0),wgr=1.18),'out'),
 (.540,mk(hip=(.01,.09,-.13),hr=(4,-22,1),sp=(2,-14,1),ch=(2,-14,2),hd=(-1,22,0),aR=(.12,.24,0,0),aL=(.11,-.24,.02,14),uR=(.72,.05,-.55),fR=(.75,.20,-.25),sw=(.75,.0,.20),uL=(.55,-.10,-.80),fL=(.50,.40,-.55),wgr=1.06)),
 (.72,I)]
H3=[(0,I),
 (.12,mk(hip=(0,-.08,-.22),hr=(8,-20,0),sp=(5,-10,0),ch=(4,-10,0),hd=(-6,18,0),aR=(.13,-.26,0,0),aL=(.12,.20,0,0),uR=(.60,.20,-.70),fR=(.55,.30,.55),sw=(.40,-.10,.92),uL=(.40,.60,-.60),fL=(.0,.85,.0),flug=(-14,-10,0,20,0),wgr=1.2),'out'),
 (.27,mk(hip=(0,.02,.09),hr=(-10,-16,0),sp=(-9,-8,0),ch=(-11,-8,0),hd=(8,10,0),aR=(.10,-.26,.16,50),aL=(.10,.12,.18,30),uR=(.38,-.05,1),fR=(.10,-.45,.90),sw=(.05,-.92,.25),ed=(0,.4,.9),uL=(.45,.75,.35),fL=(.10,.75,.65),clR=16,clL=8,flug=(44,26,0,-16,0),wgr=1.45,skirt=.8),'s'),
 (.345,mk(hip=(0,.05,.10),hr=(-13,-17,0),sp=(-11,-9,0),ch=(-13,-9,0),hd=(9,10,0),aR=(.10,-.28,.18,54),aL=(.10,.22,.16,10),uR=(.38,-.12,1),fR=(.10,-.58,.80),sw=(.04,-1,.02),ed=(0,.1,1),uL=(.45,.78,.38),fL=(.10,.72,.70),clR=17,clL=8,flug=(50,30,0,-18,0),wgr=1.5,skirt=.8),'lin'),
 (.385,mk(hip=(0,.10,-.04),hr=(4,-4,0),sp=(3,-2,0),ch=(2,-2,0),hd=(0,2,0),aR=(.12,-.38,.08,46),aL=(.10,.46,.05,-6),uR=(.28,.55,.85),fR=(.10,.55,.85),sw=(.04,.45,.95),ed=(0,1,-.4),uL=(.65,.20,-.30),fL=(.40,.60,.0),clR=10,flug=(10,0,0,10,0),wgr=1.45,skirt=.8),'in'),
 (.425,mk(hip=(0,.17,-.27),hr=(22,6,0),sp=(16,5,0),ch=(16,5,0),hd=(-14,-2,0),aR=(.13,-.44,.06,50),aL=(.12,.50,0,0),uR=(.12,.87,.48),fR=(.0,.90,.42),sw=(-.02,.72,.69),ed=(0,.69,-.72),uL=(.80,-.45,-.40),fL=(.65,.05,-.35),flug=(-24,-24,0,40,0),wgr=1.4,skirt=.85),'lin'),
 (.470,mk(hip=(0,.19,-.33),hr=(26,8,0),sp=(20,6,0),ch=(20,6,0),hd=(-20,-3,0),aR=(.13,-.46,.07,54),aL=(.12,.50,0,0),uR=(.10,.93,.36),fR=(-.02,.88,.48),sw=(-.03,.86,.52),ed=(0,.52,-.86),uL=(.82,-.50,-.35),fL=(.68,.0,-.30),flug=(-30,-28,0,46,0),wgr=1.4,skirt=.85),'out'),
 (.640,mk(hip=(0,.18,-.31),hr=(24,8,0),sp=(18,6,0),ch=(18,6,0),hd=(-18,-3,0),aR=(.13,-.46,.07,54),aL=(.12,.50,0,0),uR=(.10,.92,.32),fR=(-.02,.89,.45),sw=(-.03,.86,.52),ed=(0,.52,-.86),uL=(.80,-.45,-.40),fL=(.66,.05,-.35),flug=(-18,-18,0,34,0),wgr=1.3,skirt=.85),'lin'),
 (.800,mk(hip=(0,.09,-.17),hr=(11,3,0),sp=(8,2,0),ch=(8,2,0),hd=(-6,0,0),aR=(.12,-.24,.03,20),aL=(.11,.28,0,0),uR=(.22,.35,-.90),fR=(.15,.75,-.60),sw=(.08,.75,-.55),uL=(.50,-.05,-.85),fL=(.48,.45,-.55),wgr=1.1)),
 (1.0,I)]
def block(t):
    b=S(t); return mk(hip=(.0,-.02,-.075+.004*b),hr=(3,-14,0),sp=(3,-6,0),ch=(3+.5*b,-6,0),hd=(4,4,0),aR=(.12,-.24,.02,16),aL=(.09,.22,0,0),uR=(.5,-.45,-.8),fR=(.45,.5,-.75),sw=(.35,.75,-.35),
        uL=(.12,.62,-.72),fL=(-.55,.75,.30),shd=(1,.05,1,.04),wing=-6)
H0=block(0)
def rueck(t):
    k=math.exp(-5*t)*math.sin(min(1,t*7)*math.pi/2); return mix(H0,mk(H0,hip=(0,-.10,-.11),hr=(-7,-20,0),sp=(-5,-8,0),ch=(-5,-9,0),hd=(8,6,0),uL=(.2,.30,-.85),fL=(-.55,.62,.42),aR=(.13,-.34,.03,22),wing=-18),min(1,k*1.25))
# ---- Besondere Attacke (Taste E), Zeiten in Sekunden; die Drehung um die eigene Achse und der Weg kommen aus dem Spiel
ZW=dict(zwei=1,zl=1,sst=1,ed=(1,0,0))
LAD=mk(ZW,**{k:v for k,v in BASE.items() if k not in ('zwei','zl','sst','ed')})
def sp(**k): return mk(LAD,**k)
SA=[(0,idle(0)),
 (.17,mk(hip=(0,-.03,-.06),hr=(0,16,0),sp=(0,8,0),ch=(-3,10,0),hd=(2,-20,0),aR=(.11,-.18,0,0),aL=(.10,.16,0,0),uR=(.35,.45,-.8),fR=(.1,.8,.45),sw=(.05,.45,.9),uL=(.75,-.45,-.35),fL=(.10,-.75,.45),zwei=.55,griff=(.10,.30,-.16),sst=.62,flug=(8,4,0,0,0))),
 (.30,sp(hip=(0,-.01,-.05),hr=(-2,2,0),sp=(-3,0,0),ch=(-6,0,0),hd=(6,0,0),aR=(.11,-.16,0,0),aL=(.10,.13,0,0),griff=(-.01,.34,-.06),sw=(.0,.16,1),flug=(26,14,0,-8,0),wgr=1.15),'s'),
 (.46,sp(hip=(0,.0,-.03),hr=(-4,0,0),sp=(-4,0,0),ch=(-8,0,0),hd=(8,0,0),aR=(.11,-.16,0,6),aL=(.10,.13,0,0),griff=(-.01,.345,.03),sw=(.0,.06,1),flug=(40,26,0,-14,0),wgr=1.4),'s'),
 (.64,sp(hip=(0,-.10,-.17),hr=(10,-30,0),sp=(5,-13,0),ch=(4,-14,0),hd=(-4,44,0),aR=(.13,-.36,.02,20),aL=(.11,.30,0,0),griff=(.06,.21,-.27),sw=(-.62,.80,-.02),flug=(20,0,0,26,0),wgr=1.35,clR=6),'s'),
 (.70,sp(hip=(0,-.11,-.18),hr=(11,-31,0),sp=(5,-14,0),ch=(4,-15,0),hd=(-5,46,0),aR=(.13,-.36,.03,24),aL=(.11,.30,0,0),griff=(.06,.20,-.27),sw=(-.64,.78,-.02),flug=(14,-4,0,32,0),wgr=1.35,clR=6),'lin'),
 (.79,sp(hip=(0,.10,-.22),hr=(13,8,0),sp=(14,4,0),ch=(12,4,0),hd=(-8,-6,0),aR=(.09,-.56,.06,58),aL=(.09,.36,.03,-4),griff=(-.02,.42,.08),sw=(.0,1,.80),flug=(-14,-22,0,52,0),wgr=1.45,skirt=.25),'out'),
 (1.06,sp(hip=(0,.10,-.22),hr=(14,10,0),sp=(15,5,0),ch=(12,5,0),hd=(-8,-8,0),aR=(.09,-.58,.07,60),aL=(.09,.37,.03,-4),griff=(-.02,.43,.09),sw=(.0,1,.84),flug=(-18,-24,0,56,0),wgr=1.45,skirt=.25),'lin'),
 (1.17,sp(hip=(0,.02,-.17),hr=(8,-26,0),sp=(4,-18,0),ch=(3,-20,0),hd=(-4,38,0),aR=(.13,-.14,.0,0),aL=(.12,.24,0,0),griff=(.05,.35,-.13),sw=(.42,.90,.10),flug=(18,8,0,6,0),wgr=1.35),'s'),
 (1.36,sp(hip=(0,.0,-.12),hr=(5,6,0),sp=(4,8,0),ch=(3,8,0),hd=(-3,10,0),aR=(.12,-.26,.12,40),aL=(.07,.06,.02,14),griff=(-.01,.42,-.10),sw=(.05,1,.10),flug=(24,16,0,-12,0),wgr=1.45),'s'),
 (1.56,sp(hip=(0,.04,-.16),hr=(8,28,0),sp=(5,18,0),ch=(4,18,0),hd=(-5,-30,0),aR=(.14,.26,0,0),aL=(.14,-.22,.0,14),griff=(-.05,.36,-.16),sw=(-.45,.88,.02),flug=(18,10,0,4,0),wgr=1.3),'s'),
 (1.80,sp(hip=(0,.03,-.15),hr=(8,30,0),sp=(5,18,0),ch=(3,18,0),hd=(-3,-36,0),aR=(.14,.26,0,0),aL=(.14,-.22,.0,14),griff=(-.05,.33,-.22),sw=(-.42,.86,-.18),flug=(4,2,0,0,0),wgr=1.12),'out'),
 (1.98,mk(hip=(0,.0,-.07),hr=(2,14,0),sp=(0,6,0),ch=(-1,6,0),hd=(0,-12,0),aR=(.12,.06,0,0),aL=(.12,-.04,0,0),uR=(.4,.3,-.85),fR=(.35,.7,-.4),sw=(.2,.8,-.3),uL=(.8,-.15,-.5),fL=(.5,.0,-.6),zwei=.25,zl=0,griff=(.10,.28,-.30),sst=.25)),
 (2.15,mk(idle(0),sst=0))]
if True:
    fs_=keyed(SA)
    def spz(t): return fs_(t*2.15)
    neu('spezial',2.15,spz,0); print('REICHWEITE',len(FEHL),max(FEHL or [0]))
    # Sturz aus der Luft: Schwert hoch, dann senkrecht nach unten; danach Aufprall und Drehung
    LB=dict(aR=(.08,-.20,.26,46),aL=(.08,-.02,.34,34))
    ST=[(0,mk(idle(0),aR=(.07,-.10,.20,34),aL=(.06,-.30,.15,52))),
     (.13,mk(SA[1][1],**LB)),
     (.30,sp(hip=(0,0,.04),hr=(-12,0,0),sp=(-10,0,0),ch=(-12,0,0),hd=(14,0,0),griff=(-.01,.28,.16),sw=(.0,-.45,.90),flug=(52,30,0,-18,0),wgr=1.5,skirt=.7,clR=12,clL=12,**LB),'s'),
     (.38,sp(hip=(0,0,.05),hr=(-15,0,0),sp=(-12,0,0),ch=(-14,0,0),hd=(18,0,0),griff=(-.01,.26,.20),sw=(.0,-.60,.80),flug=(58,34,0,-20,0),wgr=1.55,skirt=.7,clR=14,clL=14,**LB),'lin'),
     (.47,sp(hip=(0,.02,.0),hr=(20,0,0),sp=(10,0,0),ch=(10,0,0),hd=(16,0,0),griff=(-.01,.30,-.30),sw=(.0,.42,-.92),aR=(.07,-.46,.46,72),aL=(.07,-.20,.40,52),flug=(66,44,0,20,0),wgr=1.35,skirt=.35),'s'),
     (1.6,sp(hip=(0,.02,.0),hr=(22,0,0),sp=(11,0,0),ch=(11,0,0),hd=(16,0,0),griff=(-.01,.30,-.31),sw=(.0,.45,-.92),aR=(.07,-.48,.47,74),aL=(.07,-.22,.41,54),flug=(70,48,0,24,0),wgr=1.35,skirt=.35),'lin')]
    fst=keyed(ST); neu('sturz',1.6,lambda t:fst(t*1.6),0)
    AP=[(0,sp(hip=(0,.0,-.36),hr=(26,0,0),sp=(18,0,0),ch=(16,0,0),hd=(-8,0,0),griff=(-.01,.34,-.34),sw=(.0,.50,-.85),aR=(.14,-.34,.06,56),aL=(.13,.26,0,0),flug=(50,30,0,10,0),wgr=1.45,skirt=.8)),
        (.07,sp(hip=(0,.0,-.44),hr=(30,0,0),sp=(20,0,0),ch=(18,0,0),hd=(-14,0,0),griff=(-.01,.34,-.37),sw=(.0,.55,-.82),aR=(.14,-.36,.06,60),aL=(.13,.28,0,0),flug=(-10,-10,0,20,0),wgr=1.4,skirt=.8),'out')]+[(k[0]-1.02+.06,)+tuple(k[1:]) for k in SA if k[0]>=1.17]
    fap=keyed(AP); neu('aufprall',AP[-1][0],lambda t:fap(t*AP[-1][0]),0); print('REICHWEITE2',len(FEHL),max(FEHL or [0]))
# ---- Ult (Taste Q): Schwert in den Himmel, schweben, Befehl zum Pfeilhagel, Schlag nach unten, landen
if True:
    UL=dict(aR=(.06,-.06,.13,42),aL=(.065,-.20,.25,56))
    H1_=mk(hip=(0,0,.05),hr=(-7,0,0),sp=(-6,0,0),ch=(-9,0,0),hd=(-16,0,0),uR=(.30,.10,1),fR=(-.04,.20,1),sw=(.0,.42,1),ed=(1,0,0),uL=(.95,-.28,-.05),fL=(.9,-.05,.35),flug=(58,34,0,-18,0),wgr=1.65,skirt=.6,clR=14,clL=6,**UL)
    H2_=mk(H1_,sw=(.0,.34,1),hip=(0,0,.065),hr=(-5,0,0),ch=(-7,0,0),hd=(-13,0,0),uL=(.95,-.20,.05),fL=(.9,.05,.45),flug=(46,24,0,-10,0),aL=(.065,-.18,.23,52))
    UA=[(0,idle(0)),
     (.24,mk(hip=(0,.02,-.17),hr=(12,10,0),sp=(9,6,0),ch=(9,8,0),hd=(-4,-10,0),aR=(.12,-.13,0,0),aL=(.11,.15,0,0),uR=(.30,.20,-.92),fR=(-.10,.72,-.55),sw=(-.35,.62,-.60),uL=(.55,-.15,-.8),fL=(.25,.55,-.5),flug=(-22,-18,0,22,0),wgr=1.05)),
     (.56,mk(H1_,sw=(.0,.55,1),hr=(-11,0,0),ch=(-13,0,0),hd=(-20,0,0),uL=(.8,-.30,-.45),fL=(.75,.0,-.10),flug=(40,20,0,-6,0),wgr=1.4),'s'),
     (.90,mk(H1_,sw=(.0,-.12,1),hr=(2,0,0),sp=(3,0,0),ch=(4,0,0),hd=(-6,0,0),uL=(.6,.25,-.5),fL=(-.1,.8,.1),flug=(8,-10,0,20,0),wgr=1.35),'s'),
     (1.02,mk(H1_,sw=(.0,.75,1),hr=(-13,0,0),sp=(-10,0,0),ch=(-15,0,0),hd=(-22,0,0),uL=(1,-.42,.05),fL=(.95,-.25,.35),flug=(70,42,0,-26,0),wgr=1.75),'out'),
     (1.30,H1_,'s'),(4.00,H1_,'lin'),
     (4.16,mk(H1_,hr=(-13,-6,0),sp=(-10,-4,0),ch=(-14,-5,0),hd=(-8,6,0),uR=(.36,-.10,1),fR=(.08,-.40,.95),sw=(.04,-.55,.75),flug=(66,40,0,-28,0)),'s'),
     (4.30,mk(H1_,hip=(0,.04,.0),hr=(15,8,0),sp=(12,5,0),ch=(12,6,0),hd=(2,-4,0),uR=(.12,.95,.0),fR=(-.06,1,-.22),sw=(-.04,.88,-.52),ed=(1,0,0),uL=(.65,-.55,-.45),fL=(.7,-.5,-.2),flug=(-16,-22,0,36,0),wgr=1.55),'out'),
     (4.62,mk(H1_,hip=(0,.03,.01),hr=(12,8,0),sp=(10,5,0),ch=(10,6,0),hd=(0,-4,0),uR=(.14,.92,-.10),fR=(-.04,1,-.30),sw=(-.04,.82,-.60),uL=(.65,-.50,-.5),fL=(.7,-.35,-.25),flug=(4,-6,0,20,0),wgr=1.5),'s'),
     (5.15,mk(hip=(0,0,-.10),hr=(2,8,0),sp=(1,4,0),ch=(-3,4,0),hd=(-4,-6,0),aR=(.12,-.10,0,0),aL=(.11,.13,0,0),uR=(.55,.10,-.85),fR=(.45,.40,-.75),sw=(.35,.55,-.70),uL=(.60,-.05,-.8),fL=(.5,.35,-.55),flug=(24,14,0,-6,0),wgr=1.25),'s'),
     (5.70,mk(idle(0)))]
    fu_=keyed(UA)
    def ult(t):
        s=t*5.70
        return mix(H1_,H2_,(.5-.5*math.cos((s-1.30)/2.70*2*math.pi*2))) if 1.30<=s<=4.00 else fu_(s)
    neu('ult',5.70,ult,0)
neu('block',2.0,block,1); neu('blockhit',.42,rueck,0)
neu('idle',3.0,idle,1); neu('walk',1.0,walk,1); neu('run',.60,run,1); neu('air',1.0,air,1); neu('fly',1.15,fly,1); neu('glide',2.4,glide,1)
for n_,H_,d_ in (('attack1',H1,.74),('attack2',H2,.72),('attack3',H3,1.0)):
    f_=keyed(H_); neu(n_,d_,(lambda f,d:(lambda t:f(t*d)))(f_,d_),0)
neu('fluegel',2.0,klapp,0); neu('hit',.42,treffer,0); neu('death',1.7,ende,0)
bpy.ops.wm.save_as_mainfile(filepath=W+'daemon_anim.blend',compress=True); print('ANIMATIONEN',[t.name for t in ao.animation_data.nla_tracks])
