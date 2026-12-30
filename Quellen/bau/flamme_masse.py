# Gemeinsame Masse der Flammenschuetzin (Meter, Blick -Y, rechte Koerperseite = -X). Gemessen an den orthografischen Basisbildern (flamme_raster.py) und Schnitten.
import numpy as np
J=dict(pel=(.0,-.045,1.01),wai=(.008,-.05,1.12),che=(.008,-.035,1.28),nec=(.0,.01,1.435),hea=(.0,.025,1.52),top=(.0,.02,1.75),
 clR=(-.02,-.005,1.42),shR=(-.17,-.025,1.405),elR=(-.195,-.04,1.175),wrR=(-.36,-.07,1.00),haR=(-.445,-.125,.91),
 clL=(.02,.02,1.42),shL=(.17,.085,1.405),elL=(.20,.085,1.185),wrL=(.38,.03,1.08),haL=(.475,-.02,1.07),
 hipR=(-.085,-.07,.945),kneeR=(-.01,-.215,.59),ankR=(.055,-.115,.135),toeR=(.10,-.215,.04),
 hipL=(.09,-.02,.945),kneeL=(.03,.12,.535),ankL=(-.045,.325,.145),toeL=(-.055,.205,.045),
 faust=(.43,-.012,1.07),griff=(.448,-.025,1.075),bspitze=(.55,-.025,1.756),bfuss=(.15,-.025,.0))
J={k:np.array(v,float) for k,v in J.items()}
# Mittellinie des Bogens (z -> x, y = -0.025), aus den Schnitten
BOGEN_Z=[.0,.02,.10,.18,.26,.34,.42,.50,.58,.62,.74,.86,.94,.98,1.02,1.075,1.14,1.18,1.22,1.26,1.30,1.34,1.38,1.42,1.46,1.50,1.54,1.58,1.62,1.66,1.70,1.74,1.757]
BOGEN_X=[.148,.15,.16,.18,.215,.255,.305,.34,.365,.38,.392,.40,.41,.42,.43,.448,.47,.485,.50,.51,.515,.52,.525,.52,.515,.515,.51,.505,.515,.52,.54,.55,.552]
L=['kopf','haare','rumpf','armR','armL','handR','handL','bogen','sehne','aermelR','aermelL','rock','beinR','beinL']; K={n:i for i,n in enumerate(L)}