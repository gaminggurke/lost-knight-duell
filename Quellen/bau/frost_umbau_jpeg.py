# Kontrollbilder der Frostschuetzin nach dem Umbau als JPG fuer den Nutzer, dazu ein Kontaktbogen.
# Aufruf: python3 -I frost_umbau_jpeg.py <png_ordner> <zielordner>
import sys, os
from PIL import Image, ImageDraw, ImageFont
Q,Z=sys.argv[1],sys.argv[2]; os.makedirs(Z,exist_ok=True)
def lade(n): return Image.open(os.path.join(Q,n+'.png')).convert('RGB')
def schrift(g):
    for f in ('/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf','/usr/share/fonts/open-sans/OpenSans-Regular.ttf','/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf'):
        if os.path.exists(f): return ImageFont.truetype(f,g)
    return ImageFont.load_default(size=g)
def beschriften(im,t,g=30):
    c=Image.new('RGB',(im.width,im.height+g+14),(235,235,235)); c.paste(im,(0,g+14)); ImageDraw.Draw(c).text((10,6),t,fill=(20,20,20),font=schrift(g)); return c
def neben(*ims,luecke=10):
    h=max(i.height for i in ims); ims=[i.resize((round(i.width*h/i.height),h),Image.LANCZOS) for i in ims]
    m=Image.new('RGB',(sum(i.width for i in ims)+luecke*(len(ims)-1),h),(250,250,250)); x=0
    for i in ims: m.paste(i,(x,0)); x+=i.width+luecke
    return m
def unter(*ims,luecke=10):
    w=max(i.width for i in ims); ims=[i.resize((w,round(i.height*w/i.width)),Image.LANCZOS) for i in ims]
    m=Image.new('RGB',(w,sum(i.height for i in ims)+luecke*(len(ims)-1)),(250,250,250)); y=0
    for i in ims: m.paste(i,(0,y)); y+=i.height+luecke
    return m
vergleich=neben(beschriften(lade('alt_vorn'),'vorher'),beschriften(lade('vorn'),'nachher'),beschriften(lade('alt_schraeg'),'vorher'),beschriften(lade('schraeg'),'nachher'))
vergleich_kopf=neben(beschriften(lade('alt_nah'),'vorher'),beschriften(lade('nah'),'nachher'))
flick=unter(neben(*[beschriften(lade(n),t,26) for n,t in (('p_kopf_oben','Scheitel (Hoerner, Ahoge, Blume)'),('p_kopf_seite','Kopf seitlich'),('p_hals','Hals (Glocke, Knoten)'))]),
            neben(*[beschriften(lade(n+'_ton'),'ohne Textur',26) for n in ('p_kopf_oben','p_kopf_seite','p_hals')]),
            neben(*[beschriften(lade(n),t,26) for n,t in (('p_faust','linke Faust (Bogen entfernt)'),('p_huefte','Huefte (rote Quasten)'))]+[beschriften(lade(n+'_ton'),'ohne Textur',26) for n in ('p_faust','p_huefte')]))
L=[('frost_umbau_1_vorn','vorn',lade('vorn')),
   ('frost_umbau_2_seite','Seite links und rechts',neben(lade('seite_links'),lade('seite_rechts'))),
   ('frost_umbau_3_hinten','hinten',lade('hinten')),
   ('frost_umbau_4_schraeg','schräg vorn (3/4)',lade('schraeg')),
   ('frost_umbau_5_kopf','Kopf/Oberkörper und Gesicht',neben(lade('nah'),lade('gesicht'))),
   ('frost_umbau_6_vergleich','vorher / nachher',vergleich),
   ('frost_umbau_7_vergleich_kopf','vorher / nachher, Kopf',vergleich_kopf),
   ('frost_umbau_8_flickstellen','Flickstellen mit und ohne Textur',flick)]
for n,_,im in L:
    p=os.path.join(Z,n+'.jpg'); im.save(p+'.neu.jpg',quality=92); os.replace(p+'.neu.jpg',p); print('JPG',p,im.size)
# Kontaktbogen: vorn, Seite, hinten, schraeg, Kopf (Zeile 1), Vergleich alt/neu (Zeile 2)
H1=760
z1=[beschriften(lade(n),t,24) for n,t in (('vorn','vorn'),('seite_links','Seite links'),('hinten','hinten'),('schraeg','schräg 3/4'),('nah','Kopf/Oberkörper'),('gesicht','Gesicht'))]
z1=[i.resize((round(i.width*H1/i.height),H1),Image.LANCZOS) for i in z1]
r1=neben(*z1)
r2=neben(beschriften(lade('alt_vorn'),'vorher',24),beschriften(lade('vorn'),'nachher',24),beschriften(lade('alt_nah'),'vorher',24),beschriften(lade('nah'),'nachher',24))
r2=r2.resize((r1.width,round(r2.height*r1.width/r2.width)),Image.LANCZOS)
kopf=Image.new('RGB',(r1.width,64),(250,250,250)); ImageDraw.Draw(kopf).text((10,14),'Frostschützin – Umbau (eigenes Design: Hörner, Ahoge, Glocke, Blume, Quasten, Bogen entfernt; silberweiß/eisblau/nachtblau)',fill=(0,0,0),font=schrift(30))
m=unter(kopf,r1,r2,luecke=8)
p=os.path.join(Z,'frost_umbau_0_uebersicht.jpg'); m.save(p+'.neu.jpg',quality=90); os.replace(p+'.neu.jpg',p); print('JPG',p,m.size)