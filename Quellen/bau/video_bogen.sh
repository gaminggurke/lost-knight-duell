# Vorstellungsvideo einer Bogenschuetzin (GPU, Movie-Modus mit Ton): bash Quellen/bau/video_bogen.sh <frost|flamme> [name]
# Ergebnis: /tmp/opencode/vid/<name>.mp4, Kontrollbilder /tmp/opencode/vid/<name>/f_*.jpg (2 je Sekunde) und Uebersicht <name>/uebersicht.jpg
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=${1:-flamme}; N=${2:-${F}_video}
mkdir -p /tmp/opencode/vid; rm -rf /tmp/opencode/vid/$N.avi /tmp/opencode/vid/$N
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
flock /tmp/opencode/gpu.lock timeout 600 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . --write-movie /tmp/opencode/vid/$N.avi --fixed-fps 30 -s ../Quellen/bau/test_video_bogen.gd -- $F > /tmp/opencode/vid/$N.log 2>&1
grep -E "^T:|SCRIPT|ERROR" /tmp/opencode/vid/$N.log | grep -v "still in use" | sort | uniq -c | sort -rn | head -8
ls -la /tmp/opencode/vid/$N.avi || exit 1
# ab dem Start der Vorfuehrung (Bildnummer aus dem Log, 30 Bilder je Sekunde), Menue und Ladebild weg
AB=$(grep -o "^T: start .* bild [0-9]*" /tmp/opencode/vid/$N.log | grep -o "[0-9]*$" | head -1)
SS=$(python3 -I -c "print(round(max(0, int('${AB:-0}') - 3) / 30.0, 3))")
echo "Schnitt ab $SS s"
ffmpeg -loglevel error -y -ss $SS -i /tmp/opencode/vid/$N.avi -c:v libx264 -pix_fmt yuv420p -crf 21 -c:a aac -b:a 160k -af "afade=t=in:d=0.3" /tmp/opencode/vid/$N.mp4
mkdir -p /tmp/opencode/vid/$N && ffmpeg -loglevel error -y -i /tmp/opencode/vid/$N.mp4 -vf "fps=2,scale=320:180" /tmp/opencode/vid/$N/f_%03d.jpg
cd /tmp/opencode/vid/$N && python3 -I - <<'PY'
from PIL import Image, ImageDraw
import glob
fs=sorted(glob.glob('f_*.jpg'))
ims=[Image.open(x) for x in fs]
c=8
m=Image.new('RGB',(c*320,((len(ims)+c-1)//c)*180))
for i,im in enumerate(ims):
    ImageDraw.Draw(im).text((4,4),'%.1f s'%(i*0.5),fill=(255,255,0))
    m.paste(im,((i%c)*320,(i//c)*180))
m.save('uebersicht.jpg',quality=82)
print('Bilder', len(ims))
PY
ffprobe -v error -show_entries format=duration:stream=codec_type -of csv=p=0 /tmp/opencode/vid/$N.mp4 | tr '\n' ' '; echo
