# Karte 2: Importeinstellungen der Texturen setzen (Grafikspeicher und Exportgroesse im Rahmen halten).
# Farbe und Normalen in voller Groesse (BPTC bzw. RGTC), Rauheit/Metall halb so gross (S3TC), Daecher 512.
# Aufruf: python3 -I karte2_import.py <Spiel/modelle/karte2/tex>
import os, re, struct, sys
TEX = sys.argv[1]
def groesse(p):
    d = open(p, 'rb').read(65536)
    if p.endswith('.png'): return struct.unpack('>II', d[16:24])[0]
    i = 2
    while i < len(d):
        if d[i] != 0xFF: i += 1; continue
        if d[i + 1] in (0xC0, 0xC1, 0xC2): return struct.unpack('>HH', d[i + 5:i + 9])[1]
        i += 2 + struct.unpack('>H', d[i + 2:i + 4])[0]
    return 1024
n = 0
for f in sorted(os.listdir(TEX)):
    if not f.endswith('.import'): continue
    src = os.path.join(TEX, f[:-7]); p = os.path.join(TEX, f); t = open(p).read()
    name = os.path.basename(src)
    normal = 'Normal' in name or 'NRML' in name
    mr = not normal and ('Roughness' in name or 'Metallic' in name or 'SPEC' in name)
    dach = 'toiture' in name
    g = groesse(src)
    limit = 512 if dach else ((1024 if g >= 2048 else 512) if mr else 0)
    werte = {'compress/mode': '2', 'compress/high_quality': 'false' if mr else 'true', 'compress/normal_map': '1' if normal else '2',
             'mipmaps/generate': 'true', 'process/size_limit': str(limit), 'detect_3d/compress_to': '0',
             'mipmaps/preserve_alpha_test_coverage': 'true' if name.endswith('.png') else 'false'}
    for k, v in werte.items():
        t, z = re.subn(r'^%s=.*$' % re.escape(k), '%s=%s' % (k, v), t, flags=re.M)
        if not z: t = t.rstrip('\n') + '\n%s=%s\n' % (k, v)
    open(p, 'w').write(t); n += 1
print('IMPORT', n, 'Texturen eingestellt')