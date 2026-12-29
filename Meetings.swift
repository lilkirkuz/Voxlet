import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

struct Passage: Identifiable {
  let id: Int
  let time: Double
  let text: String
  static func split(_ words: [Word]) -> [Passage] {
    var result = [Passage]()
    var first = 0
    for i in words.indices {
      let end =
        i == words.count - 1 || i - first >= 37
        || (i - first >= 8 && ".!?…".contains(words[i].text.last ?? " "))
        || words[i + 1].start - words[i].end > 1.3
      if end {
        result.append(
          Passage(
            id: first, time: words[first].start,
            text: words[first...i].map(\.text).joined(separator: " ")))
        first = i + 1
      }
    }
    return result
  }
}

struct MeetingRoom: View {
  @ObservedObject var m: Model
  @Binding var removal: Entry?
  @Binding var detail: Entry?
  @AppStorage("meetingSource") var source = 0
  @State var selected: UUID?
  @State var query = ""
  @State var hovering = false
  @AppStorage("meetingAudio") var audio = prefs.bool(forKey: "audio")
  @AppStorage("private") var privacy = false
  var items: [Entry] { m.entries.filter { $0.meeting } }
  var results: [Entry] {
    items.filter {
      query.isEmpty || $0.source.localizedCaseInsensitiveContains(query)
        || $0.text.localizedCaseInsensitiveContains(query)
    }
  }
  var active: Entry? { results.first { $0.id == selected } ?? results.first }
  var live: Bool { m.recording && m.meeting }
  var body: some View {
    VStack(spacing: 14) {
      if !m.info.isEmpty { Text(m.info).foregroundStyle(.secondary) }
      if live { SourcePicker(m: m) }
      HStack(spacing: 12) {
        Image(systemName: live ? "waveform" : source == 1 ? "mic.fill" : "speaker.wave.2.fill")
          .font(.title3).foregroundStyle(
            live ? Color.red : .cyan
          ).frame(width: 36, height: 36).background(.primary.opacity(0.055), in: Circle())
        VStack(alignment: .leading, spacing: 4) {
          if live {
            Text(m.paused ? "На паузе" : "Идёт запись").fontWeight(.semibold)
          } else {
            Menu {
              Picker("Источник звука", selection: $source) {
                ForEach(MeetingSource.allCases, id: \.rawValue) { option in
                  Text(option.label).tag(option.rawValue)
                }
              }.pickerStyle(.inline)
            } label: {
              HStack(spacing: 5) {
                Text(source == 1 ? micName : source == 2 ? "Звук Mac" : "Микрофон + Mac")
                  .fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.caption2.bold()).foregroundStyle(.secondary)
              }
            }.menuStyle(.borderlessButton).menuIndicator(.hidden)
              .disabled(m.waiting || m.busy || m.recording)
              .accessibilityLabel("Источник звука")
              .accessibilityValue((MeetingSource(rawValue: source) ?? .both).label)
              .help("Выбрать источник звука для встречи")
          }
          Text(
            live
              ? clock(m.duration)
              : privacy
                ? "История выключена"
                : audio ? "Аудио и текст" : "Только текст"
          ).hint().monospacedDigit()
        }
        Spacer(minLength: 4)
        if live {
          Button(m.paused ? "Продолжить" : "Пауза") { m.pauseMeeting() }
          Button("Завершить") { m.stop() }.buttonStyle(.borderedProminent).tint(.red)
        } else {
          if !privacy && !items.isEmpty {
            Menu {
              Toggle("Хранить аудио встреч", isOn: $audio)
            } label: {
              Image(systemName: "slider.horizontal.3")
            }.menuStyle(.borderlessButton).fixedSize().help("Настройки записи")
          }
          Button {
            m.file(true)
          } label: {
            Label("Импорт", systemImage: "square.and.arrow.down")
          }.keyboardShortcut("o").help("Импортировать файл · ⌘O")
            .disabled(m.waiting || m.busy || m.recording)
          Button {
            m.toggle(asMeeting: true)
          } label: {
            Label(
              m.waiting ? "Подключение…" : m.busy ? "Распознаю…" : "Новая встреча",
              systemImage: m.busy ? "hourglass" : "record.circle")
          }.buttonStyle(.borderedProminent).disabled(m.waiting || m.busy || m.recording)
        }
      }.controlSize(.large).block()
      if items.isEmpty {
        VStack(spacing: 14) {
          Spacer()
          Image(systemName: "waveform.and.mic").font(.system(size: 36, weight: .light))
            .foregroundStyle(.cyan)
          Text(live ? "Запись встречи" : "Перетащи аудио или видео сюда").font(
            .title3.weight(.semibold))
          Text(
            live
              ? "После остановки здесь появится расшифровка."
              : "Или нажми «Новая встреча». Речь распознаётся на этом Mac."
          ).foregroundStyle(.secondary).multilineTextAlignment(.center)
          if !privacy && !live {
            Toggle("Сохранять аудио для перемотки по тексту", isOn: $audio).toggleStyle(.switch)
              .controlSize(.small).fixedSize()
          }
          Spacer()
        }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).overlay(
          RoundedRectangle(cornerRadius: 16).stroke(
            .secondary.opacity(0.38), style: StrokeStyle(lineWidth: 1, dash: [5, 5])))
      } else {
        HStack(spacing: 0) {
          VStack(spacing: 10) {
            TextField("Поиск по встречам", text: $query).textFieldStyle(.roundedBorder)
            ScrollView {
              LazyVStack(spacing: 4) {
                ForEach(results) { e in
                  Button {
                    selected = e.id
                  } label: {
                    VStack(alignment: .leading, spacing: 6) {
                      HStack {
                        Text(e.date.formatted(date: .abbreviated, time: .shortened))
                        Spacer()
                        Text(clock(e.seconds)).monospacedDigit()
                      }.hint()
                      Text(e.source == "Встреча" ? e.text : e.source).fontWeight(.medium).lineLimit(
                        2
                      ).multilineTextAlignment(.leading)
                    }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(
                      active?.id == e.id ? Color.accentColor.opacity(0.18) : .clear,
                      in: RoundedRectangle(cornerRadius: 10)
                    ).contentShape(Rectangle())
                  }.buttonStyle(.plain)
                }
              }
            }
          }.padding(10).frame(width: 210)
          Divider()
          if let e = active {
            MeetingPage(m: m, e: e, detail: $detail, removal: $removal).id(e.id)
          } else {
            Text("Совпадений нет").foregroundStyle(.secondary).frame(maxWidth: .infinity)
          }
        }.background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 15))
      }
    }.padding(.horizontal, 22).padding(.bottom, 22)
      .overlay {
        if hovering {
          RoundedRectangle(cornerRadius: 16).stroke(.cyan, lineWidth: 2).padding(10)
            .allowsHitTesting(false)
        }
      }
      .dropDestination(for: URL.self) { urls, _ in
        guard !m.waiting, !m.busy, !m.recording, urls.count == 1, let url = urls.first,
          url.isFileURL,
          let type = UTType(filenameExtension: url.pathExtension),
          type.conforms(to: .audio) || type.conforms(to: .movie)
        else { return false }
        m.process(url, meeting: true)
        return true
      } isTargeted: {
        hovering = $0
      }
      .onChange(of: items.first?.id) { _, id in
        query = ""
        selected = id
      }
  }
}
struct MeetingPage: View {
  @ObservedObject var m: Model
  let e: Entry
  @Binding var detail: Entry?
  @Binding var removal: Entry?
  @State var timed = true
  @State var editing = false
  @State var name = ""
  @State var chunks = [Passage]()
  @State var position = 0.0
  @State var audio: AVAudioPlayer?
  @State var playing = false
  @State var copied = false
  func play(_ at: Double) {
    guard let a = audio, !m.recording else { return }
    a.currentTime = at
    position = at
    playing = a.play()
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Button {
          name = e.source
          editing = true
        } label: {
          HStack {
            Text(e.source).font(.headline).lineLimit(1)
            Image(systemName: "pencil").foregroundStyle(.secondary)
          }
        }.buttonStyle(.plain).help("Переименовать")
        Spacer()
        Button {
          copyText(e.text)
          copied = true
          DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { copied = false }
        } label: {
          Image(systemName: copied ? "checkmark" : "doc.on.doc")
        }.help("Скопировать текст")
        Button {
          detail = e
        } label: {
          Image(systemName: "square.and.arrow.up")
        }.help("Открыть и экспортировать")
        Button {
          removal = e
        } label: {
          Image(systemName: "trash")
        }.help("Удалить")
      }.buttonStyle(.borderless)
      Text(e.date.formatted(date: .long, time: .shortened) + " · " + clock(e.seconds)).hint()
      if let a = audio {
        HStack {
          Button {
            if playing {
              a.pause()
              playing = false
            } else {
              play(position >= a.duration ? 0 : position)
            }
          } label: {
            Image(systemName: playing ? "pause.fill" : "play.fill")
          }.buttonStyle(.plain)
          Slider(
            value: Binding(
              get: { position },
              set: {
                position = $0
                a.currentTime = $0
              }), in: 0...max(a.duration, 0.01))
          Text(clock(position)).monospacedDigit().font(.caption)
        }.disabled(m.recording)
      }
      Picker("", selection: $timed) {
        Text("По времени").tag(true)
        Text("Текст").tag(false)
      }.labelsHidden().pickerStyle(.segmented)
      ScrollView {
        if timed && !chunks.isEmpty {
          LazyVStack(alignment: .leading, spacing: 15) {
            ForEach(chunks) { chunk in
              HStack(alignment: .firstTextBaseline, spacing: 10) {
                Button(clock(chunk.time)) { play(chunk.time) }.font(
                  .system(size: 11, weight: .medium, design: .monospaced)
                ).buttonStyle(.plain).foregroundStyle(audio == nil ? Color.secondary : .cyan)
                  .disabled(audio == nil || m.recording)
                Text(chunk.text).lineSpacing(4).textSelection(.enabled).frame(
                  maxWidth: .infinity, alignment: .leading)
              }
            }
          }
        } else {
          Text(e.text).lineSpacing(4).textSelection(.enabled).frame(
            maxWidth: .infinity, alignment: .leading)
        }
      }
    }.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .onAppear {
        chunks = Passage.split(e.words)
        audio = try? AVAudioPlayer(contentsOf: e.audio)
      }
      .onReceive(Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()) { _ in
        guard let a = audio, playing else { return }
        if m.recording {
          a.pause()
          playing = false
          return
        }
        position = a.isPlaying ? a.currentTime : a.duration
        playing = a.isPlaying
      }
      .onDisappear { audio?.stop() }
      .alert("Название встречи", isPresented: $editing) {
        TextField("Название", text: $name)
        Button("Отмена", role: .cancel) {}
        Button("Сохранить") {
          if let i = m.entries.firstIndex(where: { $0.id == e.id }) {
            m.entries[i].source = name.trimmingCharacters(in: .whitespacesAndNewlines)
            m.save(m.entries, "history.json")
          }
        }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
  }
}

struct SourcePicker: View {
  @ObservedObject var m: Model
  @AppStorage("meetingSource") var selected = 0
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      if !(m.recording && m.meeting) {
        Picker("Запись встреч", selection: $selected) {
          ForEach(MeetingSource.allCases, id: \.rawValue) { s in Text(s.label).tag(s.rawValue) }
        }.pickerStyle(.segmented).disabled(m.recording || m.waiting || m.busy)
      }
      if m.recording && m.meeting {
        HStack(spacing: 18) {
          if selected != 2 { meter("Микрофон", m.meters[0]) }
          if selected != 1 { meter("Звук Mac", m.meters[1]) }
        }
      } else {
        Text(
          selected == 0
            ? "Микрофон и звук приложений смешиваются в одну дорожку. Чтобы избежать эха, используй наушники."
            : selected == 1
              ? "Записывается только выбранный в macOS микрофон."
              : "Только звук приложений, включая уведомления. Микрофон выключен."
        ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
  func meter(_ name: String, _ level: Double) -> some View {
    HStack {
      Text(name).font(.caption)
      ProgressView(value: m.paused ? 0 : level).progressViewStyle(.linear).tint(.teal)
    }
  }
}
