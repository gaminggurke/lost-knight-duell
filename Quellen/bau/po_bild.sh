# Po-Nahbilder (Sprint + Stand): bash Quellen/bau/po_bild.sh <figur> [ordner] -> /tmp/opencode/po_bild/<ordner>/ (+ po_<ordner>.jpg)
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=${1:-flamme}
O=/tmp/opencode/po_bild/${2:-$F}; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 400 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_po_bild.gd -- $O $F > $O/log.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log.txt | grep -v "still in use" | head -20
cd $O && python3 -I - "${2:-$F}" <<'PY'
from PIL import Image
import glob, sys
fs=sorted(glob.glob('*_*_*.jpg'), key=lambda n:int(n.split('_')[1]))
ims=[Image.open(x).crop((240,0,1040,720)).resize((480,480)) for x in fs]
m=Image.new('RGB',(4*480,((len(ims)+3)//4)*480))
for i,im in enumerate(ims): m.paste(im,((i%4)*480,(i//4)*480))
m.save('../po_%s.jpg'%sys.argv[1], quality=88)
print('Montage ok', len(ims))
PY