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
pid=$!
place() { "$ui" $pid size 960 600 $((dx + 300)) $((dy + 150)); }
for _ in $(seq 60); do place > /dev/null && break; sleep 1; done
sleep 3; place
shot() { sleep 2; screencapture -x -o -l "$("$ui" $pid window)" "$out/$1.png"; "$ui" $pid dump > "$out/$1.txt"; }
"$ui" $pid click Home; sleep 1; "$ui" $pid click Home; shot home  # the first click may only focus the app
"$ui" $pid click Samples; shot samples
"$ui" $pid click "Saturday at the market"; shot transcript
"$ui" $pid click demande; shot word
"$ui" $pid click Vocabulary; sleep 1; "$ui" $pid click Vocabulary; shot vocabulary
"$ui" $pid click 加油; shot flashcard
# A card with no definition box, to check the layout doesn't depend on it.
"$ui" $pid click Back || "$ui" $pid click Vocabulary; sleep 1
"$ui" $pid click 夜市; shot flashcard-plain
"$ui" $pid click Settings; shot settings-top; "$ui" $pid scroll 640; shot settings
# Change the text size live and check the other screens follow.
"$ui" $pid scroll -2000; "$ui" $pid click "Text Size" right; sleep 1
"$ui" $pid dump | grep -i menu | tail -12; screencapture -x "$out/textsize-menu.png"
"$ui" $pid click Largest || "$ui" $pid keys 125 125 36  # down, down, return
shot settings-largest
"$ui" $pid click Home; shot home-largest
"$ui" $pid click Samples; sleep 1; "$ui" $pid click Samples; sleep 1
"$ui" $pid click "Saturday at the market"; sleep 1; "$ui" $pid click demande; shot word-largest
"$ui" $pid click Vocabulary; sleep 1; "$ui" $pid click Vocabulary; sleep 1
"$ui" $pid click 加油; shot flashcard-largest
sips -g pixelWidth -g pixelHeight "$out"/*.png
kill $pid $retina
