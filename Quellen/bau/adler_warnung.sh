# Adler-Warnung im Bild: bash Quellen/bau/adler_warnung.sh [frost ritterin] -> /tmp/opencode/adler_warnung/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
O=/tmp/opencode/adler_warnung; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
for f in ${@:-frost ritterin}; do
flock /tmp/opencode/gpu.lock timeout 120 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_adler_warnung.gd -- $O $f > $O/log_$f.txt 2>&1; grep -hE "^T:|SCRIPT|ERROR" $O/log_$f.txt | grep -v "still in use" | head -5
done
