#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/tests
sed '/^final class MeetingCapture/,$d' MeetingAudio.swift >build/tests/Audio.swift
sed -n '1,/^func decode(/{ /^func decode(/!p; }' Engine.swift >build/tests/Types.swift
swiftc -parse-as-library build/tests/Audio.swift build/tests/Types.swift Tests/MeetingMix.swift -o build/tests/mix
build/tests/mix
