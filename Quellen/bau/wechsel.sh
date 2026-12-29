# Kartenwechsel-Test im Spiel (GPU, headless gamescope). Aufruf: bash Quellen/bau/wechsel.sh
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
mkdir -p /tmp/opencode/karte; rm -rf /tmp/opencode/karte/wechsel
if pgrep -af "steam_app|LostKnight" | grep -v pgrep | grep -v "gh release" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout -s KILL 400 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_wechsel.gd > /tmp/opencode/karte/wechsel.log 2>&1
grep -E "^T:|SCRIPT|ERROR|WARNING" /tmp/opencode/karte/wechsel.log | grep -v "still in use" | head -50