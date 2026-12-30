# Gemeinsame Masse der Frostschuetzin (Meter, Blick -Y, rechte Koerperseite = -X). Gemessen an den Rasterbildern (frost_mess.py, frost_gelenke.py) und Schnitten.
# Beine gekreuzt wie bei der Flammenschuetzin (aus Querschnitten): das rechte Bein steht vorn und kreuzt nach links (rechter Fuss bei x>0),
# das linke Bein steht hinten und kreuzt nach rechts (linker Fuss bei x<0). Beide Knie nahe der Mitte, Hueftgelenke im tiefen Becken (y ~ -.13..-.20). Linker Unterarm waagrecht nach vorn-aussen (Faust), rechter Arm haengt schraeg (offene Hand).
import numpy as np
J=dict(pel=(.0,-.14,.99),wai=(.0,-.12,1.12),che=(.0,-.10,1.28),nec=(-.01,-.085,1.45),hea=(-.013,-.075,1.53),top=(-.013,-.07,1.75),
 clR=(-.02,-.10,1.43),shR=(-.155,-.10,1.405),elR=(-.25,-.155,1.19),wrR=(-.42,-.17,1.00),haR=(-.54,-.21,.93),
 clL=(.02,-.09,1.43),shL=(.15,-.08,1.405),elL=(.135,-.06,1.18),wrL=(.35,-.125,1.13),haL=(.45,-.145,1.13),
 hipR=(-.09,-.20,.92),kneeR=(-.022,-.19,.48),ankR=(.042,-.218,.13),toeR=(.078,-.335,.03),
 hipL=(.09,-.13,.92),kneeL=(-.055,.04,.49),ankL=(-.128,.15,.135),toeL=(-.08,.045,.03),
 faust=(.406,-.141,1.131),griff=(.406,-.141,1.131))
J={k:np.array(v,float) for k,v in J.items()}
# Bogen (neu gebaut in frost_bogen.py): Laenge, Neigung der Achse (oben leicht nach aussen)
BOGEN_LAENGE=1.10; BOGEN_ACHSE=np.array([.12,0,1.]); BOGEN_ACHSE/=np.linalg.norm(BOGEN_ACHSE)
L=['kopf','haare','rumpf','armR','armL','handR','handL','bogen','sehne','aermelR','aermelL','rock','beinR','beinL']; K={n:i for i,n in enumerate(L)}
