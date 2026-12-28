# Gemeinsame Masse der Daemonenkoenigin (Meter, Blick -Y, rechte Koerperseite = -X)
import numpy as np
J=dict(pel=(.0,-.135,1.06),wai=(.012,-.165,1.17),che=(.012,-.150,1.30),nec=(-.002,-.125,1.435),hea=(-.012,-.150,1.505),top=(-.014,-.130,1.75),
 clR=(-.02,-.125,1.405),shR=(-.135,-.135,1.405),elR=(-.255,-.175,1.20),wrR=(-.415,-.305,1.083),haR=(-.457,-.350,1.02),
 clL=(.02,-.110,1.405),shL=(.125,-.070,1.405),elL=(.200,-.045,1.19),wrL=(.350,-.190,1.035),haL=(.400,-.232,.960),
 hipR=(-.075,-.170,.99),kneeR=(-.045,-.322,.625),ankR=(-.172,-.312,.165),toeR=(-.205,-.450,.02),
 hipL=(.085,-.095,.99),kneeL=(.063,-.080,.610),ankL=(.088,-.018,.165),toeL=(.165,-.105,.02),
 griff=(-.457,-.354,.95),tip=(-.515,-.421,.002))
J={k:np.array(v,float) for k,v in J.items()}
L=['kopf','haare','rumpf','armR','armL','schwert','schleppe','schurz','beinR','beinL','umhangR','umhangL']; K={n:i for i,n in enumerate(L)}