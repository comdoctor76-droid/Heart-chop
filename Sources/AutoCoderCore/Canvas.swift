import Foundation

struct Ink {
    var hex: Int
    var alpha: Double

    init(_ hex: Int, _ alpha: Double = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    func faded(_ a: Double) -> Ink { Ink(hex, alpha * a) }
}

struct Point {
    var x: Double
    var y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

struct Stop {
    var at: Double
    var ink: Ink
}

struct Glyph {
    var character: Character
    var x: Double
    var y: Double
}

/// 장면이 그림을 그리는 판. 높이는 항상 900 이고 너비는 화면 비율을 따른다.
/// 왼쪽 위가 (0, 0) 이고 글자의 y 는 기준선이다.
protocol Canvas: AnyObject {
    var width: Double { get }
    /// 이후 그리는 모든 것에 곱해지는 불투명도.
    var opacity: Double { get set }

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink)
    func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink, _ line: Double)
    func poly(_ points: [Point], _ ink: Ink)
    func path(_ points: [Point], _ ink: Ink, _ line: Double, dash: [Double])
    func glyphs(_ glyphs: [Glyph], size: Double, _ ink: Ink, bold: Bool)
    func vertical(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ stops: [Stop])
    func radial(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ stops: [Stop])
    func clip(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ body: () -> Void)
    /// 변하지 않는 그림. 한 번만 그려 두고 다시 쓴다.
    func still(_ key: String, _ body: () -> Void)
}

extension Canvas {
    var height: Double { 900 }

    static func cell(_ size: Double) -> Double { size * 0.602 }
    func cell(_ size: Double) -> Double { Self.cell(size) }

    func path(_ points: [Point], _ ink: Ink, _ line: Double) { path(points, ink, line, dash: []) }

    func text(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ ink: Ink, bold: Bool = false) {
        let w = cell(size)
        var out: [Glyph] = []
        for (i, c) in s.enumerated() where c != " " {
            out.append(Glyph(character: c, x: x + Double(i) * w, y: y))
        }
        if !out.isEmpty { glyphs(out, size: size, ink, bold: bold) }
    }

    func textRight(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ ink: Ink, bold: Bool = false) {
        text(s, x - Double(s.count) * cell(size), y, size, ink, bold: bold)
    }

    /// 색이 섞인 한 줄. 끝난 자리의 x 를 돌려준다.
    @discardableResult
    func line(_ line: Line, _ x: Double, _ y: Double, _ size: Double, bold: Bool = false, _ ink: (Style) -> Ink) -> Double {
        var at = x
        for span in line {
            text(span.text, at, y, size, ink(span.style), bold: bold)
            at += Double(span.text.count) * cell(size)
        }
        return at
    }
}

enum Motion {
    static func clamp(_ v: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, v)) }
    static func ease(_ v: Double) -> Double { 1 - pow(1 - clamp(v), 3) }
    /// 같은 입력에는 늘 같은 값을 주는 0...1 난수.
    static func hash(_ n: Double) -> Double {
        let s = sin(n * 127.1 + 311.7) * 43758.5453
        return s - s.rounded(.down)
    }
}

/// 화면에 보여줄 시스템 값. 숫자가 튀지 않도록 부드럽게 따라간다.
struct Meters {
    private(set) var sample = SystemSample()
    private(set) var report = SystemReport()
    private(set) var cpu = 0.0
    private(set) var memory = 0.0
    private(set) var cores: [Double] = []

    var history: [Double] { report.history }
    var cpuText: String { sample.cpu.map { "\(Int(($0 * 100).rounded())) %" } ?? "--" }
    var memoryText: String { sample.memoryUsed.map(SystemReport.bytes) ?? "--" }
    var netText: String { "↓ \(rate(sample.netIn))  ↑ \(rate(sample.netOut))" }
    var downText: String { rate(sample.netIn) }

    private func rate(_ v: Double?) -> String { v.map { SystemReport.bytes($0) + "/s" } ?? "--" }

    mutating func receive(_ s: SystemSample) {
        sample = s
        report.record(s)
    }

    mutating func settle(_ dt: Double) {
        let k = 1 - exp(-6 * dt)
        cpu += ((sample.cpu ?? 0) - cpu) * k
        var ratio = 0.0
        if let used = sample.memoryUsed, let total = sample.memoryTotal, total > 0 { ratio = Motion.clamp(used / total) }
        memory += (ratio - memory) * k
        let target = sample.cores ?? []
        if cores.count != target.count { cores = target }
        for i in cores.indices { cores[i] += (target[i] - cores[i]) * k }
    }

    static func blocks(_ v: Double, _ n: Int) -> String {
        let on = Int((Motion.clamp(v) * Double(n)).rounded())
        return String(repeating: "█", count: on) + String(repeating: "░", count: n - on)
    }
}

/// 화면 하나. advance 의 dt 에는 이미 사용자가 고른 속도가 곱해져 있다.
protocol Scene: AnyObject {
    func advance(_ dt: Double)
    /// clock 은 속도와 무관한 실제 경과 시간(깜빡임용).
    func draw(_ c: Canvas, _ m: Meters, clock: Double)
}
