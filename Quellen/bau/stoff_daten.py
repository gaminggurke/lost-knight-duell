# Erzeugt Spiel/stoff_daten.gd aus den Stoff-Beschreibungen der Figuren (work/<figur>/<figur>_stoff.json).
# Aufruf: python3 -I Quellen/bau/stoff_daten.py   (aus dem Projektordner)
import json, os, sys
BAU = os.path.dirname(os.path.abspath(__file__))
ZIEL = os.path.join(BAU, '..', '..', 'Spiel', 'stoff_daten.gd')
def v(p): return 'Vector3(%.4f, %.4f, %.4f)' % tuple(p)
zeilen = ['extends RefCounted',
          '## Stoff-Netze der Aermel (Bogenschuetzinnen), fuer umhang.gd. Erzeugt von Quellen/bau/stoff_daten.py aus',
          '## Quellen/bau/work/<figur>/<figur>_stoff.json: je Seite CU x CV Knochen, obere Reihe starr am Knochen "halt",',
          '## "laenge" je Spalte bis zum Saum, "richtung" = Haengerichtung in der Ruhelage (Modellraum).',
          'const AERMEL := {']
for figur in ('flamme', 'frost'):
    pfad = os.path.join(BAU, 'work', figur, figur + '_stoff.json')
    if not os.path.exists(pfad):
        continue
    d = json.load(open(pfad))
    zeilen.append('\t"%s": {' % figur)
    for q in ('R', 'L'):
        a = d['aermel'][q]
        zeilen.append('\t\t"%s": {"CU": %d, "CV": %d, "knochen": "%s",' % (q, a['CU'], a['CV'], a['knochen']))
        zeilen.append('\t\t\t"oben": [%s],' % ', '.join(v(p) for p in a['oben']))
        zeilen.append('\t\t\t"halt": [%s],' % ', '.join('"%s"' % h for h in a['halt']))
        zeilen.append('\t\t\t"laenge": [%s],' % ', '.join('%.4f' % l for l in a['laenge']))
        zeilen.append('\t\t\t"richtung": [%s]},' % ', '.join(v(p) for p in a['richtung']))
    k = d.get('kapseln_vorschlag', [])
    zeilen.append('\t\t"kapseln": [%s]},' % ', '.join('["%s", "%s", %.3f]' % (x[0], x[1], x[2]) for x in k))
zeilen.append('}')
open(ZIEL, 'w').write('\n'.join(zeilen) + '\n')
print('geschrieben', os.path.normpath(ZIEL))