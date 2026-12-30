#!/bin/bash
# Baut die Toene der Bogenschuetzinnen: roh (USC-Aufnahmen, CC0, roh_laden.sh) -> an -> bogen_toene.py -> wav -> Spiel/ton/*.ogg
set -eu
T=/var/home/cornichon/Downloads/lost-knight-duell/Quellen/ton
cd $T; mkdir -p an wav; rm -f wav/*
for f in roh/*.wav; do b=$(basename "$f" .wav); [ -f an/$b.f32 ] || ffmpeg -nostdin -v error -y -i "$f" -ac 1 -ar 44100 -f f32le an/$b.f32; done
flatpak run --filesystem=$T org.blender.Blender -b --factory-startup --python $T/bogen_toene.py 2>&1 | grep -E 'TON|ZEITEN|Error|Traceback|File "/var|line'
for f in wav/*.wav; do ffmpeg -nostdin -v error -y -i $f -c:a libvorbis -q:a 5 $T/../../Spiel/ton/$(basename $f .wav).ogg; done
ls wav | wc -l
