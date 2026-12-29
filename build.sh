#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/Voxlet.app
identity="-"
if [[ "${1:-}" == "--local" ]]; then
  identity="${VOXLET_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Apple Development:/{print $2}')}"
  if [[ ! "$identity" =~ ^[0-9A-Fa-f]{40}$ ]]; then
    echo "Choose one Apple Development certificate via VOXLET_SIGN_IDENTITY (SHA-1)." >&2
    exit 1
  fi
  app=build/local/Voxlet.app
fi
mkdir -p "$app/Contents/MacOS" build/Voxlet.iconset
cp -R Assets/ "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -z $((size*scale)) $((size*scale)) Icon.png --out "build/Voxlet.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns build/Voxlet.iconset -o "$app/Contents/Resources/Voxlet.icns"
swiftc Keyboard/main.swift -o "$app/Contents/MacOS/VoiceKey"
codesign --force --sign "$identity" "$app/Contents/MacOS/VoiceKey"
swiftc -swift-version 5 -parse-as-library *.swift -o "$app/Contents/MacOS/Voxlet"
codesign --force --sign "$identity" "$app/Contents/Resources/run"
codesign --force --sign "$identity" "$app"
codesign --verify --strict --deep "$app"
