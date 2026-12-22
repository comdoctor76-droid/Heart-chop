import Foundation

/// 파일이 하나 생길 때마다 건물이 올라간다. 창문 한 줄이 코드 한 줄.
final class CityScene: Scene {
    private struct Building {
        let a: Double, b: Double, height: Double, seed: Double
        var order = 0
    }

    private static let grid = 10
    private static let pace = 0.27
    private static let period = 34.0

    /// 모든 주제의 파일 이름과 줄 수.
    private static let library: [(path: String, lines: Int)] = {
        var seen: Set<String> = []
        return Domain.all.flatMap { d in Stack.all.flatMap { Work(d, $0).files } }
            .filter { seen.insert($0.path).inserted }.map { ($0.path, $0.lines.count) }
    }()

    private var t = 0.0
    private var cycle = -1
    private var buildings: [Building] = []
    private var names: [(path: String, lines: Int)] = []
    private var totals: [Int] = [0]

    init() { rebuild(0) }

    func advance(_ dt: Double) {
        t += dt
        let now = Int(t / Self.period)
        if now != cycle { rebuild(now) }
    }

    private func rebuild(_ n: Int) {
        cycle = n
        var list: [Building] = []
        for a in 0..<Self.grid {
            for b in 0..<Self.grid where a != 3 && b != 6 {
                let x = Double(a), y = Double(b), s = Double(n) * 7.7
                let r = Motion.hash(x * 13 + y * 71 + s)
                if r < 0.06 { continue }
                let d = hypot(x - 4.5, y - 4.5)
                list.append(Building(a: x, b: y, height: 36 + (1 - d / 7) * 190 * (0.35 + Motion.hash(x * 5 + y * 3 + s)) + r * 40,
                                     seed: Motion.hash(x * 91 + y * 17 + s)))
            }
        }
        for (order, index) in list.indices.sorted(by: { list[$0].seed < list[$1].seed }).enumerated() { list[index].order = order }
        // 뒤쪽 건물부터 그려야 앞 건물이 가린다.
        buildings = list.sorted { $0.a + $0.b < $1.a + $1.b }
        names = Array(Self.library.shuffled().prefix(list.count))
        totals = names.reduce(into: [0]) { $0.append($0.last! + $1.lines) }
    }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, u = t - Double(cycle) * Self.period
        c.still("city") {
            c.vertical(0, 0, W, H, [Stop(at: 0, ink: Ink(0x0B0A24)), Stop(at: 0.55, ink: Ink(0x3A1E5C)),
                                    Stop(at: 0.8, ink: Ink(0x8A3568)), Stop(at: 1, ink: Ink(0x2A1440))])
        }
        for i in 0..<120 {
            let k = Double(i)
            c.rect(Motion.hash(k) * W, Motion.hash(k + 500) * H * 0.5, 1.6, 1.6,
                   Ink(0xFFFFFF, 0.15 + 0.5 * Motion.hash(k + 3) * (0.6 + 0.4 * sin(clock * 1.5 + k))))
        }

        let ox = W / 2 + Motion.clamp((W - 1260) / 2, 0, 90), oy = 300.0, G = Double(Self.grid)
        func iso(_ a: Double, _ b: Double, _ z: Double = 0) -> Point { Point(ox + (a - b) * 58, oy + (a + b) * 29 - z) }

        c.poly([iso(-0.5, -0.5), iso(G, -0.5), iso(G, G), iso(-0.5, G)], Ink(0x150D2C))
        c.poly([iso(-0.5, G), iso(G, G), iso(G, G, -14), iso(-0.5, G, -14)], Ink(0x0D081D))
        c.poly([iso(G, -0.5), iso(G, G), iso(G, G, -14), iso(G, -0.5, -14)], Ink(0x0A0617))

        // 도로 위를 달리는 데이터
        for i in 0..<26 {
            let k = Double(i), lane = 0.3 + 0.3 * Motion.hash(k + 9)
            let f = (t * (0.05 + 0.05 * Motion.hash(k)) + Motion.hash(k * 3)).truncatingRemainder(dividingBy: 1) * G
            let back = max(0, f - 0.35)
            c.path(i % 2 == 1 ? [iso(3 + lane, back), iso(3 + lane, f)] : [iso(back, 6 + lane), iso(f, 6 + lane)],
                   Ink(i % 3 == 0 ? 0x6FE3FF : 0xFFB45E), 2.5)
        }

        for b in buildings { building(b, u, c, iso) }

        let built = Int(Motion.clamp(((u - 0.5) / Self.pace).rounded(.down) + 1, 0, Double(buildings.count)))
        if built > 0, u < Self.period - 2, let b = buildings.first(where: { $0.order == built - 1 }) {
            let rise = Motion.ease((u - 0.5 - Double(b.order) * Self.pace) / 1.8)
            let p = iso(b.a + 0.5, b.b + 0.5, b.height * rise), label = "+ " + names[built - 1].path
            let w = Double(label.count) * c.cell(15) + 20
            c.rect(p.x - 0.75, p.y - 46, 1.5, 46, Ink(0xFFE3B0))
            c.rect(p.x - w / 2, p.y - 74, w, 28, Ink(0xFFE3B0))
            c.text(label, p.x - w / 2 + 10, p.y - 55, 15, Ink(0x2A1440), bold: true)
        }

        let white = Ink(0xFFFFFF), soft = Ink(0xD9B4E6)
        c.text("CODE CITY", 48, 84, 34, white, bold: true)
        c.text("\(built) files   \(totals[built]) lines   " + (built < buildings.count ? "under construction" : "all systems running"),
               48, 114, 15, Ink(0xE4C6EE))
        for (label, y) in [("CPU", 128.0), ("MEM", 100), ("NET", 72), ("CORE", 44)] { c.text(label, 48, H - y, 14, soft) }
        for (v, y) in [(m.cpu, 128.0), (m.memory, 100)] {
            c.rect(100, H - y - 11, 160, 12, Ink(0xFFFFFF, 0.13))
            c.rect(100, H - y - 11, 160 * Motion.clamp(v), 12, Ink(0xFFC66B))
        }
        c.text(m.cpuText, 274, H - 128, 14, white)
        c.text(m.memoryText, 274, H - 100, 14, white)
        c.text(m.netText, 100, H - 72, 14, white)
        for (i, v) in m.cores.prefix(24).enumerated() {
            let h = 2 + 16 * Motion.clamp(v)
            c.rect(100 + Double(i) * 14, H - 42 - h, 10, h, Ink(0x7FE6FF))
        }
    }

    private func building(_ b: Building, _ u: Double, _ c: Canvas, _ iso: (Double, Double, Double) -> Point) {
        let start = 0.5 + Double(b.order) * Self.pace
        let k = Motion.ease((u - start) / 1.8) * Motion.ease((Self.period - u - b.seed * 0.8) / 1.2)
        guard k > 0 else { return }
        let h = b.height * k, a0 = b.a + 0.09, b0 = b.b + 0.09, a1 = b.a + 0.91, b1 = b.b + 0.91
        let fresh = Motion.clamp(1 - (u - start - 1.2) / 2.5)
        c.poly([iso(a0, b1, 0), iso(a1, b1, 0), iso(a1, b1, h), iso(a0, b1, h)], Ink(0x33205C))
        c.poly([iso(a1, b0, 0), iso(a1, b1, 0), iso(a1, b1, h), iso(a1, b0, h)], Ink(0x1F1340))
        let roof = [iso(a0, b0, h), iso(a1, b0, h), iso(a1, b1, h), iso(a0, b1, h)]
        c.poly(roof, Ink(0x5A3E8C))
        if fresh > 0 { c.poly(roof, Ink(0xFFC06E, fresh)) }

        var row = 0.0
        for z in stride(from: 9.0, to: h - 6, by: 9) {
            for side in 0..<2 {
                let s = Double(side), o = Double(b.order)
                let w = (0.25 + 0.6 * Motion.hash(row * 7 + o * 3 + s * 41)) * 0.62
                guard Motion.hash(row + o * 11 + s * 5 + (t * 0.25 + b.seed * 9).rounded(.down) * 0.13) > 0.3 else { continue }
                let ink = Ink(Motion.hash(row * 3 + o + s) > 0.8 ? 0x7FE6FF : 0xFFC66B, side == 0 ? 0.9 : 0.55)
                c.path(side == 0 ? [iso(a0 + 0.1, b1, z), iso(a0 + 0.1 + w, b1, z)] : [iso(a1, b0 + 0.1, z), iso(a1, b0 + 0.1 + w, z)], ink, 3)
            }
            row += 1
        }
    }
}
