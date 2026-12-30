# Rundflug-Video einer Karte (GPU, headless gamescope, Ultra). Aufruf: bash Quellen/bau/rundflug.sh [karte] [name]
# Ergebnis: ~/Videos/Lost-Knight-Duell Tests/<name>.mp4
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
K=${1:-whitechapel}; N=${2:-${K}_rundflug}
V="$HOME/Videos/Lost-Knight-Duell Tests"
mkdir -p /tmp/opencode/vid "$V"; rm -f /tmp/opencode/vid/$N.avi
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout -s KILL 900 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . --write-movie /tmp/opencode/vid/$N.avi --fixed-fps 30 -s ../Quellen/bau/test_rundflug.gd -- $K > /tmp/opencode/vid/$N.log 2>&1
grep -E "^T:|SCRIPT|ERROR" /tmp/opencode/vid/$N.log | grep -v "still in use" | head -5
VL=$(grep -oE "^T: Vorlauf [0-9]+" /tmp/opencode/vid/$N.log | grep -oE "[0-9]+$" || echo 0)
SS=$(python3 -I -c "import sys; print(round(int(sys.argv[1]) / 30.0 + 0.1, 2))" "${VL:-0}")
ffmpeg -loglevel error -y -ss $SS -i /tmp/opencode/vid/$N.avi -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -movflags +faststart "$V/$N.mp4" && rm -f /tmp/opencode/vid/$N.avi
ls -la "$V/$N.mp4"