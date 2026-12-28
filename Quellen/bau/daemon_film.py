# Vorschaufilm mit gerechnetem Stoff. Aufruf: blender -b --python daemon_film.py -- <work> <ordner fuer einzelbilder> [jedes n-te Bild]
import bpy, sys, os, math, json, time, numpy as np
from mathutils import Vector, Matrix
A_=sys.argv[sys.argv.index('--')+1:]; W,ZIEL=A_[0]+'/',A_[1]+'/'; JEDES=int(A_[2]) if len(A_)>2 else 1; NAH=[tuple(float(v) for v in q.split(':')) for q in A_[3].split(',')] if len(A_)>3 and A_[3]!='-' else None # Nahaufnahmen Bild:Grad:Abstand:Hoehe
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from daemon_tuch import Tuch
bpy.ops.wm.open_mainfile(filepath=W+'daemon_anim.blend'); sc=bpy.context.scene; ao=bpy.data.objects['Skelett']; tr=ao.animation_data.nla_tracks; INFO=json.load(open(W+'umhang.json')); CU,CV=INFO['CU'],INFO['CV']; UML=1.22
netze=[o for o in bpy.data.objects if o.type=='MESH']
def mods(an):
    for o in netze:
        for m in o.modifiers: m.show_viewport=an
LEN={t.name:int(t.strips[0].frame_end) for t in tr}; cache={}; mods(False)
KOER=[b.name for b in ao.pose.bones if not (b.name.startswith('rock') or (b.name.startswith('wing') and '_' in b.name))]
def hol(n,sek):
    f=int(sek*120)%LEN[n]
    if (n,f) not in cache:
        for t in tr: t.mute=t.name!=n
        sc.frame_set(f); cache[n,f]={b:(ao.pose.bones[b].location.copy(),ao.pose.bones[b].rotation_quaternion.copy(),ao.pose.bones[b].scale.copy()) for b in KOER}
    return cache[n,f]
# Ablauf: Animation, von, bis, Fahrtwind, Boeen
AB=[('idle',0,1.4,0,.25),('run',1.4,3.2,4.6,.8),('air',3.2,3.7,3.0,1.0),('fly',3.7,8.0,3.4,1.5),('glide',8.0,10.6,5.2,1.7),('air',10.6,11.0,2.0,1.0),('idle',11.0,12.6,0,.3)]; KAMPF=[('idle',0,1.0,0,.25),('block',1.0,2.0,0,.25),('blockhit',2.0,2.42,0,.3),('block',2.42,2.9,0,.25),('attack1',2.9,3.64,0,.3),('attack2',3.64,4.36,0,.3),('attack3',4.36,5.36,0,.4),('idle',5.36,6.0,0,.3),('spezial',6.0,8.15,.8,.5),('idle',8.15,8.9,0,.3),('ult',8.9,14.6,.5,.9),('idle',14.6,15.4,0,.3)]
if len(A_)>4 and A_[4]=='kampf': AB=KAMPF
FPS=60; UE=.12 if AB is KAMPF else .5; T=AB[-1][2]; N=int(T*FPS); s_=lambda x:max(0,min(1,x))**2*(3-2*max(0,min(1,x)))
plan=[]
for i in range(N):
    t=i/FPS; k=[j for j,a in enumerate(AB) if a[1]<=t+1e-9<a[2]+1e-6][0]; n,a,e,w,bo=AB[k]; m=s_((t-a)/UE) if k else 1; A=hol(n,t-a); Bv=hol(AB[k-1][0],t-AB[k-1][1]) if m<1 else None
    if Bv: A={b:(Bv[b][0].lerp(A[b][0],m),Bv[b][1].slerp(A[b][1],m),Bv[b][2].lerp(A[b][2],m)) for b in KOER}; w=AB[k-1][3]*(1-m)+w*m; bo=AB[k-1][4]*(1-m)+bo*m
    if AB is KAMPF: plan.append((t,A,w,bo,Matrix())); continue
    hoch=1.0*(s_((t-3.25)/1.5)-s_((t-9.9)/1.2)); gier=math.radians(38*math.sin((t-4.2)*1.5)*s_((t-4.2)/.8)*(1-s_((t-9.3)/1.0))); kipp=math.radians(12*math.cos((t-4.2)*1.5)*s_((t-4.2)/.8)*(1-s_((t-9.3)/1.0)))
    plan.append((t,A,w,bo,Matrix.Translation((0,0,hoch))@Matrix.Rotation(gier,4,'Z')@Matrix.Rotation(kipp,4,'Y')))
for t in tr: t.mute=True
sc.frame_set(0); RB={b.name:np.array(b.matrix_local) for b in ao.data.bones}; HD={b.name:np.array(b.head_local) for b in ao.data.bones}; TL={b.name:np.array(b.tail_local) for b in ao.data.bones}; IR={n:np.linalg.inv(m) for n,m in RB.items()}
# --- Stoffnetze aus der Ruhelage
tu=Tuch(); OB={s:np.array(INFO['oben'][s]) for s in 'RL'}; BIND=[]
for s in 'RL':
    P=np.array([[HD[f'wing{s}{i}_{j}'] for j in range(CV)] for i in range(CU)]); BIND.append(P); tu.netz(P,np.tile(np.arange(CV)==0,(CU,1)),1.0)
RL_=INFO['rock']; NVr=max(RL_)
def rocknetz(ks):
    P=np.zeros((len(ks),NVr,3)); ok=np.zeros((len(ks),NVr),bool)
    for a,k in enumerate(ks):
        n=RL_[k]; p=[HD[f'rock{k}_{j}'] for j in range(n-1)]+[TL[f'rock{k}_{n-2}']]
        for j in range(NVr): P[a,j]=p[j] if j<n else 2*P[a,j-1]-P[a,j-2]; ok[a,j]=j<n
    BIND.append(P); tu.netz(P,np.tile(np.arange(NVr)==0,(len(ks),1)),1.06,ok,.72); return ks
SCHURZ=rocknetz([1,2]); SCHLEPPE=rocknetz(list(range(3,16)))
# Rahmen der Ruhelage
tu.fertig(); REST=[tu.rahmen(k)[1] for k in range(4)]; nU=2*CU*CV; istU=np.arange(len(tu.p))<nU
def fk(A,Mw):
    for b in KOER: q=ao.pose.bones[b]; q.location,q.rotation_quaternion,q.scale=A[b]
    bpy.context.view_layer.update(); M=np.array(Mw); return {b:M@np.array(ao.pose.bones[b].matrix) for b in KOER}
def tf(PM,b,p): p=np.asarray(p,float); D=PM[b]@IR[b]; return p@D[:3,:3].T+D[:3,3]
def ziele(PM):
    Z=tu.p.copy(); G=np.zeros_like(Z); S=np.zeros(len(Z))
    for k,s in enumerate('RL'):
        st=tu.netze[k][0]; ob=tf(PM,'upperarm'+s,OB[s]); idx=st+np.arange(CU)*CV; Z[idx]=ob; w1=PM['wing%s1'%s]; auf=max(0,min(1,(np.linalg.norm(w1[:3,0])-1)/.30)); w2=PM['wing%s2'%s]; d0=w2[:3,1]/np.linalg.norm(w2[:3,1]); sg=-1 if s=='R' else 1
        g=PM['wing%s1'%s][:3,:3]@np.linalg.inv(RB['wing%s1'%s][:3,:3]); g/=np.linalg.norm(g[:,0]); d1=g@np.array([sg*.62,.62,-.55]); d1/=np.linalg.norm(d1); om=math.acos(max(-1,min(1,float(d0@d1)))); v=np.arange(CV)/(CV-1)
        for i in range(CU):
            q=i/(CU-1); d=(math.sin((1-q)*om)*d0+math.sin(q*om)*d1)/max(math.sin(om),1e-4); d/=np.linalg.norm(d); h=g@np.array([sg*(.30-.22*q),.12+.20*q,-.93]); h/=np.linalg.norm(h); G[idx[i]+np.arange(CV)]=ob[i]+(d*auf+h*(1-auf))*(UML*v)[:,None]; S[idx[i]+np.arange(CV)]=auf*(26*math.exp(-1.5*i)*np.clip(1-1.05*v,.05,1)+.9*(1-.6*v))+(1-auf)*3.0*(1-.7*v)
    for k in (2,3):
        st,NU,NV,ok=tu.netze[k]; Pb=BIND[k]; Z[st+np.arange(NU)*NV]=tf(PM,'hips',Pb[:,0]); p=tu.p[st:st+NU*NV].reshape(NU,NV,3); G[st:st+NU*NV]=tf(PM,'hips',Pb.reshape(-1,3)); S[st:st+NU*NV]=np.tile(np.array([0,45,22,9,3]+[0]*20)[:NV],NU)
        for a in range(NU):
            for j in range(2,NV):
                if not ok[a,j]: p[a,j]=2*p[a,j-1]-p[a,j-2]; Z[st+a*NV+j]=p[a,j]
    return Z,G,S
def kapseln(PM):
    h=lambda b:PM[b][:3,3]; t=lambda b:tf(PM,b,TL[b]); al=np.ones(len(tu.p),bool); K=[]
    for s in 'RL': K+=[(h('thigh'+s),h('shin'+s),.090,al),(h('shin'+s),h('foot'+s),.066,al),(h('upperarm'+s),h('forearm'+s),.050,istU),(h('forearm'+s),h('hand'+s),.048,istU)]
    return K+[(h('thighR'),h('thighL'),.125,al),(h('hips'),h('chest'),.115,al),(h('chest'),h('neck'),.13,istU)]
def wind(t,w,bo,Mw):
    vor=np.array(Mw)[:3,:3]@np.array([0,1,0])
    def f(p):
        a=np.sin(2.1*p[:,0]+3.0*p[:,2]-7.3*t)+.6*np.sin(5.2*p[:,2]+2.2*p[:,1]-12.1*t+1.3); b=np.sin(3.3*p[:,1]-2.4*p[:,2]+5.9*t+.7)+.5*np.sin(6.1*p[:,0]+10.3*t); c=np.sin(2.7*p[:,0]-3.9*p[:,1]-6.7*t+2.1)
        return vor[None]*(w*(1+.12*math.sin(2.3*t)))+bo*np.stack([.75*a,.55*b,.45*c],1)
    return f
UNT=5; dt=1/FPS/UNT; t0=time.time(); mem=[]
PM=fk(plan[0][1],plan[0][4])
# Start: Umhang haengt gefaltet nach unten
for k,s in enumerate('RL'):
    st=tu.netze[k][0]; ob=tf(PM,'upperarm'+s,OB[s]); v=np.arange(CV)/(CV-1); sg=-1 if s=='R' else 1
    for i in range(CU): tu.p[st+i*CV+np.arange(CV)]=ob[i]+np.stack([sg*.16*v,(.10+.05*(-1)**i)*v,-UML*.97*v],1)
for k in (2,3): st,NU,NV,ok=tu.netze[k]; tu.p[st:st+NU*NV]=tf(PM,'hips',BIND[k].reshape(-1,3))
VOR=90
for i in range(-VOR,N):
    t,A,w,bo,Mw=plan[max(i,0)]; P1=PM if i<0 else fk(A,Mw); Z0,_,_=ziele(PM); Z1,G,S=ziele(P1); K0=kapseln(PM); K1=kapseln(P1)
    for u in range(UNT):
        f=(u+1)/UNT; Kp=[(a[0]*(1-f)+b[0]*f,a[1]*(1-f)+b[1]*f,a[2],a[3]) for a,b in zip(K0,K1)]; tu.schritt(dt,Z0*(1-f)+Z1*f,wind(i/FPS+u*dt,w,bo,Mw),(4.2,.5),6.5,Kp,(G,S))
    PM=P1
    if i>=0 and i%2==0 and (i//2)%JEDES==0: mem.append((i,[tu.rahmen(k) for k in range(4)]))
d=[abs(np.linalg.norm(tu.p[A]-tu.p[B],axis=1)/hi-1).max() for A,B,lo,hi,_,_ in tu.gr if (lo==hi).any()]; print('GERECHNET',round(time.time()-t0,1),'s Punkte',len(tu.p),'Regeln',len(tu.reg),'Gruppen',len(tu.gr),'nan',bool(np.isnan(tu.p).any()))
Q=np.array([np.concatenate([r[0].reshape(-1,3) for r in m[1][:2]]) for m in mem]); ac=np.linalg.norm(Q[2:]-2*Q[1:-1]+Q[:-2],axis=2) if len(Q)>2 else np.zeros((1,1)); print('RUCKELN mittel %.4f, 99%% %.4f, max %.4f m (Bild %d)'%(ac.mean(),np.quantile(ac,.99),ac.max(),ac.max(1).argmax()))
# --- Bilder
mods(True); sc.render.engine='BLENDER_WORKBENCH'; sh=sc.display.shading; sh.color_type='TEXTURE'; sh.light='STUDIO'; sh.show_backface_culling=True; sh.show_cavity=True; sh.background_type='WORLD'; sc.view_settings.view_transform='Standard'; sc.view_settings.exposure=.7
sc.world=bpy.data.worlds.new('w3'); sc.world.color=(.42,.42,.48); cam=bpy.data.cameras.new('c'); cc=bpy.data.objects.new('c',cam); sc.collection.objects.link(cc); sc.camera=cc; cam.lens=50; sc.render.resolution_x=1280; sc.render.resolution_y=720; sc.render.image_settings.file_format='JPEG'; sc.render.image_settings.quality=93
def setz(b,M,PA): # M in Skelettraum
    pb=ao.pose.bones[b]; p=pb.parent.name; L=IR[b]@RB[p]@np.linalg.inv(PA[p])@M; pb.matrix_basis=Matrix(L.tolist()); PA[b]=M
for nr,(i,rah) in ([(n_,mem[int(q[0])]) for n_,q in enumerate(NAH)] if NAH else enumerate(mem)):
    t,A,w,bo,Mw=plan[i]; Mi=np.linalg.inv(np.array(Mw)); ao.matrix_world=Matrix()
    for b in KOER: q=ao.pose.bones[b]; q.location,q.rotation_quaternion,q.scale=A[b]
    bpy.context.view_layer.update(); PA={b:np.array(ao.pose.bones[b].matrix) for b in KOER}
    def mat(k,a,j,b,kopf):
        P,R=rah[k]; D=Mi[:3,:3]@R[a,j]@REST[k][a,j].T; M=np.eye(4); M[:3,:3]=D@RB[b][:3,:3]; M[:3,3]=Mi[:3,:3]@P[a,j]+Mi[:3,3]; return M
    for k,s in enumerate('RL'):
        for a in range(CU):
            for j in range(CV): b=f'wing{s}{a}_{j}'; setz(b,mat(k,a,j,b,0),PA)
    for k,ks in ((2,SCHURZ),(3,SCHLEPPE)):
        for a,kk in enumerate(ks):
            for j in range(RL_[kk]-1): b=f'rock{kk}_{j}'; setz(b,mat(k,a,j,b,0),PA)
    zw=AB is KAMPF and 6.17<t<8.0
    for nm,v in (('HandL',not zw),('FaustL',zw)): bpy.data.objects[nm].hide_render=not v
    ao.matrix_world=Mw; w_=math.radians((38*math.sin(t*.55) if AB is KAMPF else -28+ 390*s_((t-1.0)/11.0))); z=1.0+Mw.translation.z*.97; d=Vector((math.sin(w_),-math.cos(w_),.10)); cc.location=Vector((0,.12,z))+d*6.5; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    if NAH: q=NAH[nr]; w_=math.radians(q[1]); d=Mw.to_3x3()@Vector((math.sin(w_),-math.cos(w_),.05)); cc.location=Mw@Vector((0,-.05,q[3]))+d*q[2]; cc.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    sc.render.filepath=ZIEL+'f%04d.jpg'%nr; bpy.ops.render.render(write_still=True)