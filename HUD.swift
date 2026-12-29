import SwiftUI

enum PillSize: Int, CaseIterable {
  case mini, compact, wide
  var name: String { ["Мини", "Компактный", "Большой"][rawValue] }
  var width: CGFloat { [104, 160, 222][rawValue] }
  var height: CGFloat { [26, 32, 40][rawValue] }
  var bars: Int { [11, 14, 24][rawValue] }
}
struct VoicePill: View {
  let size: PillSize
  let levels: [CGFloat]
  let seconds: Double
  let paused: Bool
  let cancel: () -> Void
  let stop: () -> Void
  @Environment(\.accessibilityReduceMotion) var reduce
  @State var hover = false
  var body: some View {
    let mini = size == .mini
    let big = size == .wide
    HStack(spacing: mini ? 3 : 7) {
      Button(action: cancel) {
        Image(systemName: "xmark").font(.system(size: mini ? 9 : 11, weight: .bold))
          .foregroundStyle(hover ? .white : Color(white: 0.68))
          .frame(width: mini ? 19 : 22, height: size.height - 4).contentShape(Rectangle())
      }.help("Отменить запись").accessibilityLabel("Отменить запись")
      if paused {
        Image(systemName: "pause.fill").foregroundStyle(.orange).frame(maxWidth: .infinity)
      } else {
        HStack(spacing: mini ? 1.5 : 2) {
          ForEach(0..<size.bars, id: \.self) { i in
            let value = levels[levels.count - size.bars + i]
            let envelope = 0.52 + 0.48 * sin(Double(i + 1) * Double.pi / Double(size.bars + 1))
            Capsule().fill(
              LinearGradient(
                colors: [
                  Color(red: 0.34, green: 1, blue: 0.9), Color(red: 0.17, green: 0.64, blue: 1),
                ], startPoint: .leading, endPoint: .trailing)
            )
            .frame(width: mini ? 2 : 2.5, height: max(2.5, value * size.height / 39 * envelope))
            .animation(reduce ? nil : .easeInOut(duration: 0.105), value: value)
          }
        }.frame(maxWidth: .infinity)
      }
      if !mini {
        Text(clock(seconds)).font(.system(size: big ? 12 : 11, weight: .medium, design: .rounded))
          .monospacedDigit().contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.7)
      }
      Button(action: stop) {
        ZStack {
          Circle().fill(Color.red.opacity(hover ? 0.32 : 0.16)).frame(
            width: big ? 24 : mini ? 17 : 20)
          RoundedRectangle(cornerRadius: 2).fill(Color(red: 1, green: 0.36, blue: 0.38)).frame(
            width: big ? 10 : 8, height: big ? 10 : 8)
        }.frame(width: big ? 26 : 20, height: size.height - 4).contentShape(Rectangle())
      }.help("Завершить запись").accessibilityLabel("Завершить запись")
    }.buttonStyle(.plain).padding(.horizontal, mini ? 4 : 7)
      .frame(width: size.width, height: size.height)
      .background(
        LinearGradient(
          colors: [Color(white: 0.115), Color(white: 0.025)], startPoint: .top, endPoint: .bottom),
        in: Capsule()
      )
      .overlay(
        RoundedRectangle(cornerRadius: size.height / 2, style: .circular).strokeBorder(
          .white.opacity(hover ? 0.32 : 0.16), lineWidth: 1)
      )
      .foregroundStyle(.white).shadow(color: .black.opacity(0.28), radius: 4, y: 2)
      .onHover { hover = $0 }.animation(reduce ? nil : .easeOut(duration: 0.14), value: hover)
  }
}
struct HUD: View {
  @ObservedObject var m: Model
  @AppStorage("pillSize") var selected = 1
  var body: some View {
    let size = PillSize(rawValue: selected) ?? .compact
    Group {
      if m.recording || m.preview {
        VoicePill(
          size: size, levels: m.levels, seconds: m.duration, paused: m.paused,
          cancel: { m.preview ? m.endDemo() : m.stop(true) },
          stop: { m.preview ? m.endDemo() : m.stop() })
      } else if m.busy {
        HStack(spacing: 7) {
          ProgressView().controlSize(.mini)
          Text("Распознаю").font(.caption)
        }.frame(width: size.width, height: size.height).background(.black, in: Capsule())
      } else if !m.info.isEmpty {
        Text(m.info).font(.system(size: 12, weight: .medium)).multilineTextAlignment(.center)
          .lineLimit(3).padding(.horizontal, 14).padding(.vertical, 8).background(
            .black, in: RoundedRectangle(cornerRadius: 17))
      }
    }.foregroundStyle(.white).preferredColorScheme(.dark)
  }
}
struct PillSettings: View {
  @ObservedObject var m: Model
  @AppStorage("pillSize") var size = 1
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Label("Индикатор записи", systemImage: "waveform").fontWeight(.semibold)
        Spacer()
        Button(m.preview ? "Скрыть" : "Предпросмотр") { m.preview ? m.endDemo() : m.demo() }
          .disabled(m.busy || m.recording)
      }
      HStack(spacing: 8) {
        ForEach(PillSize.allCases, id: \.rawValue) { s in
          Button {
            size = s.rawValue
            if !m.preview && !m.busy && !m.recording { m.demo() }
          } label: {
            VStack(spacing: 6) {
              HStack(spacing: 3) {
                ForEach(0..<(5 + s.rawValue * 3), id: \.self) { i in
                  Capsule().fill(.cyan).frame(
                    width: 2, height: CGFloat([4, 8, 13, 6, 9, 15, 7][i % 7]))
                }
                Circle().fill(.red).frame(width: 5, height: 5)
              }.frame(width: s.width * 0.49, height: s.height * 0.56 + 5).background(
                .black, in: Capsule()
              ).frame(height: 30)
              Text(s.name).font(.callout)
            }.padding(.vertical, 9).frame(maxWidth: .infinity).background(
              size == s.rawValue ? Color.accentColor.opacity(0.13) : Color.primary.opacity(0.04),
              in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 10).stroke(
                size == s.rawValue ? Color.accentColor : Color.clear))
          }.buttonStyle(.plain)
        }
      }
    }.block()
  }
}
extension Model {
  func demo() {
    guard !preview && !recording && !busy else { return }
    demoTimer?.invalidate()
    preview = true
    duration = 0
    showHUD()
    var tick = 0
    demoTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { t in
      guard self.preview else {
        t.invalidate()
        return
      }
      tick += 1
      self.duration = Double(tick) * 0.06
      let a = sin(self.duration * 4) * 0.45 + 0.55
      self.levels =
        Array(self.levels.dropFirst()) + [CGFloat(3 + 19 * a * abs(sin(self.duration * 18)))]
      if tick >= 100 {
        self.endDemo()
        t.invalidate()
      }
    }
  }
  func endDemo() {
    demoTimer?.invalidate()
    demoTimer = nil
    preview = false
    hideHUD()
  }
  func hideHUD() {
    guard let p = hud else { return }
    hideWork?.cancel()
    let work = DispatchWorkItem { p.orderOut(nil) }
    hideWork = work
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.16
      p.animator().alphaValue = 0
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.17, execute: work)
  }
  func showHUD() {
    hideWork?.cancel()
    if hud == nil {
      let p = NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 420, height: 72),
        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
      p.level = .statusBar
      p.acceptsMouseMovedEvents = true
      p.isOpaque = false
      p.backgroundColor = .clear
      p.hasShadow = false
      p.hidesOnDeactivate = false
      p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
      let content = NSHostingView(
        rootView: HUD(m: self).frame(maxWidth: .infinity, maxHeight: .infinity))
      content.sizingOptions = []
      p.contentView = content
      hud = p
    }
    guard let p = hud,
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    let frame = screen.visibleFrame
    let top = min(frame.maxY, screen.frame.maxY - screen.safeAreaInsets.top)
    let selected = PillSize(rawValue: prefs.object(forKey: "pillSize") as? Int ?? 1) ?? .compact
    let w = recording || preview ? selected.width + 12 : 380
    let h = recording || preview ? selected.height + 14 : 70
    let rect = NSRect(x: round(frame.midX - w / 2), y: top - h - 2, width: w, height: h)
    let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    if p.isVisible && p.alphaValue > 0.9 && (recording || preview) {
      NSAnimationContext.runAnimationGroup { ctx in
        ctx.duration = reduce ? 0 : 0.18
        p.animator().setFrame(rect, display: true)
      }
      return
    }
    p.setFrame(rect.offsetBy(dx: 0, dy: reduce ? 0 : 13), display: false)
    p.alphaValue = 0
    p.orderFrontRegardless()
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = reduce ? 0 : 0.23
      ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
      p.animator().setFrame(rect, display: true)
      p.animator().alphaValue = 1
    }
  }
}
