# Kontaktbogen aus Einzelbildern: python3 bogen.py <ordner> <von> <bis> <ziel.jpg> [spalten]
import sys, glob
from PIL import Image
d=sys.argv[1]; a=int(sys.argv[2]); b=int(sys.argv[3]); out=sys.argv[4]; cols=int(sys.argv[5]) if len(sys.argv)>5 else 4
fs=sorted(glob.glob(d+'/f_*.png'))[a:b]
ims=[Image.open(f) for f in fs]; w,h=ims[0].size
m=Image.new('RGB',(cols*w,((len(ims)+cols-1)//cols)*h))
for i,im in enumerate(ims): m.paste(im,((i%cols)*w,(i//cols)*h))
m.save(out); print(len(ims),'Bilder ->',out)