import Foundation

/// 80년대 주황색 모니터. 코드 작업 옆에서 글자로 만든 도넛이 돈다.
final class CRTScene: Scene {
    private static let columns = 46, rows = 23
    private static let ring: [(Double, Double)] = stride(from: 0.0, to: 2 * .pi, by: 0.1).map { (sin($0), cos($0)) }
    private static let tube: [(Double, Double)] = stride(from: 0.0, to: 2 * .pi, by: 0.035).map { (sin($0), cos($0)) }
    private static let shades = Array(".,-~:;=!*#$@")
    private static let amber = Ink(0xFFB000), middle = Ink(0xB87400), bright = Ink(0xFFD37A)

    private let director = Director()
    private var t = 0.0

    func advance(_ dt: Double) {
        t += dt
        director.advance(dt)
    }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, size = 17.0, cw = c.cell(size), lh = 24.0, px = 60.0, rx = W - 568
        c.rect(0, 0, W, H, Ink(0x120800))
        glow(c, "AUTOCODER SYSTEM/80   REV 4.2   640K OK", px, 70, size, Self.amber)
        c.rect(px, 88, W - 120, 1.5, Self.middle)
        c.rect(px, 92, W - 120, 1.5, Self.middle)

        // 위로 올라가는 콘솔
        let top = 120.0, bottom = H - 60, columns = Int((rx - px - 30) / cw)
        c.clip(px, top, rx - px - 30, bottom - top) {
            for (i, row) in director.right.rows.reversed().enumerated() {
                let y = bottom - 8 + director.right.lag * lh - Double(i) * lh
                if y < top - 6 { break }
                let s = String(row.line.map(\.text).joined().uppercased().prefix(columns))
                let style = row.line.last?.style
                let ink = style == .bad ? Ink(0xFF6A2A) : i < 2 ? Self.bright
                    : style == .bright || row.line.first?.style == .heading ? Self.amber : Self.middle
                if i < 2 { glow(c, s, px, y, size, ink) } else { c.text(s, px, y, size, ink) }
                if i == 0, clock.truncatingRemainder(dividingBy: 1) < 0.6 {
                    c.rect(px + Double(s.count) * cw + 1, y - 15, cw, 19, Self.bright)
                }
            }
        }

        c.text("┌─ CORE MODEL " + String(repeating: "─", count: 33) + "┐", rx - 4, 132, size, Self.middle)
        donut(c, rx + 8, size, cw)

        c.text("┌─ SYSTEM " + String(repeating: "─", count: 37) + "┐", rx - 4, 600, size, Self.middle)
        let table = [("CPU", Meters.blocks(m.cpu, 24) + " " + m.cpuText), ("MEM", Meters.blocks(m.memory, 24) + " " + m.memoryText),
                     ("CORE", SystemReport.spark(Array(m.cores.prefix(38)))), ("HIST", SystemReport.spark(Array(m.history.suffix(38)))),
                     ("NET", m.netText)]
        for (i, row) in table.enumerated() {
            c.text(row.0, rx + 8, 634 + Double(i) * 28, size, Self.middle)
            glow(c, row.1, rx + 70, 634 + Double(i) * 28, size, Self.amber)
        }
        glow(c, "BUILD " + Meters.blocks(director.progress, 30) + " \(Int(director.progress * 100)) %", rx + 8, 796, size, Self.amber)
        glow(c, director.isThinking ? "THINKING..." : "WORKING.", rx + 8, 830, size, Self.bright)

        c.still("crt") {
            for y in stride(from: 0.0, to: H, by: 3) { c.rect(0, y, W, 1, Ink(0x000000, 0.26)) }
            c.radial(W / 2, H / 2, W * 0.62, H, [Stop(at: 0, ink: Ink(0, 0)), Stop(at: 0.5, ink: Ink(0, 0)), Stop(at: 1, ink: Ink(0, 0.8))])
        }
        let beam = (clock * 140).truncatingRemainder(dividingBy: H + 300) - 150
        c.vertical(0, beam - 90, W, 180, [Stop(at: 0, ink: Ink(0xFFAA28, 0)), Stop(at: 0.5, ink: Ink(0xFFAA28, 0.055)), Stop(at: 1, ink: Ink(0xFFAA28, 0))])
    }

    private func glow(_ c: Canvas, _ s: String, _ x: Double, _ y: Double, _ size: Double, _ ink: Ink) {
        for d in [-1.6, 1.6] { c.text(s, x + d, y, size, ink.faded(0.22)) }
        c.text(s, x, y, size, ink)
    }

    private func donut(_ c: Canvas, _ x: Double, _ size: Double, _ cw: Double) {
        let W = Self.columns, H = Self.rows, a = t * 0.9, b = t * 0.45
        let ca = cos(a), sa = sin(a), cb = cos(b), sb = sin(b)
        var depth = [Double](repeating: 0, count: W * H), shade = [Int](repeating: -1, count: W * H)
        for (sj, cj) in Self.ring {
            for (si, ci) in Self.tube {
                let h = cj + 2, d = 1 / (si * h * sa + sj * ca + 5), q = si * h * ca - sj * sa
                let col = Int(Double(W) / 2 + 27 * d * (ci * h * cb - q * sb)), row = Int(Double(H) / 2 + 14.5 * d * (ci * h * sb + q * cb))
                guard (0..<W).contains(col), (0..<H).contains(row), d > depth[col + W * row] else { continue }
                depth[col + W * row] = d
                shade[col + W * row] = max(0, Int(8 * ((sj * sa - si * cj * ca) * cb - si * cj * sa - sj * ca - ci * cj * sb)))
            }
        }
        var groups: [[Glyph]] = [[], [], []]
        for (i, s) in shade.enumerated() where s >= 0 {
            groups[s > 7 ? 2 : s > 3 ? 1 : 0].append(Glyph(character: Self.shades[min(s, 11)], x: x + Double(i % W) * cw, y: 158 + Double(i / W) * 18))
        }
        for (g, ink) in zip(groups, [Self.middle, Self.amber, Ink(0xFFE0A0)]) where !g.isEmpty { c.glyphs(g, size: size, ink, bold: false) }
    }
}
