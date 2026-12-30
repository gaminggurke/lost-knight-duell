# Goldpfeil durch die Spielkamera: bash Quellen/bau/ult_kamera_bild.sh <figur> -> /tmp/opencode/ult_kamera/<figur>/ (+ ult_kamera_<figur>.jpg)
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=${1:-frost}
O=/tmp/opencode/ult_kamera/$F; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_ult_kamera_bild.gd -- $O $F > $O/log.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log.txt | grep -v "still in use" | head -20
cd $O && python3 -I - "$F" <<'PY'
from PIL import Image
import glob, sys
fs=sorted(glob.glob('*_*_t*.jpg'), key=lambda n:int(n.split('_')[1]))
ims=[Image.open(x).resize((560,315)) for x in fs]
m=Image.new('RGB',(3*560,((len(ims)+2)//3)*315))
for i,im in enumerate(ims): m.paste(im,((i%3)*560,(i//3)*315))
m.save('../ult_kamera_%s.jpg'%sys.argv[1], quality=86)
print('Montage ok', len(ims))
PY