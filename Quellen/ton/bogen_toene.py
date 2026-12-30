# Toene der Bogenschuetzinnen aus echten CC0-Aufnahmen (USC "SSE Library" und "Red Library", archive.org, siehe roh_laden.sh)
# Aufruf ueber Quellen/ton/bogen_bauen.sh (laeuft mit Blenders Python, das numpy mitbringt)
import numpy as np, wave, os
R=os.path.dirname(os.path.abspath(__file__))+'/'
SR=44100; rng=np.random.default_rng(11)
def L(n,a=0,b=None):
    x=np.fromfile(R+'an/'+n+'.f32',np.float32).astype(float); return x[max(0,int(a*SR)):None if b is None else int(b*SR)].copy()
def tempo(x,p):  # p>1: hoeher und kuerzer
    return np.interp(np.arange(0,len(x)-1,p),np.arange(len(x)),x)
def fil(x,lo=None,hi=None):
    n=len(x); m=n+4096; X=np.fft.rfft(x,m); f=np.fft.rfftfreq(m,1/SR)
    if hi: X/=np.sqrt(1+(f/hi)**4)
    if lo: X*=(f/lo)**2/np.sqrt(1+(f/lo)**4)
    return np.fft.irfft(X,m)[:n]
def aus(x,ein=.004,aus_=.03):
    x=x.copy(); a=max(1,min(len(x),int(ein*SR))); b=min(len(x),max(1,int(aus_*SR))); x[:a]*=np.linspace(0,1,a); x[-b:]*=np.linspace(1,0,b); return x
def lau(x,db=-14,w=.06):
    h=int(w*SR); c=np.cumsum(np.r_[0,x**2]); r=np.sqrt(max((c[h:]-c[:-h]).max()/h if len(x)>h else (x**2).mean(),1e-12)); return x*10**(db/20)/r
def mix(*t):  # (klang, zeit, db)
    n=max(int(z*SR)+len(x) for x,z,_ in t); o=np.zeros(n)
    for x,z,d in t: i=int(z*SR); o[i:i+len(x)]+=lau(x,-14+d)
    return o
def hall(x,s=1.0,nass=.2,tief=5000):
    n=int(s*SR); ir=rng.normal(size=n)*np.exp(-6*np.arange(n)/n); ir[:int(.012*SR)]=0; ir=fil(ir,150,tief); ir/=np.sqrt((ir**2).sum()); m=len(x)+n
    return np.r_[x,np.zeros(n)]+nass*np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(ir,m),m)[:m]
def raus(n,x,db=-14,ein=.003,aus_=.04):
    y=lau(aus(x,ein,aus_),db); y=np.where(abs(y)>.6,np.sign(y)*(.6+.38*np.tanh((abs(y)-.6)/.38)),y)
    w=wave.open(R+'wav/'+n+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(y,-1,1)*32767).astype('<i2').tobytes()); w.close()
    h=int(.005*SR); m=len(y)//h; e=(y[:m*h].reshape(m,h)**2).mean(1)
    print('TON %-18s %.2fs spitze %.2f bei %.3fs'%(n,len(y)/SR,abs(y).max(),np.argmax(e)*h/SR))
def einsatz(n,a,b,lo=None,hi=None):
    # Zeitpunkt des steilsten Anstiegs (2-ms-Huellkurve) in [a, b], nur in den lauten Teilen
    x=L(n,a,b)
    if lo or hi: x=fil(x,lo,hi)
    h=int(.002*SR); m=len(x)//h; e=20*np.log10(np.sqrt((x[:m*h].reshape(m,h)**2).mean(1))+1e-9)
    d=np.array([(e[i]-e[max(0,i-8):i].min()) if i>0 and e[i]>e.max()-25 else 0.0 for i in range(m)])
    return a+np.argmax(d)*h/SR
def spitze(n,a,b):  # Zeit der lautesten Stelle (5 ms)
    x=L(n,a,b); h=int(.005*SR); m=len(x)//h; e=(x[:m*h].reshape(m,h)**2).mean(1); return a+np.argmax(e)*h/SR
def ab(n,t,lang,lo=None,hi=None): return fil(L(n,t,t+lang),lo,hi)

# --- Spannen: leichtes Holzknarren (Red Library R22-34), hoeher und kurz, wird lauter, je weiter sie zieht
def spann(n,a,b,p,lang):
    y=fil(tempo(L(n,a,b),p),600,7500)[:int(lang*SR)]
    return y*np.linspace(0.6,1.0,len(y))
raus('bogen_spannen1',spann('knarren_leicht',0.80,1.60,1.25,0.60),ein=.03,aus_=.12)
raus('bogen_spannen2',spann('knarren_leicht',27.08,27.75,1.10,0.60),ein=.03,aus_=.12)
raus('bogen_spannen3',spann('knarren_holz',0.20,1.62,1.60,0.60),ein=.03,aus_=.12)

# --- Abschuss: echter Bogenschuss (SSE Weapons, Arrow), dazu die gezupfte Sehne (Red Library R25-12) und ein kurzes Pfeil-Zischen
rel=[spitze('bogen_schiessen',t-.06,t+.15) for t in (10.24,14.30,19.42,22.92)]
zupf=[spitze('bogen_gezupft',t-.15,t+.30) for t in (9.67,13.39,17.39,38.64)]
wv=[spitze('pfeil_vorbei',a,b) for a,b in ((0.27,0.68),(1.27,1.75),(2.50,2.83),(3.56,3.94),(4.83,5.22))]
print('ZEITEN abschuss', ['%.3f'%t for t in rel], 'zupfen', ['%.3f'%t for t in zupf], 'vorbei', ['%.3f'%t for t in wv])
for i in range(4):
    a=aus(ab('bogen_schiessen',rel[i]-.008,.42,45),.002,.16)
    z=aus(tempo(ab('bogen_gezupft',zupf[i]-.006,.37,80,9000),1.12),.002,.12)
    w=aus(ab('pfeil_vorbei',wv[i]-.03,.22,1500),.02,.12)
    raus('bogen_schuss%d'%(i+1),mix((a,0,0),(z,0,-5),(w,.01,-13)),ein=.001,aus_=.10)

# --- Pfeil in Wand oder Boden: Pfeil in Holz (SSE Weapons, Arrow)
wand=[einsatz('pfeil_weichholz',0.0,0.25),einsatz('pfeil_weichholz',0.48,0.72),einsatz('pfeil_pfosten',0.45,0.75),einsatz('pfeil_hartholz',0.21,0.45,None,2500)]
quellen=['pfeil_weichholz','pfeil_weichholz','pfeil_pfosten','pfeil_hartholz']
print('ZEITEN wand', ['%.3f'%t for t in wand])
for i in range(4):
    raus('pfeil_wand%d'%(i+1),aus(ab(quellen[i],wand[i]-.004,.40,90),.001,.2),ein=.001,aus_=.15)

# --- Pfeil im Koerper: "Shooting person with arrow" (SSE Weapons, Arrow), der dumpfe Teil
kt=[einsatz('pfeil_person',a,b,None,600) for a,b in ((1.00,1.22),(2.40,2.66),(4.56,4.82),(7.58,7.86))]
print('ZEITEN koerper', ['%.3f'%t for t in kt])
koerper=[aus(ab('pfeil_person',t-.01,.33,55,10000),.002,.15) for t in kt]
for i,k in enumerate(koerper): raus('pfeil_koerper%d'%(i+1),k,ein=.001,aus_=.12)
# Kopf: derselbe Treffer etwas hoeher, mit dem harten Knacken vom Holz-Einschlag obendrauf
for i in range(2):
    c=aus(ab('pfeil_weichholz',wand[i]-.002,.07,1500),.001,.04)
    raus('pfeil_kopf%d'%(i+1),mix((tempo(koerper[i+1],1.08),0,0),(c,0,-3)),ein=.001,aus_=.12)

# --- Pfeil fliegt dicht vorbei: "Five arrows whoosh by" (SSE Weapons, Arrow)
for i,t in enumerate((wv[0],wv[1],wv[3])):
    raus('pfeil_vorbei%d'%(i+1),aus(ab('pfeil_vorbei',t-.14,.42,300),.04,.12),ein=.04,aus_=.12)

# --- Eis waechst: Knistern (Red Library R04-38), kleine Glasstuecke (SSE Glass), Eis knackt (SSE Ice)
kr=ab('knistern_knirschen',4.25,.90,1500)
gl=fil(tempo(L('glas_klein',8.30,9.20),.92),900,None)
ek=ab('eis_krach',1.40,.50,300)
y=mix((kr,0,0),(gl,.08,-6),(ek,.30,-5))[:int(.85*SR)]
y=y*np.minimum(1,np.arange(len(y))/(.45*SR))**1.3
raus('eis_wachsen',y,ein=.02,aus_=.22)

# --- Eis zerspringt: grosses Eisstueck und Eisplatte (SSE Ice), dazu brechendes Glas (SSE Glass)
t1=einsatz('eis_fallen',.35,.62); g1=einsatz('glas_klein',3.6,3.9)
raus('eis_bersten1',mix((ab('eis_fallen',t1-.005,1.30,120),0,0),(ab('glas_klein',g1-.005,1.10,400),.01,-3)),ein=.001,aus_=.35)
t2=einsatz('eis_krach',0.0,0.3); g2=einsatz('glas_klein',0.05,0.4)
raus('eis_bersten2',mix((ab('eis_krach',t2-.005,1.25,150),0,0),(ab('glas_klein',g2-.005,1.10,400),.02,-4)),ein=.001,aus_=.35)
print('ZEITEN eis', '%.3f %.3f %.3f %.3f'%(t1,g1,t2,g2))

# --- Feuer: Zuenden (SSE Fire, Flare whoosh) und Knistern (SSE Fire, Heavy fire crackle)
tf=einsatz('feuer_wusch',.15,.5)
raus('feuer_an',mix((ab('feuer_wusch',tf-.02,.95,60),0,0),(aus(ab('feuer_knistern',2.0,.8,300),.15,.3),.25,-8)),ein=.005,aus_=.25)
for i,a in enumerate((0.6,3.3,6.0,8.7)):
    raus('feuer_knistern%d'%(i+1),aus(ab('feuer_knistern',a,1.15,250),.12,.15),ein=.12,aus_=.15)

# --- Dash der Bogenschuetzinnen: kurzes Wischen (SSE Swooshes, Processed swishes)
for i,(a,b) in enumerate(((5.48,5.85),(7.75,8.25),(18.22,18.75))):
    raus('dash_wusch%d'%(i+1),aus(ab('wusch',a,b-a,120),.02,.12),ein=.02,aus_=.1)

# --- Goldstaub stroemt in den Pfeil: Schimmern (SSE Magic, Shimmer)
raus('goldstaub',hall(aus(ab('schimmer',4.30,1.80,350),.25,.45),1.0,.18),ein=.2,aus_=.5)