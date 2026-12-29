# JPEGs ohne Zusatzbloecke (EXIF, ICC-Profil, Kommentare) neu schreiben: Godots JPEG-Lader scheitert an Blenders ICC-Block.
# Aufruf: python3 -I karte2_jpeg.py <ordner>
import os, sys
def saeubern(p):
    d = open(p, 'rb').read()
    if d[:2] != b'\xff\xd8': return False
    aus = bytearray(b'\xff\xd8'); i = 2
    while i < len(d):
        if d[i] != 0xFF: raise ValueError('kaputt ' + p)
        m = d[i + 1]
        if m == 0xDA:
            aus += d[i:]; break
        L = int.from_bytes(d[i + 2:i + 4], 'big')
        if not (0xE1 <= m <= 0xEF or m == 0xFE): aus += d[i:i + 2 + L]
        i += 2 + L
    if len(aus) != len(d):
        open(p + '.neu', 'wb').write(aus); os.replace(p + '.neu', p); return True
    return False
n = sum(saeubern(os.path.join(sys.argv[1], f)) for f in sorted(os.listdir(sys.argv[1])) if f.endswith('.jpg'))
print('JPEG gesaeubert', n)