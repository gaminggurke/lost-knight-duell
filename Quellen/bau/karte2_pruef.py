# Karte 2: pruefen, ob alle Bilder fertig importiert sind (alle Zieldateien vorhanden), und deren Groesse.
# Aufruf im Spiel-Ordner: python3 -I karte2_pruef.py <modelle/karte2/tex>
import os, re, sys
T = sys.argv[1]; ok = 0; fehlt = []; groesse = 0
for f in os.listdir(T):
    if not f.endswith('.import'): continue
    t = open(os.path.join(T, f)).read()
    m = re.findall(r'^dest_files=\[(.*)\]', t, re.M)
    ds = [x.strip().strip('"') for x in m[0].split(',')] if m else []
    ex = [d for d in ds if os.path.exists(d.replace('res://', ''))]
    if ds and len(ex) == len(ds):
        ok += 1; groesse += sum(os.path.getsize(d.replace('res://', '')) for d in ds)
    else: fehlt.append(f)
print('OK', ok, 'FEHLT', len(fehlt), fehlt[:8], 'MB', round(groesse / 1e6))
