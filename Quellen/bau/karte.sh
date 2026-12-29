# Karten-Test im Spiel (GPU, headless gamescope): Bilder von festen Blickpunkten und Leistungswerte.
# Aufruf: bash Quellen/bau/karte.sh <ruinen|whitechapel> <name> [stufe]   Ergebnis: /tmp/opencode/karte/<name>/*.png
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
K=${1:-whitechapel}; N=${2:-$K}
mkdir -p /tmp/opencode/karte; rm -rf /tmp/opencode/karte/$N
if pgrep -af "steam_app|LostKnight" | grep -v pgrep | grep -v "gh release" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
timeout 400 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_karte.gd -- $K $N ${3:-} 2>&1 | grep -E "^T:|SCRIPT|ERROR" | grep -v "still in use" | head -40
ls /tmp/opencode/karte/$N | wc -l