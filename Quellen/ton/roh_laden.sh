#!/bin/bash
# Laedt die Rohaufnahmen fuer bogen_toene.py nach Quellen/ton/roh/ (nicht im Repo).
# Alle aus den USC-Klangbibliotheken auf archive.org, Lizenz CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/).
set -eu
T=/var/home/cornichon/Downloads/lost-knight-duell/Quellen/ton
mkdir -p $T/roh
while IFS='|' read -r name item datei; do
  [ -z "$name" ] && continue
  [ -f "$T/roh/$name.wav" ] && continue
  url="https://archive.org/download/$item/$(python3 -I -c 'import sys, urllib.parse; print("/".join(urllib.parse.quote(t) for t in sys.argv[1].split("/")))' "$datei")"
  curl -sfL -o "$T/roh/$name.wav.tmp" "$url" && mv -f "$T/roh/$name.wav.tmp" "$T/roh/$name.wav"
done <<'LISTE'
bogen_schiessen|SSE_Library_WEAPONS|ARROW/WEAPArro_Shooting arrows from bow; indoors_CS_USC.wav
pfeil_hartholz|SSE_Library_WEAPONS|ARROW/WEAPArro_Arrow being shot into hard wood_CS_USC.wav
pfeil_pfosten|SSE_Library_WEAPONS|ARROW/WEAPArro_Hard arrow thud into wooden po_CS_USC.wav
pfeil_weichholz|SSE_Library_WEAPONS|ARROW/WEAPArro_Hard arrow thuds into soft wood_CS_USC.wav
pfeil_person|SSE_Library_WEAPONS|ARROW/WEAPArro_Shooting person with arrow_CS_USC.wav
pfeil_vorbei|SSE_Library_WEAPONS|ARROW/WEAPArro_Five arrows whoosh by_CS_USC.wav
pfeil_flug_treffer|SSE_Library_WEAPONS|ARROW/WEAPArro_Arrows fly & hit; indoors_CS_USC.wav
armbrust|SSE_Library_WEAPONS|BOW/WEAPBow_Cross bow load and shot_CS_USC.wav
knarren_holz|Red_Library_Creaks|R04-51-Creaky Wood.wav
knarren_leicht|Red_Library_Foley_Props_2|R22-34-Light Wood Creaks.wav
bogen_gezupft|Red_Library_Foley_Props_3|R25-12-Large Plucked Bow on Wood.wav
gummi_zupfen|Red_Library_Foley_Props_3|R25-13-Pluck Rubber Band.wav
knistern_knirschen|Red_Library_Foley_Props_4|R04-38-Crackling and Crunching.wav
eis_fallen|SSE_Library_ICE|CRASH & DEBRIS/ICECrsh_Dropping large piece of ice onto cement;_CS_USC.wav
eis_krach|SSE_Library_ICE|CRASH & DEBRIS/ICECrsh_Cement slab falling onto ice; ice crash;_CS_USC.wav
glas_klein|SSE_Library_GLASS|CRASH & DEBRIS/GLASCrsh_Small glass breaks_CS_USC.wav
feuer_wusch|SSE_Library_FIRE|WHOOSH/FIREWhsh_Flare whoosh_CS_USC.wav
feuer_knistern|SSE_Library_FIRE|BURNING/FIREBurn_Heavy fire crackle_CS_USC.wav
wusch|SSE_Library_SWOOSHES|SWISH/SWSH_Processed swishes_CS_USC.wav
schimmer|SSE_Library_MAGIC|SHIMMER/MAGShim_Genie appearing from and returning to a bottle_CS_USC.wav
LISTE
ls $T/roh | wc -l
