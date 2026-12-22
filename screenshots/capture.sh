#!/bin/bash
# Captures the built Mac app's screens into $2. Usage: capture.sh <app> <out dir>
# Only runs against demo data in a throwaway home folder.
set -u
here=$(cd "$(dirname "$0")" && pwd); app=$1; out=$2; mkdir -p "$out"
home=$(mktemp -d); python3 "$here/make_demo_data.py" "$home"
ui="$out/uidriver"; swiftc -O "$here/uidriver.swift" -o "$ui" || exit 1
"$ui" info | tee "$out/info.txt"
CFFIXED_USER_HOME=$home "$app/Contents/MacOS/Déjà Entendu" \
  -hasCompletedFirstHomeLaunch YES -preferredColorSchemeRawValue light \
  -sampleCustomTitlesJSON "$(cat "$home/Documents/titles.json")" > "$out/app.log" 2>&1 &
pid=$!; sleep 12
"$ui" $pid size 1440 900
shot() { sleep 2; screencapture -x -o -l "$("$ui" $pid window)" "$out/$1.png"; "$ui" $pid dump > "$out/$1.txt"; }
screencapture -x "$out/desktop.png"
shot home
"$ui" $pid click Samples; shot samples
"$ui" $pid click "Saturday at the market"; shot transcript
"$ui" $pid click Vocabulary; shot vocabulary
"$ui" $pid click 緣分; shot flashcard
"$ui" $pid click Settings; shot settings
sips -g pixelWidth -g pixelHeight "$out"/*.png
kill $pid
