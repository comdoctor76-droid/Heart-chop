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

// 옵션 창을 열고, 저장한 값이 다시 읽히는지 확인한다.
guard view.hasConfigureSheet, let sheet = view.configureSheet, let content = sheet.contentView else { fatalError("옵션 창이 없습니다") }
func find<T: NSView>(_ type: T.Type, in root: NSView) -> [T] {
    root.subviews.flatMap { ($0 as? T).map { [$0] } ?? find(type, in: $0) }
}
let menu = find(NSPopUpButton.self, in: content)[0], slider = find(NSSlider.self, in: content)[0]
print("화면 방식:", menu.itemTitles.filter { !$0.isEmpty })
menu.selectItem(withTitle: "코드 도시")
slider.doubleValue = 1
_ = menu.target?.perform(menu.action, with: menu)
find(NSButton.self, in: content).first { $0.title == "저장" }!.performClick(nil)
let store = ScreenSaverDefaults(forModuleWithName: "local.autocoder.screensaver")!
store.synchronize()
guard store.string(forKey: "scene") == "city", store.double(forKey: "speed") == 2 else { fatalError("저장되지 않았습니다") }
_ = view.configureSheet
guard menu.titleOfSelectedItem == "코드 도시", slider.doubleValue == 1 else { fatalError("다시 읽지 못했습니다") }
print("OK", NSStringFromClass(type))
