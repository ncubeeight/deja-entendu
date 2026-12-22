#!/bin/bash
# Captures the built Mac app's screens into $2. Usage: capture.sh <app> <out dir>
# Only runs against demo data in a throwaway home folder.
set -u
here=$(cd "$(dirname "$0")" && pwd); app=$1; out=$2; mkdir -p "$out"
home=$(mktemp -d); python3 "$here/make_demo_data.py" "$home"
ui="$out/uidriver"; swiftc -O "$here/uidriver.swift" -o "$ui" || exit 1
clang -fobjc-arc "$here/retina.m" -framework Foundation -framework CoreGraphics \
  -Wl,-undefined,dynamic_lookup -o "$out/retina" || exit 1
"$out/retina" > "$out/display.txt" 2>&1 & retina=$!; sleep 8
echo "display (x y retina): $(cat "$out/display.txt")"
read -r dx dy _ < "$out/display.txt" || { dx=0; dy=0; }
titles=$(cat "$home/Documents/titles.json")
export CFFIXED_USER_HOME=$home
defaults write com.ncubeeight.dejaentendu sampleCustomTitlesJSON -string "$titles"
"$app/Contents/MacOS/Déjà Entendu" \
  -hasCompletedFirstHomeLaunch YES -preferredColorSchemeRawValue light > "$out/app.log" 2>&1 &
pid=$!; sleep 10
"$ui" $pid size 1200 750 $((dx + 100)) $((dy + 60))
shot() { sleep 2; screencapture -x -o -l "$("$ui" $pid window)" "$out/$1.png"; "$ui" $pid dump > "$out/$1.txt"; }
shot home
"$ui" $pid click Samples; shot samples
"$ui" $pid click "Saturday at the market" || "$ui" $pid click "Le samedi matin"; shot transcript
"$ui" $pid click connaît; shot word
screencapture -x -D 2 "$out/desktop.png"
kill -0 $pid && "$ui" $pid click Vocabulary; sleep 1; "$ui" $pid click Vocabulary; shot vocabulary
"$ui" $pid click 緣分; shot flashcard
"$ui" $pid click Settings; shot settings
sips -g pixelWidth -g pixelHeight "$out"/*.png
kill $pid $retina
