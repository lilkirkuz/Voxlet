import AVFoundation
import ScreenCaptureKit

enum MeetingSource: Int, CaseIterable {
  case both, mic, system
  var label: String { ["Оба источника", "Микрофон", "Звук Mac"][rawValue] }
  var microphone: Bool { self != .system }
  static var selected: Self { Self(rawValue: prefs.integer(forKey: "meetingSource")) ?? .both }
}

// Convert each stream independently: the microphone can use its own sample rate and channel layout.
final class MonoInput {
  static let mono = AVAudioFormat(standardFormatWithSampleRate: 16000, channels: 1)!
  private var converter: AVAudioConverter?
  func samples(_ sample: CMSampleBuffer) throws -> [Float] {
    guard let desc = sample.formatDescription else { return [] }
    let fmt = AVAudioFormat(cmAudioFormatDescription: desc)
    guard
      let pcm = AVAudioPCMBuffer(
        pcmFormat: fmt, frameCapacity: AVAudioFrameCount(sample.numSamples))
    else { throw Failure("Неизвестный формат звука") }
    pcm.frameLength = pcm.frameCapacity
    guard
      CMSampleBufferCopyPCMDataIntoAudioBufferList(
        sample, at: 0, frameCount: Int32(sample.numSamples), into: pcm.mutableAudioBufferList)
        == noErr
    else { throw Failure("Ошибка чтения аудио") }
    return try convert(pcm)
  }
  func convert(_ pcm: AVAudioPCMBuffer) throws -> [Float] {
    if converter?.inputFormat != pcm.format {
      converter = AVAudioConverter(from: pcm.format, to: Self.mono)
      converter?.downmix = true
    }
    let frames =
      AVAudioFrameCount(ceil(Double(pcm.frameLength) * 16000 / pcm.format.sampleRate)) + 128
    guard let converter, let buffer = AVAudioPCMBuffer(pcmFormat: Self.mono, frameCapacity: frames)
    else { throw Failure("Не удалось преобразовать звук") }
    var supplied = false
    var error: NSError?
    let status = converter.convert(to: buffer, error: &error) { _, flag in
      if supplied {
        flag.pointee = .noDataNow
        return nil
      }
      supplied = true
      flag.pointee = .haveData
      return pcm
    }
    if status == .error { throw error ?? Failure("Ошибка преобразования звука") }
    return Array(
      UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
  }
}

// A short look-behind window absorbs differences in delivery time between the two streams.
final class MeetingMix {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString + ".wav")
  private var file: AVAudioFile?
  private var pending = [Float]()
  private var written = 0
  private var next = [Int?](repeating: nil, count: 2)
  private var epoch: Double?
  private var pausedAt: Double?
  private var skipped = 0.0
  private var latest = [Double](repeating: -100, count: 2)
  private var peaks = [Float](repeating: 0, count: 2)
  private(set) var received = [false, false]
  private let both: Bool
  init(both: Bool) throws {
    self.both = both
    file = try AVAudioFile(
      forWriting: url,
      settings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
      ])
  }
  func pause(_ value: Bool, at time: Double) {
    if value {
      pausedAt = time
    } else if let start = pausedAt {
      if epoch != nil { skipped += max(0, time - start) }
      pausedAt = nil
      next = [nil, nil]
    }
  }
  func add(_ samples: [Float], track: Int, at time: Double) throws {
    guard pausedAt == nil, !samples.isEmpty, time.isFinite else { return }
    if epoch == nil { epoch = time }
    let offset = time - epoch! - skipped
    guard offset.isFinite, abs(offset) < 86400 else { throw Failure("Ошибка синхронизации аудио") }
    var pos = Int((offset * 16000).rounded())
    if let n = next[track], abs(n - pos) < 160 { pos = n }
    next[track] = pos + samples.count
    received[track] = true
    latest[track] = time
    peaks[track] = samples.reduce(Float(0)) { max($0, abs($1)) }
    while pos - written > 32000 { try flush(16000) }
    let start = pos - written
    let need = start + samples.count
    guard need > 0 else { return }
    if pending.count < need {
      pending.append(contentsOf: repeatElement(Float(0), count: need - pending.count))
    }
    let gain: Float = both ? 0.68 : 1
    for i in max(0, -start)..<samples.count { pending[start + i] += samples[i] * gain }
    if pending.count >= 16000 { try flush(8000) }
  }
  private func flush(_ count: Int) throws {
    guard count > 0, let file,
      let b = AVAudioPCMBuffer(pcmFormat: MonoInput.mono, frameCapacity: AVAudioFrameCount(count))
    else { return }
    b.frameLength = b.frameCapacity
    let out = b.floatChannelData![0]
    for i in 0..<count { out[i] = i < pending.count ? min(0.999, max(-0.999, pending[i])) : 0 }
    try file.write(from: b)
    pending.removeFirst(min(pending.count, count))
    written += count
  }
  func status(_ now: Double) -> (Double, [Double]) {
    let duration = Double(written + pending.count) / 16000
    return (
      duration,
      (0..<2).map { i in
        guard now - latest[i] < 0.35, pausedAt == nil else { return 0 }
        return min(1, max(0, 1 + 20 * log10(max(0.00001, Double(peaks[i]))) / 60))
      }
    )
  }
  func finish() throws {
    defer { file = nil }
    try flush(pending.count)
  }
  func discard() {
    file = nil
    try? FileManager.default.removeItem(at: url)
  }
}

final class MeetingCapture: NSObject, SCStreamOutput, SCStreamDelegate {
  let source: MeetingSource
  let mix: MeetingMix
  private let queue = DispatchQueue(label: "Voxlet.meeting.audio")
  private var stream: SCStream?
  private var inputs = [MonoInput(), MonoInput()]
  private var closed = false
  private var failed = false
  private var cutoff = 0.0
  var interrupted: ((String) -> Void)?
  static var now: Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }
  init(_ source: MeetingSource) throws {
    self.source = source
    mix = try MeetingMix(both: source == .both)
  }
  func start() async throws {
    let content = try await SCShareableContent.excludingDesktopWindows(
      true, onScreenWindowsOnly: false)
    guard let display = content.displays.first else {
      throw Failure("Не удалось выбрать дисплей для звука Mac")
    }
    let filter = SCContentFilter(display: display, excludingWindows: [])
    let config = SCStreamConfiguration()
    config.capturesAudio = true
    config.captureMicrophone = source.microphone
    config.excludesCurrentProcessAudio = true
    config.sampleRate = 48000
    config.channelCount = 2
    config.width = 2
    config.height = 2
    config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
    let s = SCStream(filter: filter, configuration: config, delegate: self)
    stream = s
    try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
    if source.microphone {
      try s.addStreamOutput(self, type: .microphone, sampleHandlerQueue: queue)
    }
    try await s.startCapture()
  }
  func stream(
    _ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard !closed, !failed, sample.isValid, sample.numSamples > 0,
      type == .microphone || type == .audio
    else { return }
    let track = type == .microphone ? 0 : 1
    let pts = sample.presentationTimeStamp.seconds
    let now = Self.now
    let time = abs(pts - now) < 5 ? pts : now
    guard time >= cutoff else { return }
    do { try mix.add(inputs[track].samples(sample), track: track, at: time) } catch { fail(error) }
  }
  func stream(_ stream: SCStream, didStopWithError error: Error) {
    queue.async { self.fail(error) }
  }
  private func fail(_ error: Error) {
    guard !closed, !failed else { return }
    failed = true
    DispatchQueue.main.async { self.interrupted?(error.localizedDescription) }
  }
  func status() -> (Double, [Double]) { queue.sync { mix.status(Self.now) } }
  func pause(_ value: Bool) {
    queue.sync {
      cutoff = value ? .infinity : Self.now
      mix.pause(value, at: Self.now)
      inputs = [MonoInput(), MonoInput()]
    }
  }
  func cancel() {
    queue.sync {
      closed = true
      mix.discard()
    }
    stream?.stopCapture(completionHandler: nil)
    stream = nil
  }
  func finish() async throws -> String {
    try? await stream?.stopCapture()
    stream = nil
    return try queue.sync {
      closed = true
      try mix.finish()
      let received = mix.received
      if !received[1] && !received[0] {
        throw Failure("Не поступил звук. Проверь разрешения macOS.")
      }
      if !received[1] { return "Звук Mac не поступил. Записан только микрофон." }
      if source.microphone && !received[0] {
        return "Микрофон не передал данные. Записан только звук Mac."
      }
      return ""
    }
  }
}

extension Model {
  @MainActor func startMeeting(_ source: MeetingSource) async {
    defer { waiting = false }
    info = ""
    player?.stop()
    playing = nil
    if source.microphone, !(await AVCaptureDevice.requestAccess(for: .audio)) {
      notice("Разреши доступ к микрофону в настройках macOS или выбери только звук Mac.")
      return
    }
    do {
      let capture = try MeetingCapture(source)
      do { try await capture.start() } catch {
        capture.cancel()
        notice(
          "Проверь доступ Voxlet в macOS → Конфиденциальность и безопасность → Запись экрана и системного звука. "
            + error.localizedDescription)
        return
      }
      capture.interrupted = { [weak self, weak capture] reason in
        guard let self, let capture, self.capture === capture else { return }
        self.interruption = "Запись прервана. " + reason
        self.stop()
      }
      self.capture = capture
      interruption = ""
      recording = true
      paused = false
      duration = 0
      meters = [0, 0]
      levels = Array(repeating: 3, count: 27)
      showHUD()
      startMeter(capture)
    } catch { notice(error.localizedDescription) }
  }
  private func startMeter(_ capture: MeetingCapture) {
    timer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) {
      [weak self, weak capture] _ in
      guard let self, let capture, !self.paused else { return }
      let (t, values) = capture.status()
      self.duration = t
      self.meters = values
      self.levels = Array(self.levels.dropFirst()) + [CGFloat(3 + 20 * (values.max() ?? 0))]
    }
  }
  func finishMeeting(_ session: MeetingCapture, cancel: Bool) {
    timer?.invalidate()
    timer = nil
    recording = false
    paused = false
    capture = nil
    meters = [0, 0]
    if cancel {
      session.cancel()
      hideHUD()
      return
    }
    busy = true
    Task { @MainActor in
      do {
        let warning = try await session.finish()
        busy = false
        process(session.mix.url, meeting: true, temporary: true)
        info = [interruption, warning].filter { !$0.isEmpty }.joined(separator: " ")
      } catch {
        session.cancel()
        busy = false
        notice(error.localizedDescription)
      }
    }
  }
}
