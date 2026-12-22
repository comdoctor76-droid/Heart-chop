import Foundation

/// 원안. 왼쪽 위는 생각, 왼쪽 아래는 시스템, 오른쪽은 코드 작업.
final class ClassicScene: Scene {
    private let director = Director()
    private let size = 14.0
    private let lh = 20.0
    private let back = 0x010503

    func advance(_ dt: Double) { director.advance(dt) }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, cw = c.cell(size)
        let pad = cw * 2, split = (W * 0.38).rounded(), header = lh * 2, system = lh * 11
        let leftWidth = split - pad * 2, workX = split + pad, workWidth = W - split - pad * 2
        director.leftColumns = max(12, Int(leftWidth / cw))

        c.rect(0, 0, W, H, Ink(back))
        pane(director.left, c, pad, header + lh * 0.5, leftWidth, H - header - system - lh, director.isThinking, clock)
        pane(director.right, c, workX, header + lh * 0.6, workWidth, H - header - lh * 1.2, true, clock)
        c.rect(split, 0, 1, H, Ink(0x23723D, 0.45))
        c.rect(0, H - system, split, 1, Ink(0x23723D, 0.45))

        let top = lh * 1.4
        c.clip(pad, 0, leftWidth, header) {
            c.line([Span(text: "THINKING", style: .bright), Span(text: "  " + director.projectTitle, style: .dim)], pad, top, size, Self.ink)
        }
        let meterX = W - pad - cw * 25
        c.clip(workX, 0, meterX - workX - cw, header) {
            c.line([Span(text: "BUILD  ", style: .bright), Span(text: director.activity, style: .dim)], workX, top, size, Self.ink)
        }
        let done = Int(director.progress * 20)
        c.line([Span(text: String(repeating: "█", count: done), style: .good),
                Span(text: String(repeating: "░", count: 20 - done), style: .dim),
                Span(text: String(format: " %3d%%", Int(director.progress * 100)), style: .bright)], meterX, top, size, Self.ink)

        var y = H - system + lh * 1.5
        c.text("SYSTEM", pad, y, size, Self.ink(.bright))
        for line in m.report.lines(m.sample, columns: Int(leftWidth / cw)) {
            y += lh
            c.line(line, pad, y, size, Self.ink)
        }
    }

    private func pane(_ p: Pane, _ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ cursor: Bool, _ clock: Double) {
        c.clip(x, y, w, h) {
            for (i, row) in p.rows.reversed().enumerated() {
                let base = y + h - lh * 0.4 + p.lag * lh - Double(i) * lh
                if base < y { break }
                let end = c.line(row.line, x, base, size, Self.ink)
                if i == 0, cursor, clock.truncatingRemainder(dividingBy: 0.9) < 0.55 {
                    c.rect(end + 1, base - lh * 0.68, c.cell(size), lh * 0.86, Self.ink(.bright))
                }
            }
            // 위로 갈수록 어둠 속으로 사라진다.
            c.vertical(x, y, w, h * 0.35, [Stop(at: 0, ink: Ink(back)), Stop(at: 1, ink: Ink(back, 0))])
        }
    }

    static func ink(_ style: Style) -> Ink {
        switch style {
        case .plain: return Ink(0x3FD96B)
        case .keyword: return Ink(0xB6FFC4)
        case .string: return Ink(0xC8E66A)
        case .comment: return Ink(0x2A8A4A)
        case .number: return Ink(0x5CE0C8)
        case .type: return Ink(0x7DF29A)
        case .heading: return Ink(0xE8FFEE)
        case .dim: return Ink(0x23723D)
        case .good: return Ink(0x2BFF6A)
        case .bad: return Ink(0xFF6B5E)
        case .bright: return Ink(0xD8FFE2)
        }
    }
}
