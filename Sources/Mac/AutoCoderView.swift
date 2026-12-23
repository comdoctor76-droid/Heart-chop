import AppKit
import ScreenSaver

@objc(AutoCoderView)
final class AutoCoderView: ScreenSaverView {
    private let canvas = MacCanvas()
    private let monitor = SystemMonitor()
    private var meters = Meters()

    private(set) var settings = Settings()
    /// 옵션 창의 작은 미리보기는 저장된 값 대신 창에서 고르는 값을 따른다.
    private var followsStore = true
    private var kind = SceneKind.classic
    private var scene: Scene = ClassicScene()
    /// 다음에 켜질 때 무작위 화면을 새로 고른다.
    private var needsPick = false

    private var lastFrame: TimeInterval?
    private var sinceSample = 0.0
    private var clock = 0.0
    private var asleep = false
    private lazy var options = OptionsPanel()

    // MARK: 생성

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    private func setUp() {
        animationTimeInterval = 1.0 / 30
        apply(SettingsStore.load())
        meters.receive(monitor.sample())

        // macOS 14 이후에는 화면보호기가 끝나도 stopAnimation 이 오지 않고
        // 프로세스가 남는 경우가 있다. 뒤에서 CPU 를 쓰지 않도록 직접 쉰다.
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(sleepNow), name: .init("com.apple.screensaver.willstop"), object: nil)
        center.addObserver(self, selector: #selector(wakeUp), name: .init("com.apple.screensaver.didstart"), object: nil)
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    @objc private func sleepNow() {
        asleep = !isPreview
        needsPick = asleep
    }
    @objc private func wakeUp() { asleep = false }

    override func startAnimation() {
        asleep = false
        lastFrame = nil
        reload()
        super.startAnimation()
    }

    override func stopAnimation() {
        needsPick = true
        super.stopAnimation()
    }

    override var isOpaque: Bool { true }

    // MARK: 설정

    override var hasConfigureSheet: Bool { true }

    override var configureSheet: NSWindow? {
        options.open(with: SettingsStore.load()) { [weak self] in self?.reload() }
        return options.window
    }

    private func reload() {
        guard followsStore else { return }
        let stored = SettingsStore.load()
        if stored != settings { apply(stored) }
    }

    /// 저장소 대신 이 값을 쓴다.
    func show(_ settings: Settings) {
        followsStore = false
        if settings != self.settings { apply(settings) }
    }

    private func apply(_ new: Settings) {
        let changed = new.scene != settings.scene
        settings = new
        // 속도만 바뀌었을 때는 지금 화면을 그대로 둔다.
        if changed { choose() }
        needsDisplay = true
    }

    private func choose() {
        needsPick = false
        guard settings.scene == nil else { return switchScene(to: settings.pick(avoiding: nil)) }
        let next = settings.pick(avoiding: SettingsStore.lastRandom())
        SettingsStore.saveLastRandom(next)
        switchScene(to: next)
    }

    private func switchScene(to next: SceneKind) {
        guard next != kind else { return }
        kind = next
        scene = next.make()
        canvas.forgetStills()
    }

    // MARK: 진행

    override func animateOneFrame() {
        guard !asleep else { return }
        let now = ProcessInfo.processInfo.systemUptime
        // 잠자기 등으로 오래 멈췄다면 한꺼번에 건너뛰지 않는다.
        advance(min(now - (lastFrame ?? now), 0.1))
        lastFrame = now
        needsDisplay = true
    }

    func advance(_ dt: Double) {
        if needsPick { choose() }
        clock += dt
        // 속도는 화면의 움직임에만 적용하고, 시스템 정보는 실제 시간을 따른다.
        scene.advance(dt * settings.speed)
        meters.settle(dt)
        sinceSample += dt
        if sinceSample >= 1 {
            sinceSample = 0
            meters.receive(monitor.sample())
            // 다른 프로세스(시스템 설정)에서 바꾼 값도 따라간다.
            reload()
        }
    }

    override func draw(_ rect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        canvas.render(in: context, size: bounds.size) { scene.draw($0, meters, clock: clock) }
    }
}
