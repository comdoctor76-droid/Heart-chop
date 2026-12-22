import Foundation

/// 코드 글자가 아래에서 위로 솟구치고, 가운데에서 진짜 코드로 풀린다.
final class RainScene: Scene {
    private struct Layer {
        let size: Double, column: Double, alpha: Double, speed: Double, seed: Double, skip: Double
    }

    private static let layers = [
        Layer(size: 12, column: 13, alpha: 0.42, speed: 95, seed: 1, skip: 0),
        Layer(size: 18, column: 19, alpha: 0.8, speed: 170, seed: 2, skip: 0),
        Layer(size: 27, column: 36, alpha: 1, speed: 290, seed: 3, skip: 0.55),
    ]
    private static let period = 13.0

    private let box = WorkBox()
    private var t = 6.0
    private var cycle = -1
    private var pool: [Character] = [" "]
    private var block: [Line] = []

    func advance(_ dt: Double) {
        t += dt
        let now = Int(t / Self.period)
        if now != cycle {
            cycle = now
            let work = box.next()
            if pool.count < 100 {
                pool = Array(work.files.flatMap(\.lines).map { $0.split(separator: " ").joined(separator: " ") }
                    .filter { !$0.isEmpty }.joined(separator: "  "))
            }
            let file = work.files[now % work.files.count].lines.filter { !$0.allSatisfy { $0 == " " } }
            let start = Int(Motion.hash(Double(now)) * Double(max(1, file.count - 13)))
            block = file[start..<min(file.count, start + 14)].map(Highlighter.highlight)
        }
    }

    private func letter(_ n: Double) -> Character { pool[Int(Motion.hash(n) * Double(pool.count)) % pool.count] }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height
        c.rect(0, 0, W, H, Ink(0x000604))
        for layer in Self.layers { drop(layer, c, W, H) }
        decode(c, W, H)

        c.rect(0, H - 104, 350, 104, Ink(0x000805, 0.85))
        let ink = Ink(0x7DF2AC)
        c.text("CPU  " + Meters.blocks(m.cpu, 16) + " " + m.cpuText, 24, H - 74, 14, ink)
        c.text("MEM  " + Meters.blocks(m.memory, 16) + " " + m.memoryText, 24, H - 50, 14, ink)
        c.text("NET  " + m.netText, 24, H - 26, 14, ink)
    }

    private func drop(_ l: Layer, _ c: Canvas, _ W: Double, _ H: Double) {
        let lh = l.size * 1.12, levels = 10
        // 색과 밝기가 같은 글자끼리 모아 한 번에 그린다.
        var heads: [Glyph] = []
        var necks: [Glyph] = []
        var tails = [[Glyph]](repeating: [], count: levels + 1)
        for column in 0...Int(W / l.column) {
            let k = Double(column), r = Motion.hash(k * 3.7 + l.seed * 51)
            if r < l.skip { continue }
            let length = Int(16 + r * 26), span = H + Double(length) * lh + 60
            let travel = t * l.speed * (0.6 + 0.8 * Motion.hash(k + l.seed * 17)) + Motion.hash(k * 9.1 + l.seed) * span
            let round = (travel / span).rounded(.down)
            let head = H + 100 - (travel - round * span)
            let base = Int(Motion.hash(k * 5 + l.seed * 31 + round) * Double(pool.count))
            for i in 0..<length {
                let y = head + Double(i) * lh
                if y < -10 { continue }
                if y > H + 20 { break }
                var ch = pool[(base + i) % pool.count]
                if Motion.hash(Double(i) * 13 + k + (t * 6 + k).rounded(.down) * 0.37) > 0.965 { ch = letter(Double(i) + t.rounded(.down)) }
                if ch == " " { continue }
                let glyph = Glyph(character: ch, x: k * l.column, y: y)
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

    private func decode(_ c: Canvas, _ W: Double, _ H: Double) {
        let P = Self.period, u = t - Double(cycle) * P, visible = Motion.clamp(u / 1.2) * Motion.clamp((P - u) / 1.5)
        c.radial(W / 2, H / 2, 560, 380, [Stop(at: 0, ink: Ink(0x000805, 0.93 * visible)),
                                          Stop(at: 0.66, ink: Ink(0x000805, 0.84 * visible)),
                                          Stop(at: 1, ink: Ink(0x000805, 0))])
        let size = 19.0, lh = 31.0, cw = c.cell(size)
        let widest = block.map { $0.reduce(0) { $0 + $1.text.count } }.max() ?? 0
        let left = W / 2 - Double(widest) * cw / 2, top = H / 2 - lh * Double(block.count) / 2 + 24
        for (j, line) in block.enumerated() {
            var column = 0
            for span in line {
                var solved: [Glyph] = [], flash: [Glyph] = [], noise: [Glyph] = []
                for ch in span.text {
                    let k = Double(column), row = Double(j)
                    column += 1
                    let lock = 0.8 + row * 0.28 + Motion.hash(k * 7 + row * 31 + Double(cycle)) * 1.8
                    let gone = P - 1.6 + Motion.hash(k + row * 9) * 1.2
                    guard ch != " ", u > lock - 1.3, u < gone else { continue }
                    let x = left + k * cw, y = top + row * lh
                    if u <= lock {
                        noise.append(Glyph(character: letter(k + row * 77 + (t * 18).rounded(.down)), x: x, y: y))
                    } else if u - lock < 0.18 {
                        flash.append(Glyph(character: ch, x: x, y: y))
                    } else {
                        solved.append(Glyph(character: ch, x: x, y: y))
                    }
                }
                c.glyphs(noise.filter { $0.character != " " }, size: size, Ink(0x3CBE73, 0.55), bold: true)
                c.glyphs(solved, size: size, Self.ink(span.style), bold: true)
                c.glyphs(flash, size: size, Ink(0xFFFFFF), bold: true)
            }
        }
    }

    private static func ink(_ s: Style) -> Ink {
        switch s {
        case .keyword: return Ink(0xF2FFF7)
        case .string: return Ink(0xF6E27A)
        case .number: return Ink(0x7FF0E0)
        case .type: return Ink(0xA8FFC9)
        case .comment: return Ink(0x4FA377)
        default: return Ink(0x5DF09B)
        }
    }
}
