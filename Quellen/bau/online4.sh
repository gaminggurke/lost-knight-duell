# Online-Test mit vier Instanzen (headless) ueber 127.0.0.1. Aufruf: bash Quellen/bau/online4.sh [test_online_vier.gd]
set -u
T=${1:-test_online_vier.gd}
D=/var/home/cornichon/Downloads/lost-knight-duell
cd $D/Spiel
G="flatpak run --filesystem=$D org.godotengine.Godot --headless --path ."
for r in host a b c; do
  timeout -s KILL 150 $G -s ../Quellen/bau/$T -- $r > /tmp/opencode/online4_$r.log 2>&1 &
  sleep 0.5
done
wait
for r in host a b c; do grep -hE "^T:|SCRIPT|ERROR" /tmp/opencode/online4_$r.log | grep -v "still in use" | head -30; echo; done
