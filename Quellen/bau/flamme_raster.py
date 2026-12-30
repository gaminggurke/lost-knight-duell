# Messraster auf orthografische Kontrollbilder legen (800 px/m, Mitte z=0.89). Aufruf: python3 -I flamme_raster.py <png-ordner> <ziel.jpg> <ansicht> <a0> <a1> <z0> <z1> [schritt]
# ansicht: vorn (Achse x), hinten (x), links (y), rechts (y); a0..a1 = Weltbereich der waagerechten Achse, z0..z1 = Hoehe
import sys, os
from PIL import Image, ImageDraw, ImageFont
P, ZIEL, AN = sys.argv[1], sys.argv[2], sys.argv[3]
a0, a1, z0, z1 = map(float, sys.argv[4:8]); ST = float(sys.argv[8]) if len(sys.argv) > 8 else .01
CX, CY, CZ, PPM = -0.010, 0.0975, 0.89, 800.0
datei = {'vorn': 'vorn', 'hinten': 'hinten', 'links': 'seite_links', 'rechts': 'seite_rechts'}[AN]
mitte, vz = {'vorn': (CX, 1), 'hinten': (CX, -1), 'links': (CY, 1), 'rechts': (CY, -1)}[AN]
im = Image.open(os.path.join(P, datei + '.png')).convert('RGBA'); bg = Image.new('RGBA', im.size, (235, 235, 238, 255)); bg.alpha_composite(im); im = bg.convert('RGB')
W, H = im.size
U = lambda a: W / 2 + vz * (a - mitte) * PPM
Vp = lambda zz: H / 2 - (zz - CZ) * PPM
ua, ub = sorted((U(a0), U(a1))); va, vb = Vp(z1), Vp(z0)
cr = im.crop((int(ua), int(va), int(ub), int(vb))); S = 2.0
cr = cr.resize((int(cr.width * S), int(cr.height * S)), Image.LANCZOS); d = ImageDraw.Draw(cr)
f = ImageFont.truetype('/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf', 15)
import math
k = math.ceil(min(a0, a1) / ST)
while k * ST <= max(a0, a1) + 1e-9:
    a = k * ST; u = (U(a) - ua) * S; gross = abs(a / .05 - round(a / .05)) < 1e-6
    d.line([(u, 0), (u, cr.height)], fill=(255, 0, 0) if gross else (255, 150, 150), width=1)
    if gross: d.text((u + 2, 2), '%+.2f' % a, fill=(200, 0, 0), font=f)
    k += 1
k = math.ceil(z0 / ST)
while k * ST <= z1 + 1e-9:
    zz = k * ST; v = (Vp(zz) - va) * S; gross = abs(zz / .05 - round(zz / .05)) < 1e-6
    d.line([(0, v), (cr.width, v)], fill=(0, 0, 255) if gross else (150, 150, 255), width=1)
    if gross: d.text((2, v + 1), '%.2f' % zz, fill=(0, 0, 200), font=f)
    k += 1
d.text((cr.width - 150, cr.height - 20), AN + (' (x)' if AN in ('vorn', 'hinten') else ' (y)'), fill=(0, 0, 0), font=f)
cr.save(ZIEL, quality=90); print(ZIEL, cr.size)