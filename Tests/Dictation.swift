import AppKit
import AVFoundation

let testBoard = NSPasteboard.withUniqueName()
var fixtureTarget = DictationDestination.unavailable

final class FixtureRecorder {
  let url: URL
  var isMeteringEnabled = false
  var currentTime = 3.6
  var isRecording = true
  init(url: URL, settings: [String: Any]) throws {
    self.url = url
    try FileManager.default.copyItem(at: Bundle.main.resourceURL!.appendingPathComponent("speech.aiff"), to: url)
  }
  func updateMeters() {}
  func averagePower(forChannel: Int) -> Float { -20 }
  func peakPower(forChannel: Int) -> Float { -10 }
  func pause() {}
  func record() -> Bool { true }
  func stop() { isRecording = false }
  func deleteRecording() { try? FileManager.default.removeItem(at: url) }
}

@main struct DictationTests {
  static func main() {
    defer { testBoard.releaseGlobally() }
    let _ = NSApplication.shared
    typealias D = DictationDestination
    typealias S = D.Selection
    let before = S(range: CFRange(location: 2, length: 3), count: 6)
    precondition(before.confirms("а🙂", after: S(range: CFRange(location: 5, length: 0), count: 6)))
    precondition(!before.confirms("а🙂", after: before))
    precondition(!before.confirms("а🙂", after: nil))
    precondition(!before.confirms("а🙂", after: S(range: CFRange(location: 5, length: 0), count: 7)))
    precondition(!D.permits(role: "AXTextField", subrole: "AXSecureTextField", secure: false))
    precondition(!D.permits(role: "AXTextArea", subrole: nil, secure: true))
    precondition(!D.permits(role: "AXButton", subrole: nil, secure: false))
    precondition(D.permits(role: "AXTextField", subrole: nil, secure: false))
    precondition(!D.unavailable.deliver("test", copy: { _ in false }).delivered)

    let model = Lifecycle.model
    let life = Lifecycle()
    life.installMenus()
    life.openMainWindow()
    let window = NSApp.windows.first(where: { $0.title == "Voxlet" })!
    precondition(window.isVisible && NSApp.activationPolicy() == .regular)
    // Red close button and Cmd+W dispatch through actual window and menu actions.
    window.performClose(nil)
    precondition(!window.isVisible && NSApp.activationPolicy() == .accessory)
    precondition(!life.applicationShouldTerminateAfterLastWindowClosed(NSApp))
    precondition(!life.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
    precondition(window.isVisible && NSApp.activationPolicy() == .regular)
    let fileMenu = NSApp.mainMenu!.items[1].submenu!
    let close = fileMenu.items.firstIndex(where: { $0.keyEquivalent == "w" })!
    fileMenu.performActionForItem(at: close)
    precondition(!window.isVisible && NSApp.activationPolicy() == .accessory)
    let reopen = fileMenu.items.firstIndex(where: { $0.title == "Открыть Voxlet" })!
    fileMenu.performActionForItem(at: reopen)
    precondition(window.isVisible)
    window.performClose(nil)
    let quit = NSApp.mainMenu!.items[0].submenu!.items.first(where: { $0.keyEquivalent == "q" })!
    precondition(quit.action == #selector(Lifecycle.requestQuit))
    precondition(quit.target === life)
    print("PASS: window close, Cmd+W menu, accessory mode, reopen, explicit quit action")
    model.configureVoice(true)
    precondition(model.voiceEnabled)
    let field = NSTextView(frame: NSRect(x: 0, y: 0, width: 360, height: 100))
    let active = D { text in
      field.insertText(text, replacementRange: NSRange(location: 0, length: 0))
      return .inserted
    }
    func waitFor(_ condition: () -> Bool) {
      let deadline = Date().addingTimeInterval(15)
      while !condition() {
        precondition(Date() < deadline)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
      }
    }
    func f5(_ target: D, _ message: String, inserted: Bool = false) {
      fixtureTarget = target
      field.string = ""
      precondition(copyText("placeholder", to: testBoard))
      let generation = testBoard.changeCount
      func tap() { model.voice.hot.action(true); model.voice.hot.action(false) }
      precondition(!window.isVisible)
      tap()
      waitFor { model.recording }
      tap()
      waitFor { !model.busy && !model.recording }
      precondition(model.info.contains(message), "Wrong status: " + model.info)
      if inserted {
        precondition(field.string.contains("погода") && generation == testBoard.changeCount)
      } else {
        precondition(field.string.isEmpty && testBoard.string(forType: .string)?.contains("погода") == true)
      }
    }
    f5(active, "вставлен", inserted: true)
    f5(.unavailable, "скопирован")
    f5(D { _ in .changed }, "Поле изменилось")
    f5(D { _ in .noPermission }, "Универсальный доступ")
    f5(D { _ in .unconfirmed }, "не подтверждена")
    prefs.set(true, forKey: "copyOnly")
    f5(active, "скопирован")
    precondition(model.entries.count == 6)
    print("PASS: six F5 callback cycles, synthetic Russian ASR, private pasteboard, local field, secure guard and failed-copy handling")
  }
}
