import AppKit

// 설치하지 않고 창에서 확인하기 위한 작은 앱.
//   AutoCoderPreview                                   창으로 실행
//   AutoCoderPreview --snapshot out.png 초 가로 세로     지정한 시점의 화면을 그림으로 저장

let app = NSApplication.shared
let args = CommandLine.arguments

if args.count == 6, args[1] == "--snapshot",
   let seconds = Double(args[3]), let width = Double(args[4]), let height = Double(args[5]) {
    let view = AutoCoderView(frame: NSRect(x: 0, y: 0, width: width, height: height), isPreview: false)!
    let started = Date()
    let frames = Int(seconds * 30)
    for i in 0..<frames {
        // CPU 사용률은 실제 시간 차이로 계산되므로 1초에 해당할 때마다 잠깐 기다린다.
        if i % 30 == 0 { usleep(20_000) }
        view.advance(1.0 / 30)
    }
    guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
    let drawing = Date()
    for _ in 0..<30 {
        view.advance(1.0 / 30)
        view.cacheDisplay(in: view.bounds, to: image)
    }
    print(String(format: "진행 %.2f초, 한 화면 그리기 평균 %.1fms",
                 drawing.timeIntervalSince(started), Date().timeIntervalSince(drawing) / 30 * 1000))
    guard let png = image.representation(using: .png, properties: [:]) else { exit(1) }
    try png.write(to: URL(fileURLWithPath: args[2]))
    exit(0)
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
                      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
window.title = "AutoCoder 미리보기"
let view = AutoCoderView(frame: window.contentLayoutRect, isPreview: false)!
window.contentView = view
window.center()
window.makeKeyAndOrderFront(nil)
view.startAnimation()
app.activate(ignoringOtherApps: true)
app.run()
