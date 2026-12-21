import AppKit
import ScreenSaver

// 시스템이 하는 것처럼 .saver 번들을 읽어 화면을 만들 수 있는지 확인한다.
_ = NSApplication.shared
guard let bundle = Bundle(path: CommandLine.arguments[1]), bundle.load(),
      let type = bundle.principalClass as? ScreenSaverView.Type,
      let view = type.init(frame: NSRect(x: 0, y: 0, width: 800, height: 500), isPreview: true) else {
    fatalError("번들을 읽지 못했습니다")
}
view.startAnimation()
for _ in 0..<60 { view.animateOneFrame() }
let image = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
view.cacheDisplay(in: view.bounds, to: image)
view.stopAnimation()
print("OK", NSStringFromClass(type))
