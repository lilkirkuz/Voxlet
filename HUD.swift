import SwiftUI

struct HUD: View {
  @ObservedObject var m: Model
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    HStack(spacing: 12) {
      if m.recording || m.preview {
        Button {
          m.preview ? m.endDemo() : m.stop(true)
        } label: {
          Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(
            .secondary
          ).frame(width: 22, height: 24)
        }.help("Отменить")
        HStack(spacing: 2) {
          ForEach(0..<27, id: \.self) { i in
            Capsule().fill(
              LinearGradient(colors: [.white, .cyan], startPoint: .top, endPoint: .bottom)
            )
            .frame(width: 2.5, height: m.levels[i]).animation(
              reduce ? nil : .easeInOut(duration: 0.115), value: m.levels[i])
          }
        }.frame(height: 26)
        Text(clock(m.duration)).monospacedDigit().contentTransition(.numericText())
        Button {
          m.preview ? m.endDemo() : m.stop()
        } label: {
          ZStack {
            Circle().fill(.red.opacity(0.23)).frame(width: 25, height: 25)
            RoundedRectangle(cornerRadius: 3).fill(Color(red: 1, green: 0.32, blue: 0.36)).frame(
              width: 11, height: 11)
          }
        }.help("Остановить")
      } else if m.busy {
        ProgressView().controlSize(.small)
        Text("Распознаю…")
      } else {
        Text(m.info).multilineTextAlignment(.center).lineLimit(2)
      }
    }.buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 13).frame(
      minHeight: 46
    )
    .background(.black.opacity(0.96), in: Capsule()).overlay(Capsule().stroke(.white.opacity(0.19)))
    .shadow(color: .black.opacity(0.25), radius: 7, y: 3)
    .foregroundStyle(.white).preferredColorScheme(.dark)
    .animation(reduce ? nil : .spring(duration: 0.29, bounce: 0.15), value: m.busy)
  }
}
extension Model {
  func demo() {
    guard !preview && !recording && !busy else { return }
    preview = true
    duration = 0
    showHUD()
    var tick = 0
    Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { t in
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
      p.isOpaque = false
      p.backgroundColor = .clear
      p.hasShadow = false
      p.hidesOnDeactivate = false
      p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
      p.contentView = NSHostingView(rootView: HUD(m: self).frame(width: 420, height: 72))
      hud = p
    }
    guard let p = hud,
      let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
        ?? NSScreen.main
    else { return }
    let frame = screen.visibleFrame
    let top = min(frame.maxY, screen.frame.maxY - screen.safeAreaInsets.top)
    let rect = NSRect(x: frame.midX - 210, y: top - 72, width: 420, height: 72)
    let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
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
