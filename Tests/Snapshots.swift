import SwiftUI

// Only linked by Tests/screens.sh, never included in the shipping app.
@main struct Snapshots {
  @MainActor static func main() {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let model = Model()
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    let text = "Проверка записи голоса. Сегодня хорошая погода, 12345."
    let words = (0..<3).flatMap { index in
      text.split(separator: " ").enumerated().map { pair in
        let start = Double(index * 7) + Double(pair.offset) * 0.6
        return Word(text: String(pair.element), start: start, end: start + 0.45)
      }
    }
    precondition(Passage.split(words).map(\.time) == [0,7,14])
    model.entries = [false,true,true].enumerated().map { pair in
      Entry(text: pair.element ? words.map(\.text).joined(separator:" ") : text,
        seconds: pair.element ? 21 : 5, elapsed: 0.2,
        source: ["Микрофон","Проверка таймкодов","Проверка записи"][pair.offset],
        meeting: pair.element, words: words)
    }
    model.rules = [Rule(from:"вокслет",to:"Voxlet"), Rule(from:"тайни аср",to:"TinyASR")]
    let win = NSWindow(contentRect: NSMakeRect(0,0,900,720), styleMask: [.borderless],
                       backing: .buffered, defer: false)
    func render<V:View>(_ v:V, _ name:String, _ w:CGFloat, _ h:CGFloat, _ dark:Bool) {
      win.appearance = NSAppearance(named:dark ? .darkAqua : .aqua)
      win.setContentSize(NSSize(width:w,height:h))
      let view = NSHostingView(rootView:v.frame(width:w,height:h)
        .environment(\.colorScheme,dark ? .dark : .light))
      win.contentView = view
      RunLoop.main.run(until: Date().addingTimeInterval(0.16))
      view.layoutSubtreeIfNeeded()
      let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
      view.cacheDisplay(in:view.bounds,to:rep)
      try! rep.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name+".png"))
    }
    for (w,h,dark) in [(900,720,true),(855,580,true),(1100,800,false)] {
      for i in titles.indices {
        model.page = i
        model.draft = i == 0 ? text : ""
        render(Main(m:model),"\(w)-\(i)",CGFloat(w),CGFloat(h),dark)
      }
    }
    model.page = 2
    model.meeting = true
    model.recording = true
    model.duration = 14
    model.meters = [0.35, 0.67]
    render(Main(m:model),"meeting-levels",855,580,true)
    model.recording = false
    model.meeting = false
    model.entries = []
    render(Main(m:model),"empty",900,720,true)
    let values = (0..<27).map{ CGFloat(4+18*abs(sin(Double($0)*1.8))) }
    for size in PillSize.allCases {
      render(VoicePill(size:size,levels:values,seconds:27,paused:false,cancel:{},stop:{}),
             "hud-\(size.rawValue)",size.width,size.height,true)
    }
    print(output.path)
  }
}
