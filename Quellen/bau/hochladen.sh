# Neue Zips in das Release v0.1 hochladen, ohne Luecke: erst unter Zwischennamen (..._neu.zip), nach Pruefung der Groesse
# die alte Datei loeschen und die neue umbenennen. Windows zuerst (Mitspieler), dann Linux. Protokoll: /tmp/opencode/upload2.log
# Aufruf: bash Quellen/bau/hochladen.sh [PID eines laufenden Uploads, auf den gewartet wird]
set -u
D=/var/home/cornichon/Downloads/lost-knight-duell
R=gaminggurke/lost-knight-duell
GH=$HOME/.local/bin/gh
L=/tmp/opencode/upload2.log
cd $D
log() { echo "$(date +%T) $*" >> $L; }
if [ -n "${1:-}" ]; then
  log "warte auf laufenden Upload (PID $1)"
  while kill -0 "$1" 2>/dev/null; do sleep 20; done
  log "alter Upload beendet"
fi
mkdir -p Export/hoch
asset() { $GH api repos/$R/releases/tags/v0.1 --jq ".assets[] | select(.name==\"$1\") | \"\(.id) \(.size) \(.state)\""; }
for z in LostKnightDuell_Windows LostKnightDuell_Linux; do
  neu=${z}_neu.zip
  rm -f Export/hoch/$neu
  ln Export/$z.zip Export/hoch/$neu   # feste Verknuepfung: ein neuer Export aendert diese Datei nicht mehr
  gross=$(stat -c %s Export/hoch/$neu)
  ok=0
  for versuch in 1 2 3 4 5; do
    log "Start $neu ($gross Byte), Versuch $versuch"
    if $GH release upload v0.1 Export/hoch/$neu --clobber >> $L 2>&1; then
      read id sz st <<< "$(asset $neu)"
      if [ "${sz:-0}" = "$gross" ] && [ "${st:-}" = "uploaded" ]; then ok=1; break; fi
      log "Groesse passt nicht: ${sz:-?} statt $gross (${st:-?})"
    fi
    sleep 60
  done
  if [ $ok != 1 ]; then log "FEHLER $neu nicht hochgeladen"; continue; fi
  read alt_id alt_sz alt_st <<< "$(asset $z.zip)"
  if [ -n "${alt_id:-}" ]; then $GH api -X DELETE repos/$R/releases/assets/$alt_id >> $L 2>&1 && log "alte $z.zip geloescht"; fi
  $GH api -X PATCH repos/$R/releases/assets/$id -f name=$z.zip --jq '.name + " " + (.size|tostring)' >> $L 2>&1 && log "OK $z.zip ist jetzt die neue Fassung"
  rm -f Export/hoch/$neu
done
$GH release view v0.1 --json assets --jq '.assets[] | "\(.name) \(.size) \(.state)"' >> $L 2>&1
log FERTIG