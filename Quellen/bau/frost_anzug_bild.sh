# Frontbilder Anzug/Struempfe Frost: bash Quellen/bau/frost_anzug_bild.sh -> /tmp/opencode/frost_anzug_bild/ (+ frost_anzug.jpg)
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
O=/tmp/opencode/frost_anzug_bild; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_frost_anzug_bild.gd -- $O > $O/log.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log.txt | grep -v "still in use" | head -20
cd $O && python3 -I - <<'PY'
from PIL import Image
import glob
fs=sorted(glob.glob('*_*.jpg'), key=lambda n:int(n.split('_')[0]))
ims=[Image.open(x).crop((320,0,960,720)).resize((427,480)) for x in fs]
m=Image.new('RGB',(4*427,((len(ims)+3)//4)*480))
for i,im in enumerate(ims): m.paste(im,((i%4)*427,(i//4)*480))
m.save('frost_anzug.jpg', quality=88)
print('Montage ok', len(ims), fs)
PY