#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
qa=$(mktemp -d "$PWD/build/dictation-test.XXXXXX")
cp Assets/{run,ru.tzf,vad.onnx} "$qa/"
say -v Milena -o "$qa/speech.aiff" 'Сегодня хорошая погода. Это проверка голосового ввода.'
# Keep the F5 callback, toggle, stop, decode, and delivery paths. Substitute only
# OS boundaries: hardware, hotkey registration, GUI, focus, storage and clipboard.
sed '/^@main struct Voxlet/,$d; s/^let micName = .*/let micName = "Fixture"/' UI.swift > "$qa/UI.swift"
# Keep actual window lifecycle and menu actions. Don't steal the desktop's
# foreground while exercising the fixture (never opens the user's Voxlet).
sed -n '/^final class Lifecycle:/,$p' UI.swift | sed '/^    NSApp.activate(ignoringOtherApps: true)$/d' >> "$qa/UI.swift"
sed '/^  func showHUD() {/,/^  }$/c\
  func showHUD() {}
' HUD.swift > "$qa/HUD.swift"
sed '/^  func start() -> String? {/,/^  }$/c\
  func start() -> String? { nil }
' VoiceKey.swift > "$qa/VoiceKey.swift"
sed -e '/^let root = /,/^  \.appendingPathComponent/c\
let root = Bundle.main.resourceURL!.appendingPathComponent("fixture")
' -e 's/let prefs = UserDefaults.standard/let prefs = UserDefaults(suiteName: UUID().uuidString)!/' \
  -e 's/board: NSPasteboard = .general/board: NSPasteboard = testBoard/' \
  -e '/^    bind()$/d' -e '/^    setupVoice()$/d' \
  -e 's/let ok = await MicrophoneAccess.ensure()/let ok = true/' \
  -e 's/AVAudioRecorder/FixtureRecorder/g' \
  -e '/^  static func capture() -> Self {/,/^  }$/c\
  static func capture() -> Self { fixtureTarget }
' Engine.swift > "$qa/Engine.swift"
if grep -E 'AVAudioRecorder|MicrophoneAccess.ensure|applicationSupportDirectory|\.general|^    (bind|setupVoice)\(\)' "$qa/Engine.swift"; then exit 1; fi
grep -q 'func start() -> String? { nil }' "$qa/VoiceKey.swift"
grep -q 'func showHUD() {}' "$qa/HUD.swift"
grep -q 'capture() -> Self { fixtureTarget }' "$qa/Engine.swift"
swiftc -parse-as-library "$qa"/*.swift MeetingAudio.swift Meetings.swift Modifier.swift \
  Permissions.swift Shortcut.swift Updates.swift Tests/Dictation.swift -o "$qa/test"
"$qa/test"
