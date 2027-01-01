import AVFoundation
import Carbon
import SwiftUI
import UniformTypeIdentifiers

let prefs = UserDefaults.standard
let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
  .appendingPathComponent("Voxlet")
struct Word: Codable {
  let text: String
  let start, end: Double
}
struct Entry: Identifiable, Codable {
  var id = UUID(), date = Date()
  var text: String, seconds: Double, elapsed: Double, source: String, meeting: Bool
  var words: [Word]
  var audio: URL { root.appendingPathComponent(id.uuidString + ".wav") }
}
struct Rule: Identifiable, Codable {
  var id = UUID()
  var from: String, to: String
}
func transform(_ raw: String, _ rules: [Rule], _ style: Int) -> String {
  var t = raw
  for r in rules where !r.from.isEmpty {
    let pattern =
      "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: r.from) + "(?![\\p{L}\\p{N}])"
    if let rx = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
      t = rx.stringByReplacingMatches(
        in: t, range: NSRange(t.startIndex..., in: t),
        withTemplate: NSRegularExpression.escapedTemplate(for: r.to))
    }
  }
  if style == 1 { return t.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) }
  if style == 2 { return t.components(separatedBy: ". ").map { "• " + $0 }.joined(separator: "\n") }
  return t
}
struct Failure: LocalizedError {
  let message: String
  init(_ s: String) { message = s }
  var errorDescription: String? { message }
}
func decode(_ url: URL) throws -> ([Word], Double) {
  let asset = AVURLAsset(url: url)
  let loaded = DispatchSemaphore(value: 0)
  var first: AVAssetTrack?
  Task.detached {
    defer { loaded.signal() }
    first = try? await asset.loadTracks(withMediaType: .audio).first
  }
  guard loaded.wait(timeout: .now() + 20) == .success, let track = first else {
    throw Failure("В файле нет аудиодорожки")
  }
  let reader = try AVAssetReader(asset: asset)
  let stream = AVAssetReaderTrackOutput(
    track: track,
    outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ])
  reader.add(stream)
  guard reader.startReading() else { throw reader.error ?? Failure("Не удалось прочитать файл") }
  let folder = Bundle.main.resourceURL!
  let proc = Process()
  let input = Pipe()
  let out = Pipe()
  proc.executableURL = folder.appendingPathComponent("run")
  proc.arguments = ["ru.tzf", "vad.onnx"].map { folder.appendingPathComponent($0).path }
  proc.standardInput = input
  proc.standardOutput = out
  try proc.run()
  var count = 0
  let writer = DispatchWorkItem {
    defer { try? input.fileHandleForWriting.close() }
    while let sample = stream.copyNextSampleBuffer(),
      let block = CMSampleBufferGetDataBuffer(sample)
    {
      let n = CMBlockBufferGetDataLength(block)
      var buf = Data(count: n)
      let code = buf.withUnsafeMutableBytes {
        CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: n, destination: $0.baseAddress!)
      }
      guard code == 0 else {
        reader.cancelReading()
        break
      }
      do {
        try input.fileHandleForWriting.write(contentsOf: buf)
        count += n
      } catch {
        reader.cancelReading()
        break
      }
    }
  }
  DispatchQueue.global().async(execute: writer)
  let result = out.fileHandleForReading.readDataToEndOfFile()
  proc.waitUntilExit()
  writer.wait()
  guard proc.terminationStatus == 0, reader.status == .completed else {
    throw reader.error ?? Failure("Ошибка распознавания")
  }
  let words = try result.split(separator: 10).flatMap {
    try JSONDecoder().decode([Word].self, from: Data($0))
  }
  return (words, Double(count) / 32000)
}
@discardableResult
func copyText(_ s: String, to board: NSPasteboard = .general) -> Bool {
  board.clearContents()
  return board.setString(s, forType: .string)
}

// Snapshot the exact control at key-down, never a window title or its text.
// No global Cmd-V: a change of focus must never redirect a transcript.
struct DictationDestination {
  enum Result { case inserted, unconfirmed, noPermission, changed, unavailable, copyOnly }
  let insert: (String) -> Result
  static let copyOnly = Self { _ in .copyOnly }
  static let unavailable = Self { _ in .unavailable }

  static func permits(role: String?, subrole: String?, secure: Bool) -> Bool {
    guard !secure, subrole != "AXSecureTextField" else { return false }
    return role == "AXTextArea" || role == "AXTextField" || role == "AXComboBox"
  }

  private static func focused(_ pid: pid_t) -> AXUIElement? {
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
      AXIsProcessTrusted(), !IsSecureEventInputEnabled()
    else { return nil }
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.3)
    var obj: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &obj)
      == .success, let obj, CFGetTypeID(obj) == AXUIElementGetTypeID()
    else { return nil }
    let field = obj as! AXUIElement
    AXUIElementSetMessagingTimeout(field, 0.3)
    var owner: pid_t = 0
    var role: CFTypeRef?, subrole: CFTypeRef?
    guard AXUIElementGetPid(field, &owner) == .success, owner == pid,
      AXUIElementCopyAttributeValue(field, kAXRoleAttribute as CFString, &role) == .success
    else { return nil }
    let status = AXUIElementCopyAttributeValue(field, kAXSubroleAttribute as CFString, &subrole)
    guard status == .success || status == .attributeUnsupported || status == .noValue,
      permits(role: role as? String, subrole: subrole as? String, secure: IsSecureEventInputEnabled())
    else { return nil }
    return field
  }

  // Check metadata, never read the user's field value or the selected text.
  struct Selection {
    let range: CFRange
    let count: Int?

    static func read(_ field: AXUIElement) -> Self? {
      var value: CFTypeRef?, size: CFTypeRef?
      var range = CFRange()
      guard AXUIElementCopyAttributeValue(field, kAXSelectedTextRangeAttribute as CFString, &value)
        == .success, let value, CFGetTypeID(value) == AXValueGetTypeID(),
        AXValueGetValue(value as! AXValue, .cfRange, &range),
        range.location >= 0, range.length >= 0
      else { return nil }
      AXUIElementCopyAttributeValue(field, kAXNumberOfCharactersAttribute as CFString, &size)
      return Self(range: range, count: (size as? NSNumber)?.intValue)
    }

    func confirms(_ text: String, after: Self?) -> Bool {
      guard let after, after.range.length == 0,
        after.range.location - range.location == text.utf16.count else { return false }
      if let count, let next = after.count, count >= 0, next >= 0 {
        return next - count == text.utf16.count - range.length
      }
      return true
    }
  }

  static func capture() -> Self {
    guard !prefs.bool(forKey: "copyOnly") else { return .copyOnly }
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid()
    else { return .unavailable }
    guard AXIsProcessTrusted() else { return Self { _ in .noPermission } }
    guard let field = focused(pid) else { return .unavailable }
    return Self { text in
      guard AXIsProcessTrusted() else { return .noPermission }
      guard let current = focused(pid), CFEqual(field, current),
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
        !IsSecureEventInputEnabled()
      else { return .changed }
      guard let before = Selection.read(field) else { return .unavailable }
      guard let active = focused(pid), CFEqual(active, field) else { return .changed }
      guard AXUIElementSetAttributeValue(
        field, kAXSelectedTextAttribute as CFString, text as CFString
      ) == .success else { return .unavailable }
      return before.confirms(text, after: Selection.read(field)) ? .inserted : .unconfirmed
    }
  }

  func deliver(_ text: String, copy: (String) -> Bool = { copyText($0) }) -> (delivered: Bool, notice: String) {
    let result: Result = prefs.bool(forKey: "copyOnly") ? .copyOnly : insert(text)
    if case .inserted = result { return (true, "Текст вставлен") }
    guard copy(text) else {
      return (false, "Не удалось скопировать. Текст на главной странице Voxlet.")
    }
    switch result {
    case .inserted, .unconfirmed: return (true, "Вставка не подтверждена. Текст скопирован · ⌘V")
    case .noPermission: return (true, "Скопировано · ⌘V. Для автовставки разреши «Универсальный доступ» для Voxlet.")
    case .changed: return (true, "Поле изменилось. Текст скопирован · ⌘V")
    case .unavailable: return (true, "Не удалось вставить в поле. Текст скопирован · ⌘V")
    case .copyOnly: return (true, "Текст скопирован · ⌘V")
    }
  }
}
final class Hotkey {
  var side: SideListener?
  var ref: EventHotKeyRef?
  var action: (Bool) -> Void = { _ in }
  let id: UInt32
  init(id: UInt32 = 1) {
    self.id = id
    var types = [UInt32(kEventHotKeyPressed), UInt32(kEventHotKeyReleased)].map {
      EventTypeSpec(eventClass: UInt32(kEventClassKeyboard), eventKind: $0)
    }
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, ptr in
        guard let ptr = ptr else { return OSStatus(eventNotHandledErr) }
        let listener = Unmanaged<Hotkey>.fromOpaque(ptr).takeUnretainedValue()
        var identity = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &identity) == noErr,
          identity.signature == 0x5441_5752, identity.id == listener.id
        else { return OSStatus(eventNotHandledErr) }
        listener.action(
          GetEventKind(event) == UInt32(kEventHotKeyPressed))
        return noErr
      }, 2, &types, Unmanaged.passUnretained(self).toOpaque(), nil)
  }
  func clear() {
    side = nil
    if let ref = ref {
      UnregisterEventHotKey(ref)
      self.ref = nil
    }
  }
  func bind(_ c: Combo) -> Bool {
    clear()
    if let code = c.singleCode {
      side = SideListener(code) { [weak self] down in self?.action(down) }
      return true
    }
    return RegisterEventHotKey(
      c.key, c.mods,
      EventHotKeyID(signature: 0x5441_5752, id: id), GetApplicationEventTarget(), 0, &ref) == noErr
  }
}
let styles = ["Обычная речь", "Сообщение", "Список"]
func read<T: Decodable>(_ name: String) -> [T] {
  guard let data = try? Data(contentsOf: root.appendingPathComponent(name)) else { return [] }
  return (try? JSONDecoder().decode([T].self, from: data)) ?? []
}
final class Model: ObservableObject {
  @Published var page = 0
  @Published var draft = ""
  @Published var info = ""
  @Published var busy = false
  @Published var recording = false
  @Published var duration = 0.0
  @Published var levels = Array(repeating: CGFloat(3), count: 27)
  @Published var entries: [Entry] = read("history.json")
  @Published var rules: [Rule] = read("rules.json") { didSet { save(rules, "rules.json") } }
  @Published var shortcut = Combo.saved
  @Published var preview = false
  @Published var paused = false
  var demoTimer: Timer?
  @Published var meters: [Double] = [0, 0]
  @Published var waiting = false
  var capture: MeetingCapture?
  var interruption = ""
  func pauseMeeting() {
    if let capture {
      paused.toggle()
      capture.pause(paused)
      return
    }
    guard let r = rec, meeting, recording else { return }
    if paused {
      if r.record() { paused = false } else { info = "Не удалось продолжить запись" }
    } else {
      r.pause()
      paused = true
    }
  }
  var hideWork: DispatchWorkItem?
  func choose(_ c: Combo) {
    if hot.bind(c) {
      shortcut = c
      prefs.set(try? JSONEncoder().encode(c), forKey: "combo")
      info = ""
    } else {
      bind()
      info = "Сочетание " + c.title + " занято. Выбери другое."
    }
  }
  @Published var playing: UUID?
  var player: AVAudioPlayer?
  var rec: AVAudioRecorder?, timer: Timer?, hud: NSPanel?, target: DictationDestination?, meeting = false,
    held = false
  let hot = Hotkey()
  let voice = VoiceKey()
  @Published var voiceEnabled = false
  func save<T: Encodable>(_ value: T, _ name: String) {
    do {
      try JSONEncoder().encode(value).write(to: root.appendingPathComponent(name), options: .atomic)
    } catch { info = error.localizedDescription }
  }
  func bind() { info = hot.bind(shortcut) ? "" : "Сочетание занято. Выбери другое в настройках." }
  init() {
    try? FileManager.default.createDirectory(
      at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    hot.action = { [weak self] down in
      guard let self = self else { return }
      if down {
        if self.held { return }
        self.held = true
        self.toggle(external: true)
      } else {
        self.held = false
        if prefs.bool(forKey: "hold") && self.recording { self.stop() }
      }
    }
    bind()
    setupVoice()
    if CommandLine.arguments.contains("--preview") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.demo() }
    }
  }
  func toggle(external: Bool = false, asMeeting: Bool = false) {
    if preview { endDemo() }
    guard !busy && !waiting else { return }
    if recording {
      stop()
      return
    }
    target = external && !asMeeting ? .capture() : nil
    meeting = asMeeting
    waiting = true
    let selected = MeetingSource.selected
    if asMeeting && selected != .mic {
      Task { @MainActor in await self.startMeeting(selected) }
      return
    }
    Task { @MainActor in
      let ok = await MicrophoneAccess.ensure()
      self.waiting = false
      guard ok else {
        self.notice("Микрофон выключен. Открой Voxlet → Настройки → Разрешения macOS.")
        return
      }
      if external && prefs.bool(forKey: "hold") && !self.held { return }
      self.start()
    }
  }
  func start() {
    do {
      player?.stop()
      playing = nil
      let url = FileManager.default.temporaryDirectory.appendingPathComponent(
        UUID().uuidString + ".wav")
      let r = try AVAudioRecorder(
        url: url,
        settings: [
          AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16000, AVNumberOfChannelsKey: 1,
          AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        ])
      r.isMeteringEnabled = true
      guard r.record() else { throw Failure("Микрофон недоступен") }
      rec = r
      preview = false
      levels = Array(repeating: 3, count: 27)
      recording = true
      duration = 0
      info = ""
      showHUD()
      timer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
        guard let self = self else { return }
        if self.paused { return }
        r.updateMeters()
        if self.meeting {
          self.meters = [min(1, max(0, 1 + Double(r.peakPower(forChannel: 0)) / 60)), 0]
        }
        self.duration = r.currentTime
        self.levels =
          Array(self.levels.dropFirst()) + [
            CGFloat(max(3, min(23, 28 + r.averagePower(forChannel: 0) * 0.52)))
          ]
        if !r.isRecording { self.stop() }
      }
    } catch { notice(error.localizedDescription) }
  }
  func stop(_ cancel: Bool = false) {
    if let capture {
      finishMeeting(capture, cancel: cancel)
      return
    }
    meters = [0, 0]
    guard let r = rec else { return }
    defer { target = nil }
    timer?.invalidate()
    timer = nil
    rec = nil
    recording = false
    paused = false
    r.stop()
    if cancel {
      r.deleteRecording()
      hideHUD()
      return
    }
    process(r.url, meeting: meeting, temporary: true, destination: target)
  }
  func notice(_ s: String) {
    info = s
    showHUD()
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
      if !self.busy && !self.recording && !self.preview && self.info == s { self.hideHUD() }
    }
  }
  func process(_ url: URL, meeting: Bool, temporary: Bool = false, destination: DictationDestination? = nil) {
    if preview { endDemo() }
    guard !busy && !recording && !waiting else { return }
    busy = true
    info = ""
    let start = Date()
    let rules = self.rules
    let style = prefs.integer(forKey: "style")
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try decode(url) }
      DispatchQueue.main.async {
        defer { if temporary { try? FileManager.default.removeItem(at: url) } }
        self.busy = false
        do {
          let (words, duration) = try result.get()
          let raw = words.map { $0.text }.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
          guard !raw.isEmpty else { throw Failure("Речь не обнаружена. Проверь микрофон и повтори диктовку.") }
          let text = transform(raw, rules, style).trimmingCharacters(in: .whitespacesAndNewlines)
          guard !text.isEmpty else { throw Failure("Текст пуст. Проверь правила замены в словаре.") }
          let e = Entry(
            text: text, seconds: duration, elapsed: Date().timeIntervalSince(start),
            source: temporary ? (meeting ? "Встреча" : "Диктовка") : url.lastPathComponent,
            meeting: meeting, words: words)
          if !prefs.bool(forKey: "private") {
            let keepAudio =
              meeting
              ? (prefs.object(forKey: "meetingAudio") as? Bool ?? prefs.bool(forKey: "audio"))
              : prefs.bool(forKey: "audio")
            if temporary && keepAudio {
              do { try FileManager.default.copyItem(at: url, to: e.audio) } catch {
                self.info = "Сохранён только текст. " + error.localizedDescription
              }
            }
            self.entries.insert(e, at: 0)
            self.save(self.entries, "history.json")
          }
          if temporary && !meeting {
            let delivery = (destination ?? .copyOnly).deliver(text)
            if destination == nil || !delivery.delivered { self.draft = text }
            if !delivery.delivered { self.page = 0 }
            self.notice(delivery.notice)
          } else {
            self.hideHUD()
            self.draft = text
          }
          if prefs.bool(forKey: "private") {
            self.draft = text
            self.page = 0
          }
        } catch {
          let reason = error.localizedDescription
          if meeting && temporary && !prefs.bool(forKey: "private")
            && (prefs.object(forKey: "meetingAudio") as? Bool ?? prefs.bool(forKey: "audio"))
          {
            do {
              let audio = try AVAudioFile(forReading: url)
              let seconds = Double(audio.length) / audio.processingFormat.sampleRate
              let item = Entry(
                text: "Расшифровка недоступна. " + reason, seconds: seconds,
                elapsed: Date().timeIntervalSince(start), source: "Встреча", meeting: true,
                words: [])
              try FileManager.default.copyItem(at: url, to: item.audio)
              self.entries.insert(item, at: 0)
              self.save(self.entries, "history.json")
              self.notice("Аудио сохранено. " + reason)
            } catch { self.notice("Не удалось сохранить аудио. " + error.localizedDescription) }
          } else {
            self.notice(reason)
          }
        }
      }
    }
  }
  func play(_ e: Entry) {
    player?.stop()
    if playing == e.id {
      playing = nil
      return
    }
    player = try? AVAudioPlayer(contentsOf: e.audio)
    if let p = player, p.play() {
      playing = e.id
      DispatchQueue.main.asyncAfter(deadline: .now() + p.duration) {
        if self.player === p { self.playing = nil }
      }
    }
  }
  func file(_ meeting: Bool) {
    let p = NSOpenPanel()
    p.allowedContentTypes = [.audio, .movie]
    p.allowsMultipleSelection = false
    if p.runModal() == .OK, let url = p.url { process(url, meeting: meeting) }
  }
}
