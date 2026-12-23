import AppKit

/// 시스템 설정의 "옵션" 버튼으로 여는 창. 화면 방식과 속도를 고른다.
final class OptionsPanel: NSObject {
    let window: NSWindow
    private let menu = NSPopUpButton(frame: .zero, pullsDown: false)
    /// 가운데가 1배, 양 끝이 1/4 배와 4배가 되도록 로그 눈금을 쓴다.
    private let slider = NSSlider(value: 0, minValue: -2, maxValue: 2, target: nil, action: nil)
    private let speedLabel = NSTextField(labelWithString: "")
    private let preview = AutoCoderView(frame: NSRect(x: 0, y: 0, width: 432, height: 270), isPreview: true)!
    private var timer: Timer?
    private var onSave: () -> Void = {}

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 460), styleMask: [.titled], backing: .buffered, defer: true)
        super.init()
        window.title = "AutoCoder 옵션"
        window.isReleasedWhenClosed = false

        for kind in SceneKind.allCases {
            menu.addItem(withTitle: kind.title)
            menu.lastItem?.representedObject = kind.rawValue
        }
        menu.menu?.addItem(.separator())
        menu.addItem(withTitle: "랜덤 (켤 때마다 하나씩)")
        menu.lastItem?.representedObject = "random"
        menu.target = self
        menu.action = #selector(changed)

        slider.numberOfTickMarks = 5
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(changed)
        speedLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        speedLabel.alignment = .right

        let cancel = NSButton(title: "취소", target: self, action: #selector(cancelled))
        cancel.keyEquivalent = "\u{1b}"
        let save = NSButton(title: "저장", target: self, action: #selector(saved))
        save.keyEquivalent = "\r"

        let sceneRow = NSStackView(views: [NSTextField(labelWithString: "화면 방식"), menu])
        let speedRow = NSStackView(views: [NSTextField(labelWithString: "올라가는 속도"), NSTextField(labelWithString: "느리게"), slider,
                                           NSTextField(labelWithString: "빠르게"), speedLabel])
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        // 지금 설치된 것이 어느 버전인지 확인할 수 있게 한다.
        let commit = Bundle(for: OptionsPanel.self).object(forInfoDictionaryKey: "AutoCoderCommit") as? String
        let version = NSTextField(labelWithString: "버전 " + (commit ?? "개발 빌드"))
        version.textColor = .secondaryLabelColor
        let buttons = NSStackView(views: [version, spacer, cancel, save])
        let stack = NSStackView(views: [preview, sceneRow, speedRow, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.edgeInsets = NSEdgeInsets(top: 24, left: 24, bottom: 20, right: 24)
        stack.translatesAutoresizingMaskIntoConstraints = false
        preview.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        window.contentView = content
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor), stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor), stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            preview.widthAnchor.constraint(equalToConstant: 432), preview.heightAnchor.constraint(equalToConstant: 270),
            sceneRow.widthAnchor.constraint(equalToConstant: 432), speedRow.widthAnchor.constraint(equalToConstant: 432),
            buttons.widthAnchor.constraint(equalToConstant: 432), speedLabel.widthAnchor.constraint(equalToConstant: 48),
        ])
        window.setContentSize(content.fittingSize)
    }

    func open(with settings: Settings, onSave: @escaping () -> Void) {
        self.onSave = onSave
        menu.selectItem(at: menu.indexOfItem(withRepresentedObject: settings.storedScene))
        slider.doubleValue = log2(settings.speed)
        changed()
        // 시스템이 창을 다른 방식으로 띄워도 움직이도록 미리보기는 직접 돌린다.
        timer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.preview.animateOneFrame() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private var chosen: Settings {
        Settings(storedScene: menu.selectedItem?.representedObject as? String, storedSpeed: pow(2, slider.doubleValue))
    }

    @objc private func changed() {
        speedLabel.stringValue = String(format: "%.1f배", chosen.speed)
        preview.show(chosen)
    }

    @objc private func saved() {
        SettingsStore.save(chosen)
        close()
        onSave()
    }

    @objc private func cancelled() { close() }

    private func close() {
        timer?.invalidate()
        timer = nil
        if let parent = window.sheetParent {
            parent.endSheet(window)
        } else {
            NSApp.endSheet(window)
        }
        window.orderOut(nil)
    }
}
