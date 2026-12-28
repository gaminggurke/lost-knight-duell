# Stoffberechnung fuer Umhang und Schleppe (numpy). Bewusst einfach, damit sie 1:1 nach GDScript uebertragen werden kann:
# Punkte mit Geschwindigkeit, Abstandsregeln, Luftwiderstand quer zum Stoff, Koerper als Kapseln.
import numpy as np
class Tuch:
    def __init__(s): s.p=np.zeros((0,3)); s.fest=np.zeros(0,bool); s.netze=[]; s.reg=[]
    def netz(s,P,fest,dehn_u=1.0,ring=None,falt=.35):
        """P: (NU,NV,3) Ruhelage, erste Reihe j=0 fest. gueltig: ring = Maske (NU,NV). Gibt den Startindex zurueck."""
        NU,NV=P.shape[:2]; st=len(s.p); ok=np.ones((NU,NV),bool) if ring is None else ring; s.p=np.concatenate([s.p,P.reshape(-1,3)]); s.fest=np.r_[s.fest,(fest|~ok).ravel()]; s.netze.append((st,NU,NV,ok))
        I=lambda i,j: st+i*NV+j
        def add(a,b,k,lo,hi):
            if ok[a] and ok[b]: s.reg.append((I(*a),I(*b),float(np.linalg.norm(P[a]-P[b])),k,lo,hi))
        for i in range(NU):
            for j in range(NV):
                if j+1<NV: add((i,j),(i,j+1),1.0,1,1)                 # Laenge bleibt
                if i+1<NU: add((i,j),(i+1,j),1.0,falt,dehn_u)           # Breite darf Falten werfen
                if i+1<NU and j+1<NV: add((i,j),(i+1,j+1),.5,.5,1.03); add((i+1,j),(i,j+1),.5,.5,1.03)
                if j+2<NV: add((i,j),(i,j+2),.12,.90,1.0)              # Biegesteife
                if i+2<NU: add((i,j),(i+2,j),.05,.80,1.0)
        return st
    def fertig(s):
        r=s.reg; frei=[]; farbe=[]
        for a,b,*_ in r: # Regeln in Gruppen ohne gemeinsame Punkte
            c=0
            while c<len(frei) and (a in frei[c] or b in frei[c]): c+=1
            if c==len(frei): frei.append(set())
            frei[c]|={a,b}; farbe.append(c)
        farbe=np.array(farbe); R=np.array(r); s.gr=[]
        for c in range(len(frei)):
            q=R[farbe==c]; a,b=q[:,0].astype(int),q[:,1].astype(int); wa,wb=(~s.fest[a]).astype(float),(~s.fest[b]).astype(float); w=np.maximum(wa+wb,1e-9); s.gr.append((a,b,q[:,2]*q[:,4],q[:,2]*q[:,5],(q[:,3]*wa/w)[:,None],(q[:,3]*wb/w)[:,None]))
        s.v=np.zeros_like(s.p); s.n=np.zeros_like(s.p); s.frei=~s.fest; s.normal()
    def normal(s):
        for st,NU,NV,ok in s.netze:
            P=s.p[st:st+NU*NV].reshape(NU,NV,3); du=np.gradient(P,axis=0); dv=np.gradient(P,axis=1); n=np.cross(du,dv); s.n[st:st+NU*NV]=(n/np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-9)).reshape(-1,3)
    def schritt(s,dt,fest_ziel,wind,luft,schwer,kapseln,fuehr=None,boden=.012,runden=5):
        """fest_ziel: Lage der festen Punkte, wind(p)->Geschwindigkeit, luft: (quer, laengs), fuehr: (Ziel, Staerke je s)"""
        F=s.frei; rel=wind(s.p)-s.v; vn=(rel*s.n).sum(1,keepdims=True)*s.n; a=luft[0]*vn+luft[1]*(rel-vn); a[:,2]-=schwer; s.v[F]+=a[F]*dt; alt=s.p.copy(); s.p[F]+=s.v[F]*dt; s.p[~F]=fest_ziel[~F]
        if fuehr is not None: k=1-np.exp(-fuehr[1]*dt); s.p[F]+=((fuehr[0]-s.p)*k[:,None])[F]
        for it in range(runden):
            for A,B,lo,hi,ka,kb in s.gr:
                d=s.p[B]-s.p[A]; l=np.sqrt((d*d).sum(1)); f=np.where(l>hi,l-hi,np.where(l<lo,l-lo,0))/np.maximum(l,1e-9); d*=f[:,None]; s.p[A]+=d*ka; s.p[B]-=d*kb
            if it>=runden-2:
                for a_,b_,r,mask in kapseln:
                    q=b_-a_; t=np.clip(((s.p-a_)@q)/max(q@q,1e-9),0,1); d=s.p-a_-t[:,None]*q; l=np.sqrt((d*d).sum(1)); m=(l<r)&F&mask; s.p[m]+=d[m]*((r-l[m])/np.maximum(l[m],1e-6))[:,None]
                m=F&(s.p[:,2]<boden); s.p[m,2]=boden
        s.v=(s.p-alt)/dt; l=np.sqrt((s.v**2).sum(1,keepdims=True)); s.v*=np.minimum(1,9/np.maximum(l,1e-6)); s.v*=np.exp(-.5*dt); s.normal()
    def rahmen(s,k):
        """Lage und Drehung je Punkt des Netzes k: y = Laenge abwaerts, z = Stoffnormale"""
        st,NU,NV,ok=s.netze[k]; P=s.p[st:st+NU*NV].reshape(NU,NV,3); y=np.gradient(P,axis=1); y/=np.maximum(np.linalg.norm(y,axis=2,keepdims=True),1e-9); z=s.n[st:st+NU*NV].reshape(NU,NV,3); z=z-y*(z*y).sum(2,keepdims=True); z/=np.maximum(np.linalg.norm(z,axis=2,keepdims=True),1e-9); x=np.cross(y,z); return P.copy(),np.stack([x,y,z],3)