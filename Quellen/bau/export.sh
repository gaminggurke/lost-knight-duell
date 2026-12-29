# Spiel exportieren (Linux + Windows) und die Zips fuer den Mitspieler bauen. Aufruf: bash Quellen/bau/export.sh
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
G="flatpak run --filesystem=$D org.godotengine.Godot --headless --path ."
cd $D/Spiel
$G --export-release "Linux" ../Export/neu.x86_64 > /tmp/opencode/export_linux.log 2>&1; grep -E "ERROR|Fehler|error:" /tmp/opencode/export_linux.log | grep -v "still in use" | head -5
$G --export-release "Windows" ../Export/Windows/neu.exe > /tmp/opencode/export_win.log 2>&1; grep -E "ERROR|Fehler|error:" /tmp/opencode/export_win.log | grep -v "still in use" | head -5
cd $D/Export
ls -la neu.* Windows/neu.* 2>&1
[ -s neu.x86_64 ] && [ -s Windows/neu.exe ] || { echo EXPORT_FEHLT; exit 1; }
mv -f neu.x86_64 LostKnightDuell.x86_64 && mv -f Windows/neu.exe Windows/LostKnightDuell.exe
rm -f neu_Linux.zip neu_Windows.zip
zip -q -j neu_Linux.zip LostKnightDuell.x86_64 libsteam_api.so steam_appid.txt && mv -f neu_Linux.zip LostKnightDuell_Linux.zip
(cd Windows && zip -q -j ../neu_Windows.zip LostKnightDuell.exe steam_api64.dll steam_appid.txt) && mv -f neu_Windows.zip LostKnightDuell_Windows.zip
ls -la LostKnightDuell_Linux.zip LostKnightDuell_Windows.zip
echo EXPORT_OK