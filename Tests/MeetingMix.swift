import AVFoundation

@main struct MixTest {
  static func main() throws {
    let mix = try MeetingMix(both: true)
    defer { mix.discard() }
    let inputs = [MonoInput(), MonoInput()]
    for step in 0..<300 {
      if step == 100 {
        mix.pause(true, at: 1)
        try mix.add([0.98], track: 1, at: 1.2)
        mix.pause(false, at: 3)
      }
      for channel in [1, 0] {
        let rate = channel == 0 ? 44100 : 48000
        let channels = channel == 0 ? 1 : 2
        let format = AVAudioFormat(
          standardFormatWithSampleRate: Double(rate), channels: AVAudioChannelCount(channels))!
        let buffer = AVAudioPCMBuffer(
          pcmFormat: format, frameCapacity: AVAudioFrameCount(rate / 100))!
        buffer.frameLength = buffer.frameCapacity
        let level: Float = channel == 0 ? 0.25 : 0.5
        for c in 0..<channels {
          for i in 0..<Int(buffer.frameLength) {
            buffer.floatChannelData![c][i] =
              (step / 100 == 1 || step / 100 == channel * 2) ? level : 0
          }
        }
        let x = try inputs[channel].convert(buffer)
        try mix.add(x, track: channel, at: Double(step) / 100 + (step >= 100 ? 2 : 0))
      }
    }
    try mix.finish()
    let file = try AVAudioFile(forReading: mix.url)
    let samples = AVAudioPCMBuffer(
      pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: samples)
    let points = [8000, 24000, 40000].map { samples.floatChannelData![0][$0] }
    print(file.length, points)
    guard abs(Int(file.length) - 48000) < 120, abs(points[0] - 0.17) < 0.01,
      abs(points[1] - 0.51) < 0.01, abs(points[2] - 0.34) < 0.01
    else { exit(1) }
    let solo = try MeetingMix(both: false)
    defer { solo.discard() }
    try solo.add([0.5, 0.25], track: 1, at: 0)
    try solo.finish()
    precondition(solo.received == [false, true])
    print("PASS")
  }
}
