import AppKit
import Carbon
import SwiftUI

final class VoiceKey {
  let hot = Hotkey(id: 2)
  private var helper: Process?
  private var pipe: Pipe?
  var failed: () -> Void = {}
  func start() -> String? {
    if helper?.isRunning == true { return nil }
    guard hot.bind(Combo(key: UInt32(kVK_F20), mods: 0, title: "F20")) else {
      return "Внутренняя клавиша F20 занята"
    }
    let child = Process()
    let input = Pipe()
    let output = Pipe()
    child.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/VoiceKey")
    child.arguments = ["--voice-key"]
    child.standardInput = input
    child.standardOutput = output
    do { try child.run() } catch {
      hot.clear()
      return error.localizedDescription
    }
    let reply = String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard reply == "OK" else {
      try? input.fileHandleForWriting.close()
      hot.clear()
      return reply.isEmpty ? "Не удалось подключить клавишу F5" : reply
    }
    helper = child
    pipe = input
    child.terminationHandler = { [weak self] task in
      DispatchQueue.main.async {
        guard let self = self, self.helper === task else { return }
        self.helper = nil
        self.pipe = nil
        self.hot.clear()
        self.failed()
      }
    }
    return nil
  }
  func wake() { try? pipe?.fileHandleForWriting.write(contentsOf: Data("wake\n".utf8)) }
  @discardableResult func stop() -> Bool {
    let child = helper
    helper = nil
    try? pipe?.fileHandleForWriting.close()
    pipe = nil
    child?.waitUntilExit()
    hot.clear()
    return child == nil || child?.terminationStatus == 0
  }
}
extension Model {
  func configureVoice(_ enabled: Bool) {
    if enabled {
      voice.hot.action = hot.action
      if let error = voice.start() {
        info = error
        voiceEnabled = false
        return
      }
    } else if !voice.stop() {
      info = "Не удалось вернуть клавишу Apple. Проверь переназначения клавиатуры."
      voiceEnabled = false
      prefs.set(false, forKey: "voiceKey")
      return
    }
    voiceEnabled = enabled
    prefs.set(enabled, forKey: "voiceKey")
    info = ""
  }
  func setupVoice() {
    voice.failed = { [weak self] in
      self?.voiceEnabled = false
      self?.info = "Клавиша F5 отключена. Включи её повторно в настройках."
    }
    NotificationCenter.default.addObserver(
      forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.voice.stop()
    }
    NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.voice.wake()
    }
    if prefs.bool(forKey: "voiceKey") { configureVoice(true) }
  }
}
struct VoiceSwitch: View {
  @ObservedObject var m: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      Toggle(
        isOn: Binding(get: { m.voiceEnabled }, set: { m.configureVoice($0) })
      ) {
        HStack {
          Text("Назначить Voxlet на F5 вместо диктовки Apple")
          Spacer()
        }
      }
      .toggleStyle(.switch).disabled(m.recording || m.busy)
      HStack {
        Text(
          m.voiceEnabled
            ? "F5 запускает Voxlet, пока приложение открыто."
            : "Клавиша с микрофоном работает как обычно."
        ).font(.caption).foregroundStyle(.secondary)
        Spacer()
        if m.voiceEnabled {
          Button("Вернуть диктовку Apple") { m.configureVoice(false) }.controlSize(.small).disabled(
            m.recording || m.busy)
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}
