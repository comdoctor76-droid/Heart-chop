import Foundation

/// 한 시점의 시스템 상태. 값을 읽지 못한 항목은 nil 이고 "--" 로 표시한다.
struct SystemSample {
    var cores: [Double]? = nil          // 코어별 사용률 0...1
    var memoryUsed: Double? = nil       // 바이트
    var memoryTotal: Double? = nil
    var swapUsed: Double? = nil
    var load: [Double]? = nil
    var netIn: Double? = nil            // 초당 바이트
    var netOut: Double? = nil
    var uptime: Double? = nil           // 초

    var cpu: Double? {
        guard let cores = cores, !cores.isEmpty else { return nil }
        return cores.reduce(0, +) / Double(cores.count)
    }
}

/// 시스템 상태를 화면 좌측 하단에 표시할 줄로 바꾼다.
struct SystemReport {
    private(set) var history: [Double] = []

    mutating func record(_ sample: SystemSample) {
        guard let cpu = sample.cpu else { return }
        history.append(cpu)
        if history.count > 200 { history.removeFirst(history.count - 200) }
    }

    func lines(_ s: SystemSample, columns: Int) -> [Line] {
        let barWidth = max(6, min(30, columns - 26))
        let graphWidth = max(6, columns - 8)
        var memory = "--"
        var memoryRatio: Double?
        if let used = s.memoryUsed, let total = s.memoryTotal, total > 0 {
            memoryRatio = used / total
            memory = String(format: "%.1f / %.0f GB", used / 1_073_741_824, total / 1_073_741_824)
        }
        return [
            bar("CPU", s.cpu, barWidth, s.cpu.map { String(format: "%5.1f %%", $0 * 100) } ?? "--"),
            row("HIST", Self.spark(Array(history.suffix(graphWidth)))),
            row("CORE", s.cores.map { Self.spark(Array($0.prefix(graphWidth))) } ?? "--"),
            bar("MEM", memoryRatio, barWidth, memory),
            row("SWAP", s.swapUsed.map { Self.bytes($0) } ?? "--"),
            row("LOAD", s.load.map { $0.map { String(format: "%.2f", $0) }.joined(separator: "  ") } ?? "--"),
            row("NET", "↓ \(rate(s.netIn))  ↑ \(rate(s.netOut))"),
            row("UP", s.uptime.map(Self.duration) ?? "--"),
        ]
    }

    private func label(_ s: String) -> Span {
        Span(text: s.padding(toLength: 6, withPad: " ", startingAt: 0), style: .dim)
    }

    private func row(_ name: String, _ value: String) -> Line {
        [label(name), Span(text: value, style: .plain)]
    }

    private func bar(_ name: String, _ ratio: Double?, _ width: Int, _ value: String) -> Line {
        let r = min(max(ratio ?? 0, 0), 1)
        let filled = Int((r * Double(width)).rounded())
        return [
            label(name),
            Span(text: String(repeating: "█", count: filled), style: r > 0.85 ? .bad : .good),
            Span(text: String(repeating: "░", count: width - filled), style: .dim),
            Span(text: " " + value, style: .bright),
        ]
    }

    private func rate(_ v: Double?) -> String { v.map { Self.bytes($0) + "/s" } ?? "--" }

    static func spark(_ values: [Double]) -> String {
        let marks = Array("▁▂▃▄▅▆▇█")
        return String(values.map { marks[min(max(Int($0 * 8), 0), 7)] })
    }

    static func bytes(_ v: Double) -> String {
        if v >= 1_073_741_824 { return String(format: "%.1f GB", v / 1_073_741_824) }
        if v >= 1_048_576 { return String(format: "%.1f MB", v / 1_048_576) }
        return String(format: "%.0f KB", v / 1024)
    }

    static func duration(_ seconds: Double) -> String {
        let s = Int(seconds)
        return String(format: "%dd %02d:%02d:%02d", s / 86400, s / 3600 % 24, s / 60 % 60, s % 60)
    }
}
