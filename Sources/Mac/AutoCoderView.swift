import AppKit
import CoreText
import ScreenSaver

/// 왼쪽 위는 생각, 왼쪽 아래는 시스템 정보, 오른쪽은 코드 작업.
@objc(AutoCoderView)
final class AutoCoderView: ScreenSaverView {
    private let director = Director()
    private let monitor = SystemMonitor()
    private var sample = SystemSample()
    private var report = SystemReport()

    private var lastFrame: TimeInterval?
    private var sinceSample = 0.0
    private var blink = 0.0
    private var asleep = false

    private var font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
    private var cell = CGSize(width: 8, height: 18)
    private var cache: [ObjectIdentifier: [Int: CTLine]] = [:]

    private static let background = NSColor(srgbRed: 0.004, green: 0.02, blue: 0.012, alpha: 1)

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
        updateMetrics()
        sample = monitor.sample()

        // macOS 14 이후에는 화면보호기가 끝나도 stopAnimation 이 오지 않고
        // 프로세스가 남는 경우가 있다. 뒤에서 CPU 를 쓰지 않도록 직접 쉰다.
        let center = DistributedNotificationCenter.default()
        center.addObserver(self, selector: #selector(sleepNow), name: .init("com.apple.screensaver.willstop"), object: nil)
        center.addObserver(self, selector: #selector(wakeUp), name: .init("com.apple.screensaver.didstart"), object: nil)
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    @objc private func sleepNow() { asleep = !isPreview }
    @objc private func wakeUp() { asleep = false }

    override func startAnimation() {
        asleep = false
        lastFrame = nil
        super.startAnimation()
    }

    override var isOpaque: Bool { true }
    override var hasConfigureSheet: Bool { false }
    override var configureSheet: NSWindow? { nil }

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
        director.advance(dt)
        blink += dt
        sinceSample += dt
        if sinceSample >= 1 {
            sinceSample = 0
            sample = monitor.sample()
            report.record(sample)
        }
    }

    // MARK: 배치

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateMetrics()
    }

    private func updateMetrics() {
        // 화면 크기에 비례. 시스템 설정의 작은 미리보기에서도 같은 구도가 나온다.
        let size = min(max(bounds.height / 64, 3), 30)
        font = NSFont(name: "Menlo", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
        cell = CGSize(width: ("0" as NSString).size(withAttributes: [.font: font]).width, height: (size * 1.45).rounded())
        cache.removeAll()
        director.leftColumns = max(12, Int((bounds.width * 0.38 - cell.width * 4) / cell.width))
    }

    // MARK: 그리기

    override func draw(_ rect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        Self.background.setFill()
        bounds.fill()
        context.textMatrix = .identity

        let pad = cell.width * 2
        let split = (bounds.width * 0.38).rounded()
        let header = cell.height * 2
        let systemHeight = cell.height * 11
        let full = bounds.height

        let think = NSRect(x: pad, y: systemHeight + cell.height * 0.5,
                           width: split - pad * 2, height: full - header - systemHeight - cell.height)
        let work = NSRect(x: split + pad, y: cell.height * 0.6,
                          width: bounds.width - split - pad * 2, height: full - header - cell.height * 1.2)

        drawPane(director.left, in: think, context: context, cursor: director.isThinking)
        drawPane(director.right, in: work, context: context, cursor: true)

        // 구분선
        color(.dim).withAlphaComponent(0.45).setFill()
        NSRect(x: split, y: 0, width: 1, height: full).fill()
        NSRect(x: 0, y: systemHeight, width: split, height: 1).fill()

        // 제목 줄
        let top = full - cell.height * 1.4
        drawText([Span(text: "THINKING", style: .bright),
                  Span(text: "  " + director.projectTitle, style: .dim)],
                 at: CGPoint(x: pad, y: top), width: think.width, context: context)
        let done = Int(director.progress * 20)
        let meter: Line = [Span(text: String(repeating: "█", count: done), style: .good),
                           Span(text: String(repeating: "░", count: 20 - done), style: .dim),
                           Span(text: String(format: " %3d%%", Int(director.progress * 100)), style: .bright)]
        let meterWidth = cell.width * 26
        drawText([Span(text: "BUILD  ", style: .bright), Span(text: director.activity, style: .dim)],
                 at: CGPoint(x: work.minX, y: top), width: work.width - meterWidth, context: context)
        drawText(meter, at: CGPoint(x: work.maxX - meterWidth + cell.width, y: top), width: meterWidth, context: context)

        // 시스템 정보
        var y = systemHeight - cell.height * 1.5
        drawText([Span(text: "SYSTEM", style: .bright)], at: CGPoint(x: pad, y: y), width: think.width, context: context)
        for line in report.lines(sample, columns: Int(think.width / cell.width)) {
            y -= cell.height
            drawText(line, at: CGPoint(x: pad, y: y), width: think.width, context: context)
        }
    }

    private func drawPane(_ pane: Pane, in area: NSRect, context: CGContext, cursor: Bool) {
        guard area.height > cell.height, area.width > 0 else { return }
        context.saveGState()
        context.clip(to: area)

        let key = ObjectIdentifier(pane)
        let old = cache[key] ?? [:]
        var fresh: [Int: CTLine] = [:]
        let base = area.minY + cell.height * 0.4 - CGFloat(pane.lag) * cell.height
        for (i, row) in pane.rows.reversed().enumerated() {
            let y = base + CGFloat(i) * cell.height
            if y > area.maxY { break }
            let line = old[row.id] ?? makeLine(row.line)
            fresh[row.id] = line
            context.textPosition = CGPoint(x: area.minX, y: y)
            CTLineDraw(line, context)

            if i == 0 && cursor && blink.truncatingRemainder(dividingBy: 0.9) < 0.55 {
                let x = area.minX + CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
                color(.bright).setFill()
                NSRect(x: x + 1, y: y - cell.height * 0.18, width: cell.width, height: cell.height * 0.86).fill()
            }
        }
        cache[key] = fresh

        // 위로 갈수록 어둠 속으로 사라진다.
        let fade = NSRect(x: area.minX, y: area.maxY - area.height * 0.35, width: area.width, height: area.height * 0.35)
        NSGradient(starting: Self.background.withAlphaComponent(0), ending: Self.background)?.draw(in: fade, angle: 90)
        context.restoreGState()
    }

    private func drawText(_ line: Line, at point: CGPoint, width: CGFloat, context: CGContext) {
        context.saveGState()
        context.clip(to: CGRect(x: point.x, y: point.y - cell.height * 0.4, width: max(width, 0), height: cell.height * 1.4))
        context.textPosition = point
        CTLineDraw(makeLine(line), context)
        context.restoreGState()
    }

    private func makeLine(_ line: Line) -> CTLine {
        let text = NSMutableAttributedString()
        for span in line {
            text.append(NSAttributedString(string: span.text, attributes: [.font: font, .foregroundColor: color(span.style)]))
        }
        return CTLineCreateWithAttributedString(text)
    }

    private static let palette: [Style: NSColor] = {
        func rgb(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                    blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        return [
            .plain: rgb(0x3FD96B), .keyword: rgb(0xB6FFC4), .string: rgb(0xC8E66A), .comment: rgb(0x2A8A4A),
            .number: rgb(0x5CE0C8), .type: rgb(0x7DF29A), .heading: rgb(0xE8FFEE), .dim: rgb(0x23723D),
            .good: rgb(0x2BFF6A), .bad: rgb(0xFF6B5E), .bright: rgb(0xD8FFE2),
        ]
    }()

    private func color(_ style: Style) -> NSColor { Self.palette[style] ?? .green }
}
