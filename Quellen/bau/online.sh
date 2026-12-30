# Online-Test: zwei Instanzen (headless) ueber 127.0.0.1, Host waehlt Whitechapel. Aufruf: bash Quellen/bau/online.sh [test_online_q.gd] [weiteres Argument fuer beide, z. B. frost]
set -u
T=${1:-test_online.gd}
X=${2:-}
D=/var/home/cornichon/Downloads/lost-knight-duell
cd $D/Spiel
G="flatpak run --filesystem=$D org.godotengine.Godot --headless --path ."
timeout -s KILL 120 $G -s ../Quellen/bau/$T -- host $X > /tmp/opencode/online_host.log 2>&1 &
H=$!
sleep 1
timeout -s KILL 120 $G -s ../Quellen/bau/$T -- gast $X > /tmp/opencode/online_gast.log 2>&1
wait $H
grep -hE "^T:|SCRIPT|ERROR" /tmp/opencode/online_host.log /tmp/opencode/online_gast.log | grep -v "still in use" | head -40