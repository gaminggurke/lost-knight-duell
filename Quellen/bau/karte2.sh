# Karte 2 (Whitechapel) komplett neu bauen: Blender-Quelle -> Godot. Dauert etwa 20 bis 30 Minuten.
# Aufruf: bash Quellen/bau/karte2.sh [Whitechapel-Ordner]   (Standard: ~/Downloads/zweite map, wird nur gelesen)
# 1 karte2_roh.py: Quelle aufraeumen   2 karte2_bau.py: optimieren, Abschluss-Haeuser, Spielfeld, glTF-Export
# 3 karte2_jpeg.py: JPEG-Zusatzbloecke weg (Godot scheitert an Blenders ICC)   4 nach Spiel/modelle/karte2 kopieren
# 5 Godot-Import, Importeinstellungen (karte2_import.py), Bilder neu importieren, Fehlschlaege wiederholen
# 6 die Szene erst NACH den Bildern neu importieren (sonst fehlen ihr die Farbtexturen)   7 Pruefung
set -eu
D=/var/home/cornichon/Downloads/lost-knight-duell
Q=${1:-/var/home/cornichon/Downloads/zweite map}
B=$D/Quellen/bau
W=$B/work
Z=$D/Spiel/modelle/karte2
blender() { flatpak run --filesystem=/tmp/opencode --filesystem="$D" --filesystem="$Q:ro" org.blender.Blender -b -Y "$@"; }
godot() { (cd "$D/Spiel" && flatpak run --filesystem="$D" org.godotengine.Godot --headless --path . "$@" > /tmp/opencode/karte2_import.log 2>&1 || true); }
mkdir -p "$W" /tmp/opencode
echo "1/7 Quelle aufraeumen"
blender "$Q/source/Whitechapel.blend" --python "$B/karte2_roh.py" -- "$Q/textures" "$W" 2>&1 | grep -E "^(BILDER|WEG|ROH)" || true
test -f "$W/karte2_roh.blend"
echo "2/7 optimieren und exportieren"
blender --python "$B/karte2_bau.py" -- "$W" "$D/Spiel" 2>&1 | grep -E "^(VORHER|NACHHER|ABSCHLUSS|FELD Vieleck|LAMPEN|EXPORT)" || true
test -f "$W/karte2_gltf/karte2.gltf"
echo "3/7 JPEGs saeubern"
python3 -I "$B/karte2_jpeg.py" "$W/karte2_gltf/tex"
echo "4/7 kopieren"
mkdir -p "$Z/tex"
cp -f "$W/karte2_gltf/karte2.gltf" "$W/karte2_gltf/karte2.bin" "$Z/"
cp -f "$W/karte2_gltf/tex/"* "$Z/tex/"
echo "5/7 Bilder importieren"
godot --import
python3 -I "$B/karte2_import.py" "$Z/tex"
for f in "$Z"/tex/*.import; do n=$(basename "$f" .import); rm -f "$D/Spiel/.godot/imported/$n"-*.md5; done
godot --import
(cd "$D/Spiel" && python3 -I "$B/karte2_zurueck.py" modelle/karte2/tex)
godot --import
echo "6/7 Szene neu importieren"
rm -f "$D/Spiel/.godot/imported/karte2.gltf"-*.md5
godot --import
echo "7/7 Pruefung"
(cd "$D/Spiel" && python3 -I "$B/karte2_pruef.py" modelle/karte2/tex)
ls -la "$D/Spiel/.godot/imported/" | grep "karte2.gltf" || echo "FEHLER: Szene nicht importiert"