# Kontrollbilder der Frostschuetzin als JPG fuer den Nutzer, dazu ein Kontaktbogen. Aufruf: python3 -I frost_jpeg.py <png_ordner> <zielordner>
import sys, os
from PIL import Image, ImageDraw, ImageFont
Q,Z=sys.argv[1],sys.argv[2]; os.makedirs(Z,exist_ok=True)
def lade(n): return Image.open(os.path.join(Q,n+'.png')).convert('RGB')
def neben(*ims):
    h=max(i.height for i in ims); ims=[i.resize((round(i.width*h/i.height),h),Image.LANCZOS) for i in ims]
    m=Image.new('RGB',(sum(i.width for i in ims),h),(200,200,200)); x=0
    for i in ims: m.paste(i,(x,0)); x+=i.width
    return m
def schrift(g):
    for f in ('/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf','/usr/share/fonts/open-sans/OpenSans-Regular.ttf','/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf'):
        if os.path.exists(f): return ImageFont.truetype(f,g)
    return ImageFont.load_default(size=g)
L=[('frost_1_vorn','vorn',lade('vorn')),
   ('frost_2_seite','Seite links (Bogenseite) und rechts',neben(lade('seite_links'),lade('seite_rechts'))),
   ('frost_3_hinten','hinten',lade('hinten')),
   ('frost_4_schraeg','schräg vorn (3/4)',lade('schraeg')),
   ('frost_5_nah','Kopf/Oberkörper und Gesicht',neben(lade('nah'),lade('gesicht'))),
   ('frost_6_bogen_signal','keine losen Teile; grün = Bogen, orange = Hand/Griff (verwachsen)',neben(lade('signal_vorn'),lade('signal_seite'))),
   ('frost_7_vergleich','Größenvergleich mit der Dämonin (rote Linie 1,75 m)',lade('vergleich')),
   ('frost_8_haende','linke Hand mit Bogen, rechte Hand',neben(lade('hand_links'),lade('hand_rechts')))]
for n,_,im in L:
    p=os.path.join(Z,n+'.jpg'); im.save(p+'.neu.jpg',quality=92); os.replace(p+'.neu.jpg',p); print('JPG',p,im.size)
T=520; f=schrift(22); zellen=[]
for n,t,im in L:
    k=im.copy(); k.thumbnail((T*2 if im.width>im.height*1.2 else T,T),Image.LANCZOS)
    c=Image.new('RGB',(k.width,k.height+34),(235,235,235)); c.paste(k,(0,34)); d=ImageDraw.Draw(c); d.text((6,5),n.split('_',2)[1]+': '+t,fill=(20,20,20),font=f); zellen.append(c)
# Zeilen fuellen, bis ca. 2200 px breit
B=2300; zeilen=[]; z=[]
for c in zellen:
    if z and sum(i.width for i in z)+c.width>B: zeilen.append(z); z=[]
    z.append(c)
if z: zeilen.append(z)
H=sum(max(i.height for i in r) for r in zeilen)+60; Wd=max(sum(i.width for i in r)+8*(len(r)-1) for r in zeilen)
m=Image.new('RGB',(Wd,H),(250,250,250)); d=ImageDraw.Draw(m); d.text((8,12),'Frostschützin – Basis-Schritt (Modell w2-01_sf, 164.876 Punkte, 330.000 Dreiecke, Scheitel 1,75 m)',fill=(0,0,0),font=schrift(28)); y0=60
for r in zeilen:
    x0=0
    for c in r: m.paste(c,(x0,y0)); x0+=c.width+8
    y0+=max(i.height for i in r)
p=os.path.join(Z,'frost_0_uebersicht.jpg'); m.save(p+'.neu.jpg',quality=90); os.replace(p+'.neu.jpg',p); print('JPG',p,m.size)