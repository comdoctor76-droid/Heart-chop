import Foundation

/// 밝은 편집기. 보통 크기의 코드가 써지며 올라가고, 현재 시각이 함께 보인다.
final class LineScene: Scene {
    private static let dark = Ink(0x14213A), accent = Ink(0xC8321E), gray = Ink(0x5A6B7F)
    private static let size = 17.0, lineHeight = 25.0

    private let feed = CodeFeed(linesPerSecond: 3, prefill: 30)
    private var thought = ""
    private var sinceThought = 0.0

    func advance(_ dt: Double) {
        feed.advance(dt)
        sinceThought += dt
        let now = feed.source?.file.thought ?? ""
        if now != thought {
            thought = now
            sinceThought = 0
        }
    }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, lh = Self.lineHeight, size = Self.size
        c.rect(0, 0, W, H, Ink(0xDCE4EA))

        let time = Calendar.current.dateComponents([.hour, .minute], from: Date())
        c.textRight(String(format: "%02d:%02d", time.hour ?? 0, time.minute ?? 0), W - 100, 84, 44, Self.dark, bold: true)
        if let source = feed.source {
            c.text(source.file.path, 100, 62, 18, Self.dark, bold: true)
            c.text("line \(source.number) of \(source.file.lines.count)", 100, 90, 15, Self.gray)
        }
        c.rect(100, 112, W - 200, 2, Self.dark)

        let top = 130.0, height = H - top - 190
        c.clip(100, top, W - 200, height) {
            for (i, row) in feed.pane.rows.reversed().enumerated() {
                let base = top + height - 8 - lh + feed.offset * lh - Double(i) * lh
                if base < top - 4 { break }
                let fade = Motion.clamp((base - top) / (lh * 4))
                let end = c.line(row.line, 100, base, size) { Self.ink($0).faded(fade) }
                if i == 0, clock.truncatingRemainder(dividingBy: 1) < 0.62 { c.rect(end + 2, base - 14, 3, 18, Self.accent) }
            }
        }

        c.rect(100, H - 172, W - 200, 2, Self.dark)
        c.text(String(thought.prefix(Int(sinceThought * 45))), 100, H - 134, 17, Self.dark)

        let net = Motion.clamp(log10(max(m.sample.netIn ?? 0, 1)) / 8)
        for (i, item) in [("CPU", m.cpu, m.cpuText), ("MEMORY", m.memory, m.memoryText), ("NETWORK", net, m.downText)].enumerated() {
            let x = 100 + Double(i) * 300
            c.text(item.0, x, H - 78, 16, Self.gray)
            c.text(item.2, x + 110, H - 78, 16, Self.dark)
            c.rect(x, H - 62, 240, 4, Ink(0xB5C2CD))
            c.rect(x, H - 62, 240 * Motion.clamp(item.1), 4, Self.accent)
        }
    }

    private static func ink(_ s: Style) -> Ink {
        switch s {
        case .keyword: return accent
        case .string, .number: return Ink(0x1C6FB8)
        case .comment: return Ink(0x6B7C8F)
        case .dim: return Ink(0x8595A8)
        default: return dark
        }
    }
}
