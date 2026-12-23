import Foundation

/// 코드가 화면 전체 높이로 올라가고, 그 둘레와 뒤로 글자 비가 솟구친다.
final class RainScene: Scene {
    private struct Layer {
        let size: Double, column: Double, alpha: Double, speed: Double, seed: Double, skip: Double
        /// 코드 뒤에서도 그릴지. 작고 흐린 글자는 가려지면 보이지 않으므로 생략한다.
        let behindCode: Bool
    }

    private static let layers = [
        Layer(size: 12, column: 13, alpha: 0.42, speed: 95, seed: 1, skip: 0, behindCode: false),
        Layer(size: 18, column: 19, alpha: 0.8, speed: 170, seed: 2, skip: 0, behindCode: true),
        Layer(size: 27, column: 36, alpha: 1, speed: 290, seed: 3, skip: 0.55, behindCode: true),
    ]
    /// 코드가 써지는 속도(초당 글자 수).
    private static let rate = 170.0
    private static let size = 18.0, lineHeight = 26.0

    private let box = WorkBox()
    private let code = Pane()
    private var waiting: [Line] = []
    private var current: Line = []
    private var typed = 0.0
    private var t = 6.0
    private var pool: [Character] = [" "]

    init() {
        // 처음부터 화면이 차 있도록 먼저 채운다.
        for _ in 0..<34 {
            code.append(next())
        }
        code.settle(10)
        current = next()
        code.append([])
    }

    private func next() -> Line {
        if waiting.isEmpty {
            let work = box.next()
            if pool.count < 100 {
                pool = Array(work.files.flatMap(\.lines).map { $0.split(separator: " ").joined(separator: " ") }
                    .filter { !$0.isEmpty }.joined(separator: "  "))
            }
            for file in work.files {
                waiting.append([])
                waiting.append([Span(text: "━━ " + file.path + " " + String(repeating: "━", count: 24), style: .heading)])
                for (i, raw) in file.lines.enumerated() {
                    let number = String(i + 1)
                    let gutter = String(repeating: " ", count: max(0, 4 - number.count)) + number + "  "
                    waiting.append([Span(text: gutter, style: .dim)] + Highlighter.highlight(raw))
                }
            }
        }
        return waiting.removeFirst()
    }

    func advance(_ dt: Double) {
        t += dt
        typed += dt * Self.rate
        while true {
            // 빈 줄도 잠깐은 머문다.
            let cost = Double(max(8, current.reduce(0) { $0 + $1.text.count }))
            if typed < cost { break }
            typed -= cost
            code.replaceLast(current)
            current = next()
            code.append([])
        }
        code.replaceLast(Text.prefix(current, Int(typed)))
        code.settle(dt)
    }

    private func letter(_ n: Double) -> Character { pool[Int(Motion.hash(n) * Double(pool.count)) % pool.count] }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height
        let x = (W * 0.17).rounded(), top = 70.0, width = W - x * 2, height = H - top - 90
        c.rect(0, 0, W, H, Ink(0x000604))
        for layer in Self.layers { drop(layer, c, W, H, x, x + width, top, top + height) }
        veil(c, x, top, width, height)
        scroll(c, x + 34, top + 20, width - 60, height - 40, clock)

        c.rect(0, H - 82, 350, 82, Ink(0x000805, 0.85))
        let ink = Ink(0x7DF2AC)
        c.text("CPU  " + Meters.blocks(m.cpu, 16) + " " + m.cpuText, 24, H - 58, 14, ink)
        c.text("MEM  " + Meters.blocks(m.memory, 16) + " " + m.memoryText, 24, H - 37, 14, ink)
        c.text("NET  " + m.netText, 24, H - 16, 14, ink)
    }

    /// 코드 뒤를 반투명하게 눌러 비가 희미하게 지나가게 한다. 가장자리는 단계적으로 옅어진다.
    private func veil(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        let steps = 6, band = 9.0, full = 0.87
        for i in 0..<steps {
            // 겹치지 않는 테두리 띠
            let d = Double(i) * band, ink = Ink(0x000805, full * Double(i + 1) / Double(steps + 1))
            c.rect(x + d, y + d, w - d * 2, band, ink)
            c.rect(x + d, y + h - d - band, w - d * 2, band, ink)
            c.rect(x + d, y + d + band, band, h - d * 2 - band * 2, ink)
            c.rect(x + w - d - band, y + d + band, band, h - d * 2 - band * 2, ink)
        }
        let d = Double(steps) * band
        c.rect(x + d, y + d, w - d * 2, h - d * 2, Ink(0x000805, full))
    }

    private func scroll(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ clock: Double) {
        let lh = Self.lineHeight, size = Self.size
        c.clip(x, y, w, h) {
            for (i, row) in code.rows.reversed().enumerated() {
                let base = y + h - 8 + code.lag * lh - Double(i) * lh
                if base < y - 4 { break }
                // 맨 위 몇 줄은 서서히 사라진다.
                let fade = Motion.clamp((base - y) / (lh * 6))
                let end = c.line(row.line, x, base, size, bold: true) { Self.ink($0).faded(fade) }
                if i == 0, clock.truncatingRemainder(dividingBy: 0.9) < 0.55 {
                    c.rect(end + 1, base - 16, c.cell(size), 20, Ink(0xE1FFEE))
                }
            }
        }
    }

    private func drop(_ l: Layer, _ c: Canvas, _ W: Double, _ H: Double,
                      _ left: Double, _ right: Double, _ top: Double, _ bottom: Double) {
        let lh = l.size * 1.12, levels = 10
        // 색과 밝기가 같은 글자끼리 모아 한 번에 그린다.
        var heads: [Glyph] = []
        var necks: [Glyph] = []
        var tails = [[Glyph]](repeating: [], count: levels + 1)
        for column in 0...Int(W / l.column) {
            let k = Double(column), r = Motion.hash(k * 3.7 + l.seed * 51)
            if r < l.skip { continue }
            let x = k * l.column
            let covered = x > left + 50 && x < right - 50
            let length = Int(16 + r * 26), span = H + Double(length) * lh + 60
            let travel = t * l.speed * (0.6 + 0.8 * Motion.hash(k + l.seed * 17)) + Motion.hash(k * 9.1 + l.seed) * span
            let round = (travel / span).rounded(.down)
            let head = H + 100 - (travel - round * span)
            let base = Int(Motion.hash(k * 5 + l.seed * 31 + round) * Double(pool.count))
            for i in 0..<length {
                let y = head + Double(i) * lh
                if y < -10 { continue }
                if y > H + 20 { break }
                // 코드 뒤는 어차피 흐리므로 글자를 덜 그려 가볍게 한다.
                if covered, !l.behindCode || column % 2 == 1, y > top + 60, y < bottom - 60 { continue }
                var ch = pool[(base + i) % pool.count]
                if Motion.hash(Double(i) * 13 + k + (t * 6 + k).rounded(.down) * 0.37) > 0.965 { ch = letter(Double(i) + t.rounded(.down)) }
                if ch == " " { continue }
                let glyph = Glyph(character: ch, x: x, y: y)
                if i == 0 { heads.append(glyph) } else if i < 3 { necks.append(glyph) } else {
                    tails[Int(pow(1 - Double(i) / Double(length), 1.2) * Double(levels))].append(glyph)
                }
            }
        }
        let bold = l.skip > 0
        for (level, glyphs) in tails.enumerated() where level > 0 && !glyphs.isEmpty {
            c.glyphs(glyphs, size: l.size, Ink(0x14E069, l.alpha * Double(level) / Double(levels)), bold: bold)
        }
        c.glyphs(necks, size: l.size, Ink(0x82FFB9, l.alpha * 0.9), bold: bold)
        c.glyphs(heads, size: l.size, Ink(0xE1FFEE, l.alpha), bold: bold)
    }

    private static func ink(_ s: Style) -> Ink {
        switch s {
        case .keyword: return Ink(0xF2FFF7)
        case .string: return Ink(0xF6E27A)
        case .number: return Ink(0x7FF0E0)
        case .type: return Ink(0xA8FFC9)
        case .comment: return Ink(0x4FA377)
        case .heading: return Ink(0xFFFFFF)
        case .dim: return Ink(0x2F8A52)
        default: return Ink(0x5DF09B)
        }
    }
}
