#!/bin/bash
# Compile Murmure et assemble dist/Murmure.app
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product Murmure
bin="$(swift build -c release --show-bin-path)"

app="dist/Murmure.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Frameworks"
cp Info.plist "$app/Contents/Info.plist"
cp "$bin/Murmure" "$app/Contents/MacOS/Murmure"
cp -R "$bin/whisper.framework" "$app/Contents/Frameworks/"

# Signature locale : suffisante pour une appli compilée sur ce Mac.
codesign --force --sign - "$app/Contents/Frameworks/whisper.framework"
codesign --force --sign - "$app"
echo "OK : $PWD/$app"
