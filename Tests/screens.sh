#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
qa=$(mktemp -d "$PWD/build/visual.XXXXXX")
mkdir "$qa/screens"
# Compile an isolated copy. No hotkey registration, device lookup or permission prompts.
sed '/^@main struct Voxlet/,$d; s/^let micName = .*/let micName = "Системный микрофон"/' UI.swift > "$qa/UI.swift"
sed -e '/^let root = /,/^  \.appendingPathComponent/c\
let root = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("fixture")
' -e '/^    bind()$/d' -e '/^    setupVoice()$/d' Engine.swift > "$qa/Engine.swift"
sed -e 's/private var microphone = MicrophoneAccess.status/private var microphone = AVAuthorizationStatus.authorized/' \
  -e 's/private var accessibility = AXIsProcessTrusted()/private var accessibility = true/' \
  -e 's/private var audio: MeetingAccess = .unknown/private var audio: MeetingAccess = .allowed/' \
  -e '/^  func refresh(force: Bool = false) {/,/^  }$/c\
  func refresh(force: Bool = false) {}
' Permissions.swift > "$qa/Permissions.swift"
grep -q 'appendingPathComponent("fixture")' "$qa/Engine.swift"
swiftc -parse-as-library "$qa"/*.swift HUD.swift MeetingAudio.swift Meetings.swift Modifier.swift Shortcut.swift VoiceKey.swift Updates.swift Tests/Snapshots.swift -o "$qa/VisualTest"
"$qa/VisualTest" "$qa/screens"
