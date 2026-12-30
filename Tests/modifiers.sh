#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
qa=$(mktemp -d "$PWD/build/modifiers.XXXXXX")
sed '/^@main struct Voxlet/,$d' UI.swift > "$qa/TestUI.swift"
swiftc Engine.swift HUD.swift MeetingAudio.swift Meetings.swift Modifier.swift \
  Permissions.swift Shortcut.swift VoiceKey.swift Updates.swift "$qa/TestUI.swift" Tests/main.swift -o "$qa/test"
"$qa/test"
