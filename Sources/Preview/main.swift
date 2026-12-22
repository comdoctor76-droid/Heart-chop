import AppKit

// 설치하지 않고 창에서 확인하기 위한 작은 앱.
//   AutoCoderPreview                                          창으로 실행
//   AutoCoderPreview --snapshot out.png 초 가로 세로 화면 속도    지정한 시점의 화면을 그림으로 저장
//   AutoCoderPreview --options out.png 화면 속도                옵션 창을 그림으로 저장

let app = NSApplication.shared
let args = CommandLine.arguments

func write(_ view: NSView, to path: String) throws {
    guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
    view.cacheDisplay(in: view.bounds, to: image)
    guard let png = image.representation(using: .png, properties: [:]) else { exit(1) }
    try png.write(to: URL(fileURLWithPath: path))
}

if args.count == 8, args[1] == "--snapshot",
   let seconds = Double(args[3]), let width = Double(args[4]), let height = Double(args[5]) {
    let view = AutoCoderView(frame: NSRect(x: 0, y: 0, width: width, height: height), isPreview: false)!
    view.show(Settings(storedScene: args[6], storedSpeed: Double(args[7])))
    for i in 0..<Int(seconds * 30) {
        // CPU 사용률은 실제 시간 차이로 계산되므로 1초에 해당할 때마다 잠깐 기다린다.
        if i % 30 == 0 { usleep(20_000) }
        view.advance(1.0 / 30)
    }
    guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
    view.cacheDisplay(in: view.bounds, to: image)
    let started = Date()
    for _ in 0..<20 {
        view.advance(1.0 / 30)
        view.cacheDisplay(in: view.bounds, to: image)
    }
    print(String(format: "%@ %dx%d: 한 화면 그리기 평균 %.1fms", args[6], image.pixelsWide, image.pixelsHigh,
                 Date().timeIntervalSince(started) / 20 * 1000))
    try write(view, to: args[2])
    exit(0)
}

if args.count == 5, args[1] == "--options" {
    let panel = OptionsPanel()
    panel.open(with: Settings(storedScene: args[3], storedSpeed: Double(args[4]))) {}
    RunLoop.main.run(until: Date().addingTimeInterval(6))
    panel.window.contentView!.layoutSubtreeIfNeeded()
    try write(panel.window.contentView!, to: args[2])
    exit(0)
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    @objc func showOptions() {
        guard window.attachedSheet == nil, let sheet = view.configureSheet else { return }
        window.beginSheet(sheet)
    }
}

let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)

let menuBar = NSMenu(), appItem = NSMenuItem(), appMenu = NSMenu()
let optionsItem = appMenu.addItem(withTitle: "옵션…", action: #selector(Delegate.showOptions), keyEquivalent: ",")
optionsItem.target = delegate
appMenu.addItem(withTitle: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu
menuBar.addItem(appItem)
app.mainMenu = menuBar

let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
                      styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
window.title = "AutoCoder 미리보기"
let view = AutoCoderView(frame: window.contentLayoutRect, isPreview: false)!
window.contentView = view

let button = NSButton(title: "옵션…", target: delegate, action: #selector(Delegate.showOptions))
button.sizeToFit()
let corner = NSTitlebarAccessoryViewController()
corner.view = NSView(frame: NSRect(x: 0, y: 0, width: button.frame.width + 12, height: button.frame.height))
corner.view.addSubview(button)
corner.layoutAttribute = .right
window.addTitlebarAccessoryViewController(corner)

window.center()
window.makeKeyAndOrderFront(nil)
view.startAnimation()
app.activate(ignoringOtherApps: true)
app.run()
