# Fotos einer Figur von allen Seiten: bash Quellen/bau/fotos.sh <ritterin|daemon> <name> [ult]  -> /tmp/opencode/fo/<name>/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=$1; N=$2; X=${3:-}
O=/tmp/opencode/fo/$N; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_fotos.gd -- $F $O $X 2>&1 | grep -E "^T:|SCRIPT|ERROR" | grep -v "still in use" | head -8
cd $O && python3 - <<'PY'
from PIL import Image
import glob
for p in ('g','h','o','k'):
    fs=sorted(glob.glob(p+'[0-9]*.jpg'))
    if not fs: continue
    ims=[Image.open(f).resize((480,270)) for f in fs]
    m=Image.new('RGB',(4*480,((len(ims)+3)//4)*270))
    for i,im in enumerate(ims): m.paste(im,((i%4)*480,(i//4)*270))
    m.save('bogen_'+p+'.jpg')
print('Boegen ok')
PY