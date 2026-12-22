import Foundation

/// 도면 위에 프로그램 구조가 그려지고, 이어진 곳으로 데이터가 흐른다.
final class BlueprintScene: Scene {
    private static let period = 30.0
    private static let paper = 0x0A3163
    private static let pale = Ink(0x9CC8FF)
    private static let mark = Ink(0xFFD84D)
    /// 자리마다 놓을 파일. 윗줄: 입구, 처리, 모델, 테스트 / 아랫줄: 저장소, 데이터베이스
    private static let slots = [4, 3, 1, 5, 2, 0]
    private static let edges = [(0, 1), (1, 2), (1, 4), (4, 5), (3, 2)]
    private let boxW = 230.0, boxH = 150.0

    private let box = WorkBox()
    private var work: Work
    private var t = 0.0
    private var sheet = 0

    init() { work = box.next() }

    func advance(_ dt: Double) {
        t += dt
        let now = Int(t / Self.period)
        if now != sheet {
            sheet = now
            work = box.next()
        }
    }

    private func start(_ i: Int) -> Double { 0.6 + Double(i) * 2.1 }

    func draw(_ c: Canvas, _ m: Meters, clock: Double) {
        let W = c.width, H = c.height, u = t - Double(sheet) * Self.period
        let white = Ink(0xFFFFFF), soft = Ink(0xFFFFFF, 0.7)
        c.still("blueprint") {
            c.rect(0, 0, W, H, Ink(Self.paper))
            for i in stride(from: 0.0, through: W, by: 20) {
                c.rect(i, 0, 1, H, Ink(0xFFFFFF, i.truncatingRemainder(dividingBy: 100) == 0 ? 0.11 : 0.045))
            }
            for i in stride(from: 0.0, through: H, by: 20) {
                c.rect(0, i, W, 1, Ink(0xFFFFFF, i.truncatingRemainder(dividingBy: 100) == 0 ? 0.11 : 0.045))
            }
            c.frame(28, 28, W - 56, H - 56, soft, 2)
        }

        let gap = min(110, (W - 116 - boxW * 4) / 3), left = (W - boxW * 4 - gap * 3) / 2
        let spots = [0, 1, 2, 3, 1, 2].enumerated().map { i, column in
            Point(left + Double(column) * (boxW + gap), i < 4 ? 190 : 460)
        }
        let files = Self.slots.map { work.files[$0] }

        c.opacity = Motion.clamp((Self.period - u) / 1.2)
        c.text(work.title.uppercased(), left, 98, 26, white, bold: true)
        let notes = [work.reason] + files.map(\.thought)
        let each = Self.period / Double(notes.count), n = min(Int(u / each), notes.count - 1)
        c.text(String(notes[n].prefix(Int((u - Double(n) * each) * 60))), left, 128, 14, Ink(0xB9D6F7))

        for (i, edge) in Self.edges.enumerated() {
            let began = max(start(edge.0), start(edge.1)) + 1.3
            guard u > began else { continue }
            let a = spots[edge.0], b = spots[edge.1]
            let from: Point, to: Point
            if a.y == b.y {
                from = Point(a.x < b.x ? a.x + boxW : a.x, a.y + boxH / 2)
                to = Point(a.x < b.x ? b.x : b.x + boxW, a.y + boxH / 2)
            } else {
                from = Point(a.x + boxW / 2, a.y + boxH)
                to = Point(a.x + boxW / 2, b.y)
            }
            let p = Motion.clamp((u - began) / 0.7)
            func along(_ f: Double) -> Point { Point(from.x + (to.x - from.x) * f, from.y + (to.y - from.y) * f) }
            c.path([from, along(p)], Self.pale, 2, dash: [7, 5])
            if p < 1 {
                let tip = along(p)
                c.rect(tip.x - 4, tip.y - 4, 8, 8, Self.mark)
                continue
            }
            let dx = (to.x - from.x).sign(), dy = (to.y - from.y).sign()
            c.poly([to, Point(to.x - dx * 11 - dy * 6, to.y - dy * 11 - dx * 6),
                    Point(to.x - dx * 11 + dy * 6, to.y - dy * 11 + dx * 6)], Self.pale)
            for k in 0..<2 {
                let q = along((t * 0.7 + Double(k) * 0.5 + Double(i) * 0.17).truncatingRemainder(dividingBy: 1))
                c.rect(q.x - 4, q.y - 4, 8, 8, Self.mark)
            }
        }

        for (i, file) in files.enumerated() where u > start(i) { node(c, file, spots[i], u - start(i), i) }
        c.opacity = 1

        // 표제란
        panel(c, 28, 390)
        c.text("SYSTEM", 50, H - 138, 14, white)
        for (label, y) in [("CPU", H - 110), ("MEM", H - 84), ("NET", H - 58)] { c.text(label, 50, y, 14, Self.pale) }
        hatch(c, m.cpu, H - 110)
        hatch(c, m.memory, H - 84)
        c.text(m.cpuText, 296, H - 110, 14, white)
        c.text(m.memoryText, 296, H - 84, 14, white)
        c.text(m.netText, 100, H - 58, 14, white)

        panel(c, W - 388, 360)
        let done = Motion.clamp(u / 13)
        c.text("DRAWN BY   AUTOCODER", W - 366, H - 138, 14, white)
        c.text("SHEET      \(sheet + 1)", W - 366, H - 112, 14, white)
        c.text("STATUS     " + (done < 1 ? "IN PROGRESS" : "RUNNING"), W - 366, H - 86, 14, done < 1 ? Self.mark : Ink(0x8CF5B0))
        c.text("COMPLETE   \(Int(done * 100)) %", W - 366, H - 60, 14, white)
    }

    private func node(_ c: Canvas, _ file: Work.File, _ p: Point, _ q: Double, _ i: Int) {
        let white = Ink(0xFFFFFF), x = p.x, y = p.y
        c.rect(x, y, boxW, boxH, Ink(Self.paper, Motion.clamp(q)))
        // 펜이 테두리를 따라 돈다.
        let corners = [p, Point(x + boxW, y), Point(x + boxW, y + boxH), Point(x, y + boxH), p]
        var left = (boxW + boxH) * 2 * Motion.clamp(q / 1.1), points = [p]
        for k in 1..<corners.count where left > 0 {
            let a = corners[k - 1], b = corners[k], d = abs(b.x - a.x) + abs(b.y - a.y), f = min(1, left / d)
            points.append(Point(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f))
            left -= d
        }
        c.path(points, white, 2.5)
        if q < 1.1, let pen = points.last {
            c.rect(pen.x, 0, 1, c.height, Self.mark)
            c.rect(0, pen.y, c.width, 1, Self.mark)
        }

        guard q > 0.5 else { return }
        c.clip(x + 2, y + 2, boxW - 6, boxH - 4) {
            c.text(String(file.role.prefix(Int((q - 0.5) * 22))), x + 14, y + 30, 17, white, bold: true)
            c.text(String(file.path.prefix(max(0, Int((q - 0.8) * 30)))), x + 14, y + 50, 12, Self.pale)
            c.rect(x, y + 62, boxW * Motion.clamp((q - 0.6) * 2), 1, Ink(0xFFFFFF, 0.6))
            let source = file.lines.filter { !$0.isEmpty }, offset = Int(max(0, q - 4) * 0.8)
            for k in 0..<5 {
                let line = source[(offset + k) % source.count]
                c.text(String(line.prefix(max(0, Int((q - 1 - Double(k) * 0.3) * 50)))), x + 14, y + 80 + Double(k) * 15, 10, Ink(0xCFE4FF))
            }
        }
        if q > 1.4 {
            let ink = Ink(0xFFFFFF, 0.5 * Motion.clamp(q - 1.4))
            c.rect(x, y + boxH + 16, i == 1 ? boxW / 2 - 14 : boxW, 1, ink)
            c.rect(x, y + boxH + 10, 1, 13, ink)
            c.text("\(file.lines.count) lines", x + 8, y + boxH + 32, 11, Self.pale.faded(Motion.clamp(q - 1.4)))
        }
    }

    private func panel(_ c: Canvas, _ x: Double, _ w: Double) {
        c.rect(x, c.height - 168, w, 140, Ink(Self.paper))
        c.frame(x, c.height - 168, w, 140, Ink(0xFFFFFF, 0.7), 2)
    }

    private func hatch(_ c: Canvas, _ v: Double, _ y: Double) {
        c.clip(100, y - 12, 180 * Motion.clamp(v), 14) {
            for k in stride(from: -14.0, to: 190, by: 6) {
                c.path([Point(100 + k, y + 2), Point(114 + k, y - 12)], Ink(0xFFFFFF), 1)
            }
        }
        c.frame(100, y - 12, 180, 14, Ink(0xFFFFFF), 1)
    }
}

private extension Double {
    func sign() -> Double { self > 0.001 ? 1 : self < -0.001 ? -1 : 0 }
}
