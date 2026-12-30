# Kontrollbilder zusammensetzen (allgemein, Kopie von flamme_tafel.py): JSON-Liste von Tafeln, je Tafel Reihen aus Bildern mit Beschriftung, optional Skelett-Ueberlagerung.
# Aufruf: python3 -I frost_tafel.py <spec.json> <ziel-ordner>
# spec: [{"datei":"frost_rig_1_vorn.jpg","text":"...","reihen":[[{"bild":"/pfad.png","marke":"vorn","info":"/pfad/render_info.json","name":"rig_vorn","knochen":true,"hoehe":900}]]}]
import sys, os, json
from PIL import Image, ImageDraw, ImageFont
SPEC, Z = json.load(open(sys.argv[1])), sys.argv[2]; os.makedirs(Z, exist_ok=True)
BG = (222, 222, 225)
def schrift(n):
    for f in ('/usr/share/fonts/liberation-sans-fonts/LiberationSans-Regular.ttf', '/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf'):
        if os.path.exists(f): return ImageFont.truetype(f, n)
    return ImageFont.load_default()
def farbe(n):
    if n.startswith('haar'): return (230, 190, 20)
    if n.startswith('rock'): return (240, 120, 20)
    if n.startswith('wing'): return (20, 170, 220)
    if n.startswith('bogen') or n in ('sehne', 'pfeil'): return (30, 170, 60)
    if n.startswith('brust'): return (220, 40, 180)
    return (210, 30, 30)
def kachel(k):
    im = Image.open(k['bild']).convert('RGBA'); g = Image.new('RGBA', im.size, BG + (255,)); g.alpha_composite(im); g = g.convert('RGB')
    if k.get('ausschnitt'):
        a = k['ausschnitt']; g = g.crop((int(a[0] * g.width), int(a[1] * g.height), int(a[2] * g.width), int(a[3] * g.height)))
    if k.get('knochen'):
        info = json.load(open(k['info']))[k['name']]['knochen']; d = ImageDraw.Draw(g); W, H = g.size
        for n, (hx, hy, tx, ty, z) in info.items():
            if n == 'root': continue
            c = farbe(n); d.line((hx * W, hy * H, tx * W, ty * H), fill=c, width=3); r = 4; d.ellipse((hx * W - r, hy * H - r, hx * W + r, hy * H + r), outline=c, width=2)
    if k.get('hoehe'): g = g.resize((round(g.width * k['hoehe'] / g.height), k['hoehe']), Image.LANCZOS)
    if k.get('marke'): ImageDraw.Draw(g).text((16, 12), k['marke'], fill=(35, 35, 40), font=schrift(max(22, g.height // 40)))
    return g
def reihe(ims, ab=14):
    h = max(i.height for i in ims); ims = [i if i.height == h else i.resize((round(i.width * h / i.height), h), Image.LANCZOS) for i in ims]
    out = Image.new('RGB', (sum(i.width for i in ims) + ab * (len(ims) - 1), h), (190, 190, 195)); x = 0
    for i in ims: out.paste(i, (x, 0)); x += i.width + ab
    return out
for t in SPEC:
    rs = [reihe([kachel(k) for k in r]) for r in t['reihen']]; w = max(r.width for r in rs)
    rs = [r if r.width == w else r.resize((w, round(r.height * w / r.width)), Image.LANCZOS) for r in rs]
    im = Image.new('RGB', (w, sum(r.height for r in rs) + 14 * (len(rs) - 1)), (190, 190, 195)); y = 0
    for r in rs: im.paste(r, (0, y)); y += r.height + 14
    if im.width > t.get('max', 3000): im = im.resize((t.get('max', 3000), round(im.height * t.get('max', 3000) / im.width)), Image.LANCZOS)
    s = schrift(max(24, im.width // 60)); zeilen = []
    for absatz in t['text'].split('\n'):
        z = ''
        for wort in absatz.split(' '):
            if z and s.getlength(z + ' ' + wort) > im.width - 40: zeilen.append(z); z = wort
            else: z = (z + ' ' + wort) if z else wort
        zeilen.append(z)
    hh = int(s.size * 1.45 * len(zeilen) + s.size)
    out = Image.new('RGB', (im.width, im.height + hh), (205, 205, 210)); out.paste(im, (0, 0)); d = ImageDraw.Draw(out)
    for i, z in enumerate(zeilen): d.text((20, im.height + s.size // 2 + int(i * s.size * 1.45)), z, fill=(25, 25, 30), font=s)
    p = os.path.join(Z, t['datei']); out.save(p, quality=90); print(p, out.size)