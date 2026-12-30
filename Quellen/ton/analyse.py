# Findet einzelne Ereignisse (Schuesse, Treffer, Knackser) in den Rohaufnahmen: Quellen/ton/an/*.f32 (44100 mono)
import numpy as np, glob, os, sys
R=os.path.dirname(os.path.abspath(__file__))+'/'
SR=44100
for f in sorted(glob.glob(R+'an/*.f32')):
    x=np.fromfile(f,np.float32).astype(float)
    n=os.path.basename(f)[:-4]
    h=int(.01*SR)
    m=len(x)//h
    e=np.sqrt((x[:m*h].reshape(m,h)**2).mean(1)+1e-12)
    boden=np.percentile(e,20)
    schw=max(boden*6, e.max()*10**(-32/20))
    an=e>schw
    ev=[]; i=0
    while i<m:
        if an[i]:
            j=i
            while j<m and (an[j] or (j+8<m and an[j:j+8].any())): j+=1
            ev.append((i,j)); i=j
        else: i+=1
    zeilen=[]
    for a,b in ev[:40]:
        seg=x[a*h:b*h]
        X=np.abs(np.fft.rfft(seg*np.hanning(len(seg)))) if len(seg)>64 else np.zeros(2)
        fr=np.fft.rfftfreq(len(seg),1/SR) if len(seg)>64 else np.zeros(2)
        c=(X*fr).sum()/(X.sum()+1e-12)
        p=20*np.log10(np.abs(seg).max()+1e-9)
        zeilen.append('%.2f-%.2f(%.2fs,%ddB,%dHz)'%(a*h/SR,b*h/SR,(b-a)*h/SR,p,c))
    print('ANA %s laenge %.1fs boden %ddB spitze %ddB ereignisse %d: %s'%(n,len(x)/SR,20*np.log10(boden),20*np.log10(np.abs(x).max()+1e-9),len(ev),' '.join(zeilen)))