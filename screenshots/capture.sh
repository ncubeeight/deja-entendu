#!/bin/bash
# Captures the built Mac app's screens into $2. Usage: capture.sh <app> <out dir>
# Only runs against demo data in a throwaway home folder.
set -u
here=$(cd "$(dirname "$0")" && pwd); app=$1; out=$2; mkdir -p "$out"
home=$(mktemp -d); python3 "$here/make_demo_data.py" "$home"
ui="$out/uidriver"; swiftc -O "$here/uidriver.swift" -o "$ui" || exit 1
clang -fobjc-arc "$here/retina.m" -framework Foundation -framework CoreGraphics \
  -Wl,-undefined,dynamic_lookup -o "$out/retina" || exit 1
"$out/retina" > "$out/display.txt" 2>&1 & retina=$!
for _ in $(seq 60); do [ -s "$out/display.txt" ] && break; sleep 1; done
echo "display (x y retina): $(cat "$out/display.txt")"
read -r dx dy _ < "$out/display.txt" || { dx=0; dy=0; }
titles=$(cat "$home/Documents/titles.json")
export CFFIXED_USER_HOME=$home
defaults write com.ncubeeight.dejaentendu sampleCustomTitlesJSON -string "$titles"
"$app/Contents/MacOS/Déjà Entendu" \
  -hasCompletedFirstHomeLaunch YES -preferredColorSchemeRawValue light > "$out/app.log" 2>&1 &
pid=$!; sleep 10
place() { "$ui" $pid size "$1" "$2" $((dx + 300)) $((dy + 150)); sleep 1; }
place 1040 650
shot() { sleep 2; screencapture -x -o -l "$("$ui" $pid window)" "$out/$1.png"; "$ui" $pid dump > "$out/$1.txt"; }
tab() { "$ui" $pid click "$1"; sleep 1; "$ui" $pid click "$1"; }  # the first click may only focus the app
tab Home; shot home
tab Samples; shot samples
"$ui" $pid click "Saturday at the market"; shot transcript
"$ui" $pid click demande; shot word
"$ui" $pid click Vocabulary; sleep 1; tab Vocabulary; shot vocabulary
place 800 500
"$ui" $pid click 加油; shot flashcard
place 1040 650
tab Settings; shot settings
sips -g pixelWidth -g pixelHeight "$out"/*.png
kill $pid $retina
