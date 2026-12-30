# Nahaufnahmen in Ruhelage: bash Quellen/bau/nah.sh <figur> <name> <liste.txt> [ult] -> /tmp/opencode/fo/<name>/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=$1; N=$2; L=$3; X="${4:-} ${5:-}"
O=/tmp/opencode/fo/$N; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_nah.gd -- $F $O $L $X 2>&1 | grep -E "^T:|SCRIPT|ERROR" | grep -v "still in use" | head -8
cd $O && python3 - <<'PY'
from PIL import Image
import glob
fs=sorted(glob.glob('*.jpg'))
fs=[f for f in fs if not f.startswith('bogen')]
ims=[Image.open(f).resize((640,360)) for f in fs]
for k in range(0,len(ims),9):
    part=ims[k:k+9]
    m=Image.new('RGB',(3*640,((len(part)+2)//3)*360))
    for i,im in enumerate(part): m.paste(im,((i%3)*640,(i//3)*360))
    m.save('bogen_%d.jpg'%(k//9))
print('Boegen',(len(ims)+8)//9, fs)
PY