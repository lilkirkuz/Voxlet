import Carbon
import SwiftUI

struct Combo: Codable, Equatable {
  var key: UInt32
  var mods: UInt32
  var title: String
  static let standard = Combo(key: 49, mods: UInt32(controlKey | optionKey), title: "⌃ ⌥ Space")
  static var saved: Combo {
    guard let data = prefs.data(forKey: "combo"),
      let c = try? JSONDecoder().decode(Self.self, from: data)
    else { return .standard }
    return c
  }
  init(key: UInt32, mods: UInt32, title: String) {
    self.key = key
    self.mods = mods
    self.title = title
  }
  init?(_ e: NSEvent) {
    var flags = 0
    var label = ""
    for (flag, mask, symbol) in [
      (NSEvent.ModifierFlags.control, controlKey, "⌃"), (.option, optionKey, "⌥"),
      (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
    ] where e.modifierFlags.contains(flag) {
      flags |= mask
      label += symbol + " "
    }
    let fn: [UInt16] = [
      122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
    ]
    let special: [UInt16: String] = [
      49: "Space", 36: "Return", 48: "Tab", 51: "⌫", 123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
    let f = fn.firstIndex(of: e.keyCode)
    guard f != nil || flags & (controlKey | optionKey | cmdKey) != 0 else { return nil }
    let name =
      f.map { "F" + String($0 + 1) } ?? special[e.keyCode] ?? e.characters(byApplyingModifiers: [])?
      .uppercased() ?? ""
    guard !name.isEmpty else { return nil }
    self.init(key: UInt32(e.keyCode), mods: UInt32(flags), title: label + name)
  }
}
struct Recorder: View {
  @ObservedObject var m: Model
  @State var monitor: Any?
  func finish() {
    if let monitor = monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
    m.held = false
    m.bind()
  }
  var body: some View {
    HStack {
      Text("Сочетание клавиш")
      Spacer()
      Button(monitor == nil ? m.shortcut.title + "   ✎" : "Нажми сочетание · Esc") {
        if monitor != nil {
          finish()
          return
        }
        m.hot.clear()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
          if event.keyCode == 53 {
            finish()
            return nil
          }
          guard let c = Combo(event) else {
            NSSound.beep()
            return nil
          }
          finish()
          m.choose(c)
          return nil
        }
      }.help("Сочетание с ⌃, ⌥ или ⌘ либо клавиша F1–F20")
      Button {
        m.choose(.standard)
      } label: {
        Image(systemName: "arrow.counterclockwise")
      }.help("По умолчанию").disabled(monitor != nil)
    }.disabled(m.recording || m.busy)
      .onDisappear { if monitor != nil { finish() } }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)
      ) { _ in if monitor != nil { finish() } }
  }
}
