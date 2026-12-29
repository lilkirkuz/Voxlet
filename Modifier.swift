import AppKit

extension Combo {
  static let sides: [(UInt16, String)] = [
    (61, "Правый ⌥ Option"), (58, "Левый ⌥ Option"),
    (54, "Правый ⌘ Command"), (55, "Левый ⌘ Command"),
    (62, "Правый ⌃ Control"), (59, "Левый ⌃ Control"),
    (60, "Правый ⇧ Shift"), (56, "Левый ⇧ Shift"),
  ]
  static func single(_ code: UInt16) -> Combo? {
    guard let pair = sides.first(where: { $0.0 == code }) else { return nil }
    return Combo(key: UInt32(code), mods: 0, title: pair.1)
  }
  var singleCode: UInt16? {
    guard mods == 0, let k = UInt16(exactly: key), Self.single(k) != nil else { return nil }
    return k
  }
}

// Count presses without reading text or key codes of other apps.
struct ModifierGesture {
  enum Action: Equatable { case tap, begin, end, ignore }
  var pressedAt: Double?
  var counter: UInt32 = 0
  var blocked = false
  var started = false
  mutating func update(down: Bool, other: Bool, count: UInt32, now: Double, hold: Bool) -> Action {
    if down {
      if pressedAt == nil {
        pressedAt = now
        counter = count
      }
      blocked = blocked || other || count != counter
      if hold && !blocked && !started && now - (pressedAt ?? now) >= 0.16 {
        started = true
        return .begin
      }
      return .ignore
    }
    guard let t = pressedAt else { return .ignore }
    defer { self = ModifierGesture() }
    if started { return .end }
    return !hold && !blocked && !other && counter == count && now - t < 0.7 ? .tap : .ignore
  }
}
final class SideListener {
  private var timer: Timer?
  private var gesture = ModifierGesture()
  private var monitors: [Any] = []
  private let code: UInt16
  private let action: (Bool) -> Void
  init(_ code: UInt16, action: @escaping (Bool) -> Void) {
    self.code = code
    self.action = action
    gesture.blocked = CGEventSource.keyState(.combinedSessionState, key: code)
    if gesture.blocked { gesture.pressedAt = ProcessInfo.processInfo.systemUptime }
    if let local = NSEvent.addLocalMonitorForEvents(
      matching: .flagsChanged,
      handler: { [weak self] e in
        self?.sample()
        return e
      })
    {
      monitors.append(local)
    }
    if let global = NSEvent.addGlobalMonitorForEvents(
      matching: .flagsChanged, handler: { [weak self] _ in self?.sample() })
    {
      monitors.append(global)
    }
    // Fallback when macOS suppresses global modifier notifications.
    let t = Timer(timeInterval: 0.032, repeats: true) { [weak self] _ in self?.sample() }
    t.tolerance = 0.005
    timer = t
    RunLoop.main.add(t, forMode: .common)
  }
  deinit {
    timer?.invalidate()
    monitors.forEach { NSEvent.removeMonitor($0) }
  }
  private func sample() {
    let down = CGEventSource.keyState(.combinedSessionState, key: code)
    if !down && gesture.pressedAt == nil { return }
    let other = Combo.sides.contains {
      $0.0 != code && CGEventSource.keyState(.combinedSessionState, key: $0.0)
    }
    let count = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
    switch gesture.update(
      down: down, other: other, count: count, now: ProcessInfo.processInfo.systemUptime,
      hold: prefs.bool(forKey: "hold"))
    {
    case .begin: action(true)
    case .end: action(false)
    case .tap:
      action(true)
      action(false)
    case .ignore: break
    }
  }
}
