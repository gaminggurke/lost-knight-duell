# Bilder von Eis- und Feuerpfeil: bash Quellen/bau/zustand_bild.sh [ritterin,daemon] -> /tmp/opencode/zustand_bild/
set -u
L=${1:-ritterin,daemon}
D=/var/home/cornichon/Downloads/lost-knight-duell
O=/tmp/opencode/zustand_bild; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_zustand_bild.gd -- $O $L > $O/log.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log.txt | grep -v "still in use" | sort | uniq -c | sort -rn | head -20
cd $O && L=$L python3 -I - <<'PY'
from PIL import Image
import glob, os
for f in os.environ.get('L','ritterin,daemon').split(','):
    fs=sorted(glob.glob(f+'_*.jpg'), key=lambda n:int(n.split('_')[1]))
    if not fs: continue
    ims=[Image.open(x).resize((640,360)) for x in fs]
    m=Image.new('RGB',(3*640,((len(ims)+2)//3)*360))
    for i,im in enumerate(ims): m.paste(im,((i%3)*640,(i//3)*360))
    m.save('zustand_'+f+'.jpg', quality=85)
print('Montagen ok')
PY
