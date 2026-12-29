# Karte 2: Bilder, deren Import fehlgeschlagen ist (valid=false), beim naechsten Godot-Import neu versuchen.
# Aufruf im Spiel-Ordner: python3 -I karte2_zurueck.py <modelle/karte2/tex>
import os, re, sys, glob
T = sys.argv[1]; n = 0
for f in os.listdir(T):
    if not f.endswith('.import'): continue
    p = os.path.join(T, f); t = open(p).read()
    if 'valid=false' not in t: continue
    t = t.replace('valid=false\n', '')
    open(p, 'w').write(t); n += 1
    for m in glob.glob('.godot/imported/' + f[:-7] + '-*.md5'): os.remove(m)
print('ZURUECKGESETZT', n)
