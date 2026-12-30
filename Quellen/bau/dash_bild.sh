# Bilder der Dashes und der Goldpfeil-Haltung: bash Quellen/bau/dash_bild.sh [figur] -> /tmp/opencode/dash_bild/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=${1:-flamme}
O=/tmp/opencode/dash_bild; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_dash_bild.gd -- $O $F > $O/log.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log.txt | grep -v "still in use" | sort | uniq -c | sort -rn | head -24
cd $O && python3 -I - <<'PY'
from PIL import Image
import glob
fs=sorted(glob.glob('*_*_*.jpg'), key=lambda n:int(n.split('_')[1]))
ims=[Image.open(x).crop((240,0,1040,720)).resize((400,360)) for x in fs]
m=Image.new('RGB',(3*400,((len(ims)+2)//3)*360))
for i,im in enumerate(ims): m.paste(im,((i%3)*400,(i//3)*360))
m.save('dash.jpg', quality=85)
print('Montage ok', len(ims))
PY
