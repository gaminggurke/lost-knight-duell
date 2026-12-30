# Kontrollbilder zusammensetzen: hellgrauer Hintergrund, Beschriftung, Kontaktbogen. Aufruf: python3 -I flamme_kontakt.py <png-ordner> <ziel-ordner>
import sys, os, json
from PIL import Image, ImageDraw, ImageFont
P, Z = sys.argv[1], sys.argv[2]
os.makedirs(Z, exist_ok=True)
BG = (222, 222, 225)
def schrift(n):
    for f in ('/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf', '/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf'):
        if os.path.exists(f): return ImageFont.truetype(f, n)
    return ImageFont.load_default()
def lade(n, marke=None):
    im = Image.open(os.path.join(P, n + '.png')).convert('RGBA'); g = Image.new('RGBA', im.size, BG + (255,)); g.alpha_composite(im); g = g.convert('RGB')
    if marke:
        d = ImageDraw.Draw(g); d.text((18, 14), marke, fill=(40, 40, 45), font=schrift(max(22, g.height // 40)))
    return g
def reihe(ims, ab=14):
    h = max(i.height for i in ims); ims = [i if i.height == h else i.resize((round(i.width * h / i.height), h), Image.LANCZOS) for i in ims]
    out = Image.new('RGB', (sum(i.width for i in ims) + ab * (len(ims) - 1), h), (190, 190, 195)); x = 0
    for i in ims: out.paste(i, (x, 0)); x += i.width + ab
    return out
def unterschrift(im, text):
    s = schrift(max(24, im.width // 55)); hh = int(s.size * 2.2)
    out = Image.new('RGB', (im.width, im.height + hh), (205, 205, 210)); out.paste(im, (0, 0))
    ImageDraw.Draw(out).text((20, im.height + hh // 4), text, fill=(25, 25, 30), font=s); return out
B = []
def fertig(nr, name, im, text):
    im = unterschrift(im, 'Flammenschützin – ' + text); pfad = os.path.join(Z, 'flamme_%d_%s.jpg' % (nr, name)); im.save(pfad, quality=90); B.append((nr, name, im)); print(pfad, im.size)
fertig(1, 'vorn', lade('vorn'), 'vorn (orthografisch, Scheitel 1,75 m)')
fertig(2, 'seite', reihe([lade('seite_links', 'von links'), lade('seite_rechts', 'von rechts')]), 'Seite (orthografisch)')
fertig(3, 'hinten', lade('hinten'), 'hinten (orthografisch)')
fertig(4, 'schraeg', lade('schraeg'), 'schräg vorn (3/4)')
fertig(5, 'kopf', reihe([lade('kopf_vorn', 'vorn'), lade('kopf_schraeg', 'schräg'), lade('ton_kopf', 'ohne Textur')]), 'Kopf und Oberkörper')
lose = os.path.exists(os.path.join(P, 'lose_vorn.png'))
if lose: fertig(6, 'lose', reihe([lade('lose_vorn', 'vorn'), lade('lose_seite', 'Seite')]), 'lose Teile in Grün')
else: fertig(6, 'lose', reihe([lade('ton_vorn', 'ohne Textur, schräg vorn'), lade('ton_hinten', 'ohne Textur, schräg hinten')]),
             'lose Teile: keine (das Netz ist ein einziges geschlossenes Stück), Form ohne Textur')
fertig(7, 'vergleich', lade('vergleich'), 'Größenvergleich: links Flammenschützin, rechts Dämonin (Linien 0,5 / 1,0 / 1,5 / 1,75 m)')
fertig(8, 'haende', reihe([lade('hand_links', 'linke Hand mit Bogen'), lade('hand_links_ton', 'ohne Textur'), lade('hand_rechts', 'rechte Hand'), lade('hand_rechts_ton', 'ohne Textur')]), 'Hände')
# Kontaktbogen
TH = 520; kacheln = []
for nr, name, im in B:
    t = im.resize((round(im.width * TH / im.height), TH), Image.LANCZOS)
    k = Image.new('RGB', (t.width, TH + 44), BG); k.paste(t, (0, 44)); ImageDraw.Draw(k).text((8, 8), '%d  %s' % (nr, name), fill=(20, 20, 25), font=schrift(28)); kacheln.append(k)
zeilen, z, bw = [], [], 0
for k in kacheln:
    if z and bw + k.width > 3000: zeilen.append(z); z, bw = [], 0
    z.append(k); bw += k.width + 12
if z: zeilen.append(z)
W = max(sum(k.width for k in zz) + 12 * (len(zz) - 1) for zz in zeilen) + 24; H = sum(TH + 44 for _ in zeilen) + 12 * (len(zeilen) + 1) + 70
out = Image.new('RGB', (W, H), (190, 190, 195)); d = ImageDraw.Draw(out); d.text((14, 16), 'Flammenschützin (w3-09_sf.glb) – Kontrollbilder Schritt „basis“', fill=(20, 20, 25), font=schrift(36))
y = 70
for zz in zeilen:
    x = 12
    for k in zz: out.paste(k, (x, y)); x += k.width + 12
    y += TH + 44 + 12
out.save(os.path.join(Z, 'flamme_0_uebersicht.jpg'), quality=88); print('UEBERSICHT', out.size)