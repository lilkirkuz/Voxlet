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
  @State var candidate: UInt16?
  @State var chord = false
  func finish() {
    if let monitor = monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
    candidate = nil
    chord = false
    m.held = false
    m.bind()
  }
  var body: some View {
    HStack {
      Text("Горячая клавиша")
      Spacer()
      Button(monitor == nil ? m.shortcut.title + "   ✎" : "Нажми сочетание · Esc") {
        if monitor != nil {
          finish()
          return
        }
        m.hot.clear()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
          if event.type == .flagsChanged {
            let mods = event.modifierFlags.intersection([.option, .command, .shift, .control])
            if mods.isEmpty {
              if !chord, candidate == event.keyCode, let single = Combo.single(event.keyCode) {
                finish()
                m.choose(single)
              } else {
                candidate = nil
                chord = false
              }
            } else if Combo.single(event.keyCode) != nil {
              if candidate != nil && candidate != event.keyCode { chord = true }
              candidate = event.keyCode
            }
            return event
          }
          chord = true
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
      }.help("Нажми и отпусти одну клавишу-модификатор или введи сочетание")
      Menu("Одна клавиша") {
        ForEach(Combo.sides.indices, id: \.self) { i in
          let item = Combo.sides[i]
          Button(item.1) { if let c = Combo.single(item.0) { m.choose(c) } }
        }
      }.fixedSize().disabled(monitor != nil)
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
