import Foundation

/// 밝은 배경에 큰 글씨로 한 줄씩. 현재 시각이 함께 보인다.
final class LineScene: Scene {
    private struct Entry {
        let line: Line, file: Work.File, number: Int
    }

    private static let period = 3.6
    private static let dark = Ink(0x14213A), accent = Ink(0xC8321E), gray = Ink(0x5A6B7F)

    private let box = WorkBox()
    private var queue: [Entry] = []
    private var shown: [Entry] = []     // 맨 뒤가 지금 쓰는 줄
    private var u = 0.0
    private var sinceThought = 0.0
    private var written = 0

    init() { step() }

    func advance(_ dt: Double) {
        u += dt
        sinceThought += dt
        while u >= Self.period {
            u -= Self.period
            step()
        }
    }

    private func step() {
        if queue.isEmpty {
            for file in box.next().files {
                for (i, raw) in file.lines.enumerated() {
                    let s = String(raw.drop { $0 == " " })
                    // 크게 써서 읽을 만한 길이의 줄만 고른다.
                    if (15...35).contains(s.count) { queue.append(Entry(line: Highlighter.highlight(s), file: file, number: i + 1)) }
                }
            }
        }
        let next = queue.removeFirst()
        if next.file.path != shown.last?.file.path { sinceThought = 0 }
        shown.append(next)
        written += 1
        if shown.count > 5 { shown.removeFirst() }
    }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, size = min(58, (W - 200) / (36 * 0.602)), lh = 104.0
        c.rect(0, 0, W, H, Ink(0xDCE4EA))
        let move = Motion.ease(u / 0.7)
        for (j, entry) in shown.reversed().enumerated() {
            let age = Double(j) - 1 + move, y = 560 - age * lh
            let alpha = j == 0 ? 1 : max(0, 0.375 - 0.125 * age + (j == 1 ? 0.6 * (1 - move) : 0))
            guard alpha > 0 else { continue }
            let line = j == 0 ? Text.prefix(entry.line, Int(Motion.clamp((u - 0.35) / 1.9) * 40)) : entry.line
            let end = c.line(line, 100, y, size, bold: true) { Self.ink($0).faded(alpha) }
            if j == 0, clock.truncatingRemainder(dividingBy: 1) < 0.62 { c.rect(end + 6, y - size * 0.78, 8, size * 0.98, Self.accent) }
        }

        let time = Calendar.current.dateComponents([.hour, .minute], from: Date())
        c.text(String(format: "%02d:%02d", time.hour ?? 0, time.minute ?? 0), 94, 150, 110, Self.dark, bold: true)
        guard let now = shown.last else { return }
        c.textRight(now.file.path, W - 100, 96, 18, Self.dark)
        c.textRight("line \(now.number) of \(now.file.lines.count)", W - 100, 126, 18, Self.gray)
        c.rect(100, H - 172, W - 200, 2, Self.dark)
        c.text(String(now.file.thought.prefix(Int(sinceThought * 45))), 100, H - 130, 18, Self.dark)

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
        default: return dark
        }
    }
}
