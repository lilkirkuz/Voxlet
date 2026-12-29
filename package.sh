#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
name="Voxlet-$version-arm64.dmg"
stage=$(mktemp -d "$PWD/build/dmg.XXXXXX")
ditto --noextattr --noqtn build/Voxlet.app "$stage/Voxlet.app"
ln -s /Applications "$stage/Applications"
codesign --verify --deep --strict "$stage/Voxlet.app"
hdiutil create -quiet -volname "Voxlet $version" -srcfolder "$stage" -fs HFS+ -format UDZO "$stage.dmg"
hdiutil verify -quiet "$stage.dmg"
mv "$stage.dmg" "build/$name"
(cd build && shasum -a 256 "$name" > "$name.sha256")
echo "build/$name"
