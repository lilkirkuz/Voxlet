import AVFoundation
import ApplicationServices
import SwiftUI

enum MicrophoneAccess {
  static var status: AVAuthorizationStatus { AVCaptureDevice.authorizationStatus(for: .audio) }
  @MainActor private static var pending: Task<Bool, Never>?
  @MainActor static func ensure() async -> Bool {
    switch status {
    case .authorized: return true
    case .notDetermined:
      if let pending { return await pending.value }
      let task = Task { await AVCaptureDevice.requestAccess(for: .audio) }
      pending = task
      let granted = await task.value
      pending = nil
      return granted
    default: return false
    }
  }
}

enum PrivacyPane: String {
  case microphone = "Microphone"
  case accessibility = "Accessibility"
  case audio = "ScreenCapture"
  func open() {
    let base = "x-apple.systempreferences:com.apple.preference.security"
    if !NSWorkspace.shared.open(URL(string: base + "?Privacy_" + rawValue)!) {
      NSWorkspace.shared.open(URL(string: base)!)
    }
  }
}

struct AccessSettings: View {
  @State private var microphone = MicrophoneAccess.status
  @State private var accessibility = AXIsProcessTrusted()
  @State private var asking = false
  @State private var requestedAX = false
  func requestAccessibility() {
    requestedAX = true
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
    accessibility = AXIsProcessTrustedWithOptions(options as CFDictionary)
  }
  func refresh() {
    microphone = MicrophoneAccess.status
    accessibility = AXIsProcessTrusted()
  }
  var micLabel: String {
    switch microphone {
    case .authorized: return "Разрешено"
    case .notDetermined: return "Ещё не запрошен"
    case .restricted: return "Ограничено системой"
    default: return "Нет доступа"
    }
  }
  func row(
    _ icon: String, _ title: String, _ message: String, _ status: String?, _ ok: Bool,
    _ pane: PrivacyPane
  ) -> some View {
    HStack(spacing: 12) {
      Image(systemName: icon).font(.system(size: 16)).frame(width: 24).foregroundStyle(
        Color.accentColor)
      VStack(alignment: .leading, spacing: 3) {
        Text(title).fontWeight(.medium)
        Text(message).hint()
      }
      Spacer()
      if let status {
        Text(status).font(.caption).foregroundStyle(ok ? Color.green : .secondary)
      }
      if pane == .microphone && microphone == .notDetermined {
        Button(asking ? "Ожидание…" : "Запросить") {
          asking = true
          Task { @MainActor in
            _ = await MicrophoneAccess.ensure()
            asking = false
            refresh()
          }
        }.disabled(asking).help("Запросить разрешение без записи звука")
      }
      if pane == .accessibility && !accessibility {
        Button("Запросить") { requestAccessibility() }
          .help("Запросить доступ у macOS для этой копии Voxlet")
      }
      Button {
        pane.open()
      } label: {
        Label("Открыть", systemImage: "arrow.up.forward.square")
      }.help("Открыть настройки macOS")
    }.controlSize(.small)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      HStack {
        Text("Разрешения macOS").fontWeight(.semibold)
        Spacer()
        Button {
          refresh()
        } label: {
          Image(systemName: "arrow.clockwise")
        }.buttonStyle(.plain).help("Обновить статусы")
      }
      row(
        "mic.fill", "Микрофон", "Диктовка и запись голоса", micLabel, microphone == .authorized,
        .microphone)
      Divider()
      row(
        "accessibility", "Универсальный доступ", "Автовставка в другие приложения",
        accessibility ? "Разрешено" : "Нет доступа", accessibility, .accessibility)
      if !accessibility {
        DisclosureGroup("Переключатель уже включён?", isExpanded: $requestedAX) {
          VStack(alignment: .leading, spacing: 6) {
            Text(
              "Если после обновления macOS не даёт доступ, убери только Voxlet из списка кнопкой «−». Добавь эту копию через «+» и включи её."
            )
            Button("Показать эту копию в Finder") {
              NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
            }
            Text(Bundle.main.bundleURL.path).textSelection(.enabled).foregroundStyle(.secondary)
          }.font(.callout).padding(.top, 5).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      Divider()
      row(
        "speaker.wave.2.fill", "Системный звук", "Звук приложений на встречах", nil, false, .audio)
    }.block().onAppear { refresh() }
      .task {
        while !Task.isCancelled {
          do { try await Task.sleep(for: .seconds(1)) } catch { return }
          refresh()
        }
      }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
      ) { _ in refresh() }
  }
}
