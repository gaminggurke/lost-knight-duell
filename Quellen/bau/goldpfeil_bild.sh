# Bilder vom Goldpfeil (Q der Bogenschuetzinnen): bash Quellen/bau/goldpfeil_bild.sh ["frost flamme"] -> /tmp/opencode/goldpfeil_bild/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
O=/tmp/opencode/goldpfeil_bild; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
for F in ${1:-frost flamme}; do
flock /tmp/opencode/gpu.lock timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_goldpfeil_bild.gd -- $O $F > $O/log_$F.txt 2>&1; grep -E "^T:|SCRIPT|ERROR" $O/log_$F.txt | grep -v "still in use" | sort | uniq -c | sort -rn | head -24
done
cd $O && python3 -I - <<'PY'
from PIL import Image
import glob
for f in ('frost','flamme'):
    fs=sorted(glob.glob(f+'_*.jpg'), key=lambda n:int(n.split('_')[1]))
    if not fs: continue
    ims=[Image.open(x).resize((640,360)) for x in fs]
    m=Image.new('RGB',(3*640,((len(ims)+2)//3)*360))
    for i,im in enumerate(ims): m.paste(im,((i%3)*640,(i//3)*360))
    m.save('goldpfeil_'+f+'.jpg', quality=85)
print('Montagen ok')
PY
