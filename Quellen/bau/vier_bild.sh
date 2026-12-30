# Bilder vom Online-Spiel mit vier: bash Quellen/bau/vier_bild.sh -> /tmp/opencode/vier_bild/
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
O=/tmp/opencode/vier_bild; rm -rf $O; mkdir -p $O
if pgrep -af "steam_app|LostKnight" | grep -v -E "pgrep|gh release|zip -q" >/dev/null; then echo SPIEL_LAEUFT; exit 1; fi
cd $D/Spiel
G="flatpak run --filesystem=$D org.godotengine.Godot --headless --path ."
timeout -s KILL 200 $G -s ../Quellen/bau/test_vier_bild.gd -- host > $O/host.log 2>&1 &
sleep 1
flock /tmp/opencode/gpu.lock timeout 200 gamescope --backend headless -W 1280 -H 720 -r 60 -- flatpak run --env=DISABLE_GAMESCOPE_WSI=1 --unset-env=GAMESCOPE_WAYLAND_DISPLAY --filesystem=$D --filesystem=/tmp/opencode org.godotengine.Godot --display-driver x11 --resolution 1280x720 --path . -s ../Quellen/bau/test_vier_bild.gd -- a > $O/a.log 2>&1 &
sleep 0.5
timeout -s KILL 200 $G -s ../Quellen/bau/test_vier_bild.gd -- b > $O/b.log 2>&1 &
sleep 0.5
timeout -s KILL 200 $G -s ../Quellen/bau/test_vier_bild.gd -- c > $O/c.log 2>&1 &
wait
for r in host a b c; do grep -hE "^T:|SCRIPT|ERROR" $O/$r.log | grep -v "still in use" | sort | uniq -c | head -12; done
