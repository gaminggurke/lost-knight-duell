# Testvideo im Spiel (GPU, headless gamescope): Figur sprintet/faellt auf einer freien Flaeche, Kamera folgt.
# Aufruf: bash Quellen/bau/video.sh <ritterin|daemon> <name>   (KLAR=klar: Umhang/Schild aus, naeher; KLAR="klar fall": Fall und Hiebe; KLAR="klar tief": Kamera auf die Stiefel)
# Ergebnis: /tmp/opencode/vid/<name>.mp4 und Einzelbilder /tmp/opencode/vid/<name>/f_*.png (ab Sekunde SS, Standard 5)
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
F=${1:-daemon}; N=${2:-$F}
mkdir -p /tmp/opencode/vid; rm -rf /tmp/opencode/vid/$N.avi /tmp/opencode/vid/$N
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout 300 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . --write-movie /tmp/opencode/vid/$N.avi --fixed-fps 30 -s ../Quellen/bau/test_video.gd -- $F ${KLAR:-} 2>&1 | grep -E "^T:|SCRIPT|ERROR" | grep -v "still in use" | head -8
ls -la /tmp/opencode/vid/$N.avi || exit 1
ffmpeg -loglevel error -y -i /tmp/opencode/vid/$N.avi -c:v libx264 -pix_fmt yuv420p -crf 22 /tmp/opencode/vid/$N.mp4
mkdir -p /tmp/opencode/vid/$N && ffmpeg -loglevel error -y -i /tmp/opencode/vid/$N.avi -ss ${SS:-5} -vf "fps=6,scale=426:240" /tmp/opencode/vid/$N/f_%03d.png
ls /tmp/opencode/vid/$N | wc -l