import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

func clock(_ seconds: Double) -> String {
  String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60)
}
let titles = ["Главная", "Диктовка", "Встречи", "Словарь", "Помощь", "Настройки", "Что нового"]
let symbols = [
  "house.fill", "ellipsis.bubble.fill", "person.2.fill", "book.closed.fill", "questionmark",
  "gearshape", "gift.fill",
]
let micName = AVCaptureDevice.default(for: .audio)?.localizedName ?? "Системный"
extension View {
  func block() -> some View {
    padding(16).frame(maxWidth: .infinity, alignment: .leading).background(
      .primary.opacity(0.058), in: RoundedRectangle(cornerRadius: 15))
  }
  func hint() -> some View { font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary) }
}
struct RecordButton: View {
  @ObservedObject var m: Model
  var body: some View {
    Button {
      m.toggle(asMeeting: m.page == 2)
    } label: {
      Label(
        m.recording ? clock(m.duration) : m.busy ? "Распознаю…" : "Записать",
        systemImage: m.recording ? "stop.fill" : "mic.fill")
    }.disabled(m.busy || m.waiting).controlSize(.small)
  }
}
struct Main: View {
  @ObservedObject private var updates = UpdateCenter.shared
  @ObservedObject var m: Model
  @State var query = ""
  @State var from = ""
  @State var to = ""
  @State var detail: Entry?
  @State var removal: Entry?
  @AppStorage("style") var style = 0
  @AppStorage("background") var backgroundStart = false
  @AppStorage("hold") var hold = false
  @AppStorage("copyOnly") var copyOnly = false
  @AppStorage("audio") var audio = false
  @AppStorage("meetingAudio") var meetingAudio = prefs.bool(forKey: "audio")
  @AppStorage("pillSize") var pillSize = 1
  @AppStorage("private") var privacy = false
  @AppStorage("appearance") var appearance = 0
  @Environment(\.colorScheme) var theme
  func nav(_ i: Int) -> some View {
    Button {
      m.page = i
      query = ""
    } label: {
      HStack(spacing: 6) {
        Image(systemName: symbols[i]).font(.system(size: i < 4 ? 11 : 12, weight: .medium))
          .foregroundStyle(i < 4 ? Color.white : Color.secondary).frame(width: 19, height: 19)
          .background(
            i == 0
              ? Color.orange
              : i == 2
                ? Color.teal
                : i == 3 ? Color.indigo : i < 4 ? Color.blue : Color.primary.opacity(0.06),
            in: RoundedRectangle(cornerRadius: i < 4 ? 5 : 10))
        Text(titles[i]).fontWeight(.medium)
        Spacer()
        if i == 6 && updates.available != nil {
          Circle().fill(Color.accentColor).frame(width: 8, height: 8)
            .accessibilityLabel("Доступно обновление")
        }
      }.padding(.horizontal, 8).frame(height: 35).background(
        Color.primary.opacity(m.page == i ? 0.15 : 0), in: RoundedRectangle(cornerRadius: 11)
      ).contentShape(Rectangle())
    }.buttonStyle(.plain)
      .keyboardShortcut(KeyEquivalent(Character(String(i + 1))), modifiers: .command)
      .accessibilityAddTraits(m.page == i ? .isSelected : [])
      .help(titles[i] + " · ⌘" + String(i + 1))
  }
  var sidebar: some View {
    VStack(spacing: 0) {
      nav(0).padding(.bottom, 10)
      nav(1)
      nav(2)
      nav(3)
      Spacer()
      nav(4)
      nav(5)
      nav(6)
      Label("voxlet", systemImage: "waveform").fontWeight(.bold).foregroundStyle(.secondary)
        .padding(.top, 29).padding(.bottom, 14)
    }.padding(.horizontal, 12).padding(.top, 53).frame(width: 185).background(
      theme == .dark ? Color(white: 0.244) : Color(white: 0.94))
  }
  var body: some View {
    HStack(spacing: 0) {
      sidebar
      Divider()
      VStack(spacing: 0) {
        HStack {
          Text(titles[m.page]).font(.system(size: 16, weight: .semibold))
          Spacer()
          if m.page < 2 {
            Button {
              m.file(false)
            } label: {
              Image(systemName: "square.and.arrow.down")
            }.buttonStyle(.plain).keyboardShortcut("o").help("Расшифровать файл · ⌘O").disabled(
              m.waiting || m.busy || m.recording)
            RecordButton(m: m)
          }
        }.frame(height: 53).padding(.horizontal, 24)
        if m.page == 2 {
          MeetingRoom(m: m, removal: $removal, detail: $detail)
        } else {
          ScrollView {
            VStack(alignment: .leading, spacing: 16) {
              if !m.info.isEmpty { Text(m.info).foregroundStyle(.secondary) }
              switch m.page {
              case 0: home
              case 1: dictation

              case 3: vocabulary
              case 4: helpPage
              case 5: settings
              default:
                UpdateCard()
                Link(
                  "Автор Voxlet · @lilkirkuz в Telegram",
                  destination: URL(string: "https://t.me/lilkirkuz")!)
                Text(
                  "Во «Встречах» нажми на название источника, чтобы выбрать микрофон, звук Mac или оба сразу. Уровни звука видны во время записи."
                ).block()
              }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 23).padding(
              .trailing, 32
            ).padding(.top, 11).padding(.bottom, 24)
          }.id(m.page)
        }
      }.background(theme == .dark ? Color(white: 0.18) : Color.white)
    }.ignoresSafeArea().frame(minWidth: 855, minHeight: 580).preferredColorScheme(
      appearance == 0 ? nil : appearance == 1 ? .light : .dark
    )
    .onChange(of: m.page) { _, _ in query = "" }
    .onChange(of: pillSize) { _, _ in
      if m.recording || m.preview { m.showHUD() }
    }
    .sheet(item: $detail) { e in Detail(e: e, m: m) }
    .alert(
      "Удалить запись и её расшифровку?",
      isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } })
    ) {
      Button("Отмена", role: .cancel) {}
      Button("Удалить", role: .destructive) {
        if let e = removal {
          try? FileManager.default.removeItem(at: e.audio)
          m.entries.removeAll { $0.id == e.id }
          m.save(m.entries, "history.json")
        }
      }
    }
  }
  var home: some View {
    let items = m.entries.filter { !$0.meeting }
    let n = items.reduce(0) { $0 + $1.text.split(whereSeparator: { $0.isWhitespace }).count }
    let seconds = items.reduce(0) { $0 + $1.seconds }
    return Group {
      VStack(spacing: 5) {
        HStack(spacing: 0) {
          VStack(alignment: .leading, spacing: 8) {
            Text("Сочетание клавиш").hint()
            HStack(spacing: 5) {
              Text(hold ? "Зажми" : "Нажми")
              Text(m.voiceEnabled ? "F5 · " + m.shortcut.title : m.shortcut.title).lineLimit(1)
                .minimumScaleFactor(0.7).font(.system(size: 12, weight: .semibold)).padding(
                  .horizontal, 7
                ).padding(.vertical, 4).background(
                  .primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
          VStack(alignment: .leading, spacing: 10) {
            Text("Микрофон").hint()
            HStack(spacing: 6) {
              Image(systemName: "headphones")
              Text(micName).lineLimit(1).minimumScaleFactor(0.78)
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
          VStack(alignment: .leading, spacing: 10) {
            Text("Статистика").hint()
            HStack(spacing: 5) {
              Text("\(n)")
              Text(
                (11...14).contains(n % 100)
                  ? "слов" : n % 10 == 1 ? "слово" : (2...4).contains(n % 10) ? "слова" : "слов"
              ).foregroundStyle(.secondary)
              Text("\(Int(Double(n)*60/max(1,seconds)))").padding(.leading, 6)
              Text("слов/мин").foregroundStyle(.secondary)
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.fontWeight(.medium).padding(.horizontal, 16).frame(height: 68).background(
          .primary.opacity(0.058),
          in: UnevenRoundedRectangle(
            topLeadingRadius: 16, bottomLeadingRadius: 5, bottomTrailingRadius: 5,
            topTrailingRadius: 16))
        HStack {
          VStack(alignment: .leading, spacing: 0) {
            Text("TinyASR").fontWeight(.semibold)
            Text("Русский · На устройстве").hint()
          }
          Spacer()
          Picker("Формат", selection: $style) {
            ForEach(styles.indices, id: \.self) { Text(styles[$0]).tag($0) }
          }.labelsHidden().frame(width: 145).controlSize(.small)
          Button {
            m.page = 1
          } label: {
            Image(systemName: "slider.horizontal.3")
          }.buttonStyle(.plain).help("Настроить диктовку")
        }.padding(.horizontal, 16).frame(height: 42).background(
          .primary.opacity(0.058),
          in: UnevenRoundedRectangle(
            topLeadingRadius: 5, bottomLeadingRadius: 16, bottomTrailingRadius: 16,
            topTrailingRadius: 5))
      }
      HStack(alignment: .top) {
        TextField("Здесь появится текст диктовки", text: $m.draft, axis: .vertical).textFieldStyle(
          .plain
        ).lineLimit(2...8)
        if !m.draft.isEmpty {
          Button {
            copyText(m.draft)
          } label: {
            Image(systemName: "doc.on.doc")
          }.help("Скопировать")
          Button {
            m.draft = ""
          } label: {
            Image(systemName: "xmark.circle")
          }.help("Очистить поле")
        }
      }.buttonStyle(.plain).padding(12).background(
        .primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12)
      ).overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blue.opacity(0.6)))
      history(items, "Диктовки")
      if items.isEmpty {
        VStack(spacing: 12) {
          Image(systemName: "waveform").font(.title).foregroundStyle(.cyan)
          Text(privacy ? "История выключена" : "Здесь появятся последние диктовки").foregroundStyle(
            .secondary)
          Button(privacy ? "Открыть настройки" : "Расшифровать файл…") {
            if privacy { m.page = 5 } else { m.file(false) }
          }.disabled(m.recording || m.busy)
        }.frame(maxWidth: .infinity).padding(.vertical, 44)
      }
    }
  }
  func history(_ items: [Entry], _ title: String) -> some View {
    VStack(spacing: 9) {
      HStack {
        Text(title).bold()
        Spacer()
        if !items.isEmpty {
          TextField("Поиск", text: $query).frame(width: 155).textFieldStyle(.roundedBorder)
        }
      }.padding(.top, 8)
      LazyVStack(spacing: 8) {
        ForEach(
          items.filter {
            query.isEmpty || $0.text.localizedCaseInsensitiveContains(query)
              || $0.source.localizedCaseInsensitiveContains(query)
          }
        ) { e in
          VStack(alignment: .leading, spacing: 9) {
            HStack {
              Text(e.source).lineLimit(1)
              Text(e.date.formatted(date: .abbreviated, time: .shortened))
              Text(clock(e.seconds))
              Spacer()
              if FileManager.default.fileExists(atPath: e.audio.path) {
                Button {
                  m.play(e)
                } label: {
                  Image(systemName: m.playing == e.id ? "stop.fill" : "play.fill")
                }
              }
              Button {
                copyText(e.text)
              } label: {
                Image(systemName: "doc.on.doc")
              }.help("Скопировать")
              Button {
                removal = e
              } label: {
                Image(systemName: "trash")
              }.help("Удалить")
            }.font(.caption).foregroundStyle(.secondary).buttonStyle(.plain)
            Button {
              detail = e
            } label: {
              Text(e.text).lineLimit(4).multilineTextAlignment(.leading).frame(
                maxWidth: .infinity, alignment: .leading
              ).contentShape(Rectangle())
            }.buttonStyle(.plain)
          }.block()
        }
      }
    }
  }
  var dictation: some View {
    Group {
      Text("Режим диктовки").bold()
      VStack(alignment: .leading, spacing: 12) {
        Picker("Формат текста", selection: $style) {
          ForEach(styles.indices, id: \.self) { Text(styles[$0]).tag($0) }
        }.pickerStyle(.segmented)
        Text(
          [
            "Пунктуация и регистр от TinyASR.", "Строчные буквы без точки в конце.",
            "Разделение предложений на пункты.",
          ][style]
        ).foregroundStyle(.secondary)
      }.block()
      Text("Распознавание").bold()
      VStack(spacing: 16) {
        HStack {
          Text("Голосовая модель")
          Spacer()
          Text("TinyASR · INT4").foregroundStyle(.secondary)
        }
        Divider()
        HStack {
          Text("Язык")
          Spacer()
          Text("Русский").foregroundStyle(.secondary)
        }
        Divider()
        HStack {
          Text("Микрофон")
          Spacer()
          Text(micName).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary).help(micName)
        }
        Divider()
        shortcutPicker
        VoiceSwitch(m: m)
        Toggle(isOn: $hold) {
          HStack {
            Text("Записывать только при удержании")
            Spacer()
          }
        }.toggleStyle(.switch).frame(
          maxWidth: .infinity, alignment: .leading)
      }.block()
      PillSettings(m: m)
      if !m.draft.isEmpty { Text(m.draft).textSelection(.enabled).block() }
    }
  }
  var shortcutPicker: some View { Recorder(m: m) }
  var vocabulary: some View {
    Group {
      Text("Замены текста").bold()
      HStack {
        TextField("Как слышит модель", text: $from)
        Image(systemName: "arrow.right")
        TextField("Как писать", text: $to)
        Button("Добавить") {
          m.rules.append(Rule(from: from.trimmingCharacters(in: .whitespaces), to: to))
          from = ""
          to = ""
        }.disabled(from.trimmingCharacters(in: .whitespaces).isEmpty || to.isEmpty)
      }.block()
      ForEach(m.rules) { r in
        HStack {
          Text(r.from)
          Image(systemName: "arrow.right").foregroundStyle(.secondary)
          Text(r.to)
          Spacer()
          Button {
            m.rules.removeAll { $0.id == r.id }
          } label: {
            Image(systemName: "minus.circle")
          }.buttonStyle(.plain)
        }.block()
      }
    }
  }
  var settings: some View {
    Group {
      VStack(alignment: .leading, spacing: 7) {
        Toggle("Автоматически вставлять текст в активное поле", isOn: Binding(
          get: { !copyOnly }, set: { copyOnly = !$0 }
        )).toggleStyle(.checkbox)
        Text(
          "Для автовставки по горячей клавише нужен «Универсальный доступ». Если поле сменилось, недоступно или автовставка выключена, текст копируется в буфер (⌘V)."
        ).font(.callout).foregroundStyle(.secondary)
      }.block()
      AccessSettings()
      UpdateCard()
      PillSettings(m: m)
      SourcePicker(m: m).block()
      Text("Управление").bold()
      VStack(alignment: .leading, spacing: 15) {
        Picker("Оформление", selection: $appearance) {
          Text("Системное").tag(0)
          Text("Светлое").tag(1)
          Text("Тёмное").tag(2)
        }
        Divider()
        shortcutPicker
        VoiceSwitch(m: m)
        Toggle(isOn: $hold) {
          HStack {
            Text("Записывать только при удержании")
            Spacer()
          }
        }
        Toggle(isOn: $backgroundStart) {
          HStack {
            Text("Запускать в фоне без главного окна")
            Spacer()
          }
        }
      }.toggleStyle(.switch).block()
      VStack(alignment: .leading, spacing: 12) {
        Toggle(isOn: $privacy) {
          HStack {
            Text("Не сохранять новые записи в истории")
            Spacer()
          }
        }
        Toggle(isOn: $audio) {
          HStack {
            Text("Хранить аудио диктовок")
            Spacer()
          }
        }.disabled(privacy)
        Toggle(isOn: $meetingAudio) {
          HStack {
            Text("Хранить аудио встреч")
            Spacer()
          }
        }.disabled(privacy)
        Button("Открыть папку истории") { NSWorkspace.shared.open(root) }
      }.toggleStyle(.switch).block()
    }
  }
  @ViewBuilder var helpPage: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Как диктовать").bold()
      Text(
        "Поставь курсор в поле ввода. "
          + (hold
            ? "Удерживай " + m.shortcut.title + " во время записи."
            : "Нажми " + m.shortcut.title + " для начала и ещё раз для остановки."))
      Text(
        "Крестик отменяет запись. Квадрат завершает её и запускает распознавание. Внутри Voxlet результат появится на главной странице."
      )
      Text("Закрывай главное окно крестиком или ⌘W: Voxlet останется в строке меню и продолжит слушать горячие клавиши. Для полного выхода выбери «Выйти из Voxlet» или ⌘Q.")
      Text("Нажми на текст в истории, чтобы открыть его целиком или экспортировать с таймкодами.")
      Text("Слова и записи обрабатываются на этом Mac. Историю можно отключить в настройках.")
    }.block()
    VStack(alignment: .leading, spacing: 10) {
      Text("Навигация с клавиатуры").bold()
      Text("⌘1–⌘7 переключают разделы в порядке бокового меню. Для настроек нажми ⌘ и запятую.")
      Text("На главной, в диктовке и во встречах нажми ⌘O, чтобы выбрать аудио или видео.")
    }.block()
  }
}
struct Detail: View {
  let e: Entry
  @ObservedObject var m: Model
  @Environment(\.dismiss) var dismiss
  @State var timed = false
  var content: String {
    if !timed { return e.text }
    return stride(from: 0, to: e.words.count, by: 12).map { i in
      "[" + clock(e.words[i].start) + "] "
        + e.words[i..<min(i + 12, e.words.count)].map { $0.text }.joined(separator: " ")
    }.joined(separator: "\n")
  }
  var body: some View {
    VStack(spacing: 18) {
      HStack {
        Text(e.source).bold()
        Text(clock(e.seconds))
        Spacer()
        Text(String(format: "Распознано за %.2f с", e.elapsed)).hint()
      }
      ScrollView {
        Text(content).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
          .lineSpacing(4)
      }
      HStack {
        Toggle("Таймкоды", isOn: $timed)
        Spacer()
        Button("Скопировать") { copyText(content) }
        Button("Экспорт…") {
          let p = NSSavePanel()
          p.allowedContentTypes = [.plainText]
          p.nameFieldStringValue = "Текст.txt"
          if p.runModal() == .OK, let url = p.url {
            do { try content.write(to: url, atomically: true, encoding: .utf8) } catch {
              NSApp.presentError(error)
            }
          }
        }
        Button("Готово") { dismiss() }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 610, height: 425)
  }
}
struct Tray: View {
  @ObservedObject private var updates = UpdateCenter.shared
  @ObservedObject var m: Model
  let openMain: () -> Void
  let quit: () -> Void
  var body: some View {
    Button("Открыть Voxlet", action: openMain)
    Button(m.recording ? "Остановить" : "Записать") { m.toggle(external: true) }.disabled(m.busy)
    if m.voiceEnabled {
      Button("Вернуть F5 диктовке Apple") { m.configureVoice(false) }.disabled(
        m.recording || m.busy)
    }
    if let e = m.entries.first { Button("Скопировать последнюю запись") { copyText(e.text) } }
    Divider()
    Button(updates.available == nil ? "Проверить обновления…" : "Доступно обновление…") {
      m.page = 6
      openMain()
      Task { await UpdateCenter.shared.check() }
    }
    Button("Выйти из Voxlet · ⌘Q", action: quit)
  }
}
@main struct Voxlet: App {
  @StateObject var m = Lifecycle.model
  @NSApplicationDelegateAdaptor(Lifecycle.self) var life
  init() {
    let args = CommandLine.arguments
    if args.count == 2 && args[1] == "--permissions" {
      print("AX=\(AXIsProcessTrusted()) mic=\(MicrophoneAccess.status.rawValue)")
      let ready = CGPreflightScreenCaptureAccess()
      print("ScreenPreflight=\(ready)")
      if ready {
        Task.detached {
          let result = await MeetingAccess.probe()
          print("MeetingAccess=\(result.label)")
          exit(result == .allowed ? 0 : 1)
        }
        dispatchMain()
      }
      exit(0)
    }
    if args.count == 3 && args[1] == "--check" {
      do {
        let (words, d) = try decode(URL(fileURLWithPath: args[2]))
        precondition(
          transform("Тест, тайни!", [Rule(from: "тайни", to: "TinyASR")], 0) == "Тест, TinyASR!")
        print(words.map { $0.text }.joined(separator: " "))
        fputs("duration: \(d)\n", stderr)
        exit(0)
      } catch {
        print(error)
        exit(1)
      }
    }
  }
  var body: some Scene {
    MenuBarExtra("Voxlet", systemImage: m.recording ? "record.circle.fill" : "waveform") {
      Tray(m: m, openMain: { life.openMainWindow() }, quit: { life.requestQuit() })
    }
  }
}

// There is one window and one model for the entire process. Closing the window
// hides it, rather than disposing of its SwiftUI content, hotkeys or recordings.
final class Lifecycle: NSObject, NSApplicationDelegate, NSWindowDelegate {
  static let model = Model()
  private var mainWindow: NSWindow?
  private var wantsBackground: Bool {
    prefs.bool(forKey: "background") || CommandLine.arguments.contains("--background")
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Install menu shortcuts after SwiftUI has initialized the menu bar extra.
    DispatchQueue.main.async {
      self.installMenus()
      if self.wantsBackground { self.hideMainWindow() } else { self.openMainWindow() }
    }
    if prefs.bool(forKey: "checkUpdatesOnLaunch") {
      Task { await UpdateCenter.shared.check() }
    }
  }

  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    openMainWindow()
    return false
  }

  private func ensureMainWindow() -> NSWindow {
    if let mainWindow { return mainWindow }
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 720),
      styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
      backing: .buffered, defer: false)
    window.title = "Voxlet"
    window.titleVisibility = .hidden
    window.titlebarAppearsTransparent = true
    window.isMovableByWindowBackground = true
    window.isReleasedWhenClosed = false
    window.contentMinSize = NSSize(width: 855, height: 580)
    window.contentViewController = NSHostingController(rootView: Main(m: Self.model))
    window.delegate = self
    window.center()
    mainWindow = window
    return window
  }

  @objc func openMainWindow() {
    NSApp.setActivationPolicy(.regular)
    let window = ensureMainWindow()
    if window.isMiniaturized { window.deminiaturize(nil) }
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  @objc func hideMainWindow() {
    mainWindow?.orderOut(nil)
    NSApp.setActivationPolicy(.accessory)
  }

  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if sender === mainWindow { hideMainWindow(); return false }
    return true
  }

  @objc private func closeCurrentWindow() {
    if let key = NSApp.keyWindow, key !== mainWindow { key.performClose(nil) }
    else { hideMainWindow() }
  }

  @objc private func openSettings() {
    Self.model.page = 5
    openMainWindow()
  }

  @objc private func navigate(_ sender: NSMenuItem) {
    Self.model.page = sender.tag
    openMainWindow()
  }

  @objc private func openAudio() {
    let m = Self.model
    guard !m.waiting && !m.busy && !m.recording else { return }
    m.file(m.page == 2)
  }

  // Confirm only our explicit Quit commands. OS logout/shutdown remains able
  // to terminate the process normally without an application blocking dialog.
  @objc func requestQuit() {
    let m = Self.model
    if m.recording || m.busy || m.waiting {
      let wasBackground = NSApp.activationPolicy() == .accessory
      NSApp.setActivationPolicy(.regular)
      NSApp.activate(ignoringOtherApps: true)
      let warning = NSAlert()
      warning.messageText = "Завершить Voxlet?"
      warning.informativeText = "Запись или распознавание ещё не завершены. При выходе результат может не сохраниться."
      warning.alertStyle = .warning
      warning.addButton(withTitle: "Продолжить работу")
      warning.addButton(withTitle: "Выйти")
      warning.buttons[1].keyEquivalent = ""
      guard warning.runModal() == .alertSecondButtonReturn else {
        if wasBackground { NSApp.setActivationPolicy(.accessory) }
        return
      }
    }
    NSApp.terminate(nil)
  }

  func applicationWillTerminate(_ notification: Notification) {
    Self.model.stop(true)
  }

  func installMenus() {
    let main = NSMenu()
    let app = NSMenu()
    let file = NSMenu(title: "Файл")
    let edit = NSMenu(title: "Правка")
    let view = NSMenu(title: "Вид")
    func add(_ menu: NSMenu, _ title: String, _ key: String,
             _ action: Selector, target: AnyObject? = nil, tag: Int = 0) {
      let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
      item.target = target
      item.tag = tag
      menu.addItem(item)
    }
    for menu in [app, file, edit, view] {
      let container = NSMenuItem()
      container.submenu = menu
      main.addItem(container)
    }
    add(app, "Настройки…", ",", #selector(openSettings), target: self)
    app.addItem(.separator())
    add(app, "Скрыть Voxlet", "h", #selector(NSApplication.hide(_:)), target: NSApp)
    add(app, "Выйти из Voxlet", "q", #selector(requestQuit), target: self)
    add(file, "Открыть Voxlet", "", #selector(openMainWindow), target: self)
    add(file, "Открыть аудио или видео…", "o", #selector(openAudio), target: self)
    add(file, "Закрыть окно", "w", #selector(closeCurrentWindow), target: self)
    add(edit, "Отменить", "z", Selector(("undo:")))
    let redo = NSMenuItem(title: "Повторить", action: Selector(("redo:")), keyEquivalent: "Z")
    redo.keyEquivalentModifierMask = [.command, .shift]
    edit.addItem(redo)
    add(edit, "Вырезать", "x", #selector(NSText.cut(_:)))
    add(edit, "Копировать", "c", #selector(NSText.copy(_:)))
    add(edit, "Вставить", "v", #selector(NSText.paste(_:)))
    add(edit, "Выделить всё", "a", #selector(NSText.selectAll(_:)))
    for i in titles.indices {
      add(view, titles[i], String(i + 1), #selector(navigate(_:)), target: self, tag: i)
    }
    NSApp.mainMenu = main
  }
}
