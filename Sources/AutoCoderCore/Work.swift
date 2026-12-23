import Foundation

/// 프로젝트 하나의 완성된 모습. 과정 대신 결과물이 필요한 장면에서 쓴다.
struct Work {
    struct File {
        let role: String
        let path: String
        let thought: String
        let lines: [String]
    }

    let title: String
    let reason: String
    /// Stack.files 순서: 데이터베이스, 모델, 저장소, 처리, 입구, 테스트
    let files: [File]

    init(_ d: Domain, _ stack: Stack) {
        title = d.title
        reason = d.reason
        files = zip(stack.files, stack.roles).map { file, role in
            File(role: role, path: d.fill(file.path), thought: d.fill(file.thought),
                 lines: d.fill(file.body).components(separatedBy: "\n"))
        }
    }
}

/// 프로젝트를 끝없이 꺼내 주는 상자.
final class WorkBox {
    private var rng: RandomNumberGenerator = SystemRandomNumberGenerator()
    private var source = ProjectSource()

    func next() -> Work { source.nextWork(using: &rng) }
}

/// 코드가 써지며 일정한 속도로 끝없이 올라가는 흐름. 프로젝트가 바뀌어도 화면을 비우지 않고 이어 붙인다.
final class CodeFeed {
    struct Source {
        let file: Work.File
        let number: Int
    }

    let pane = Pane()
    /// 지금 쓰고 있는 줄이 속한 파일과 줄 번호.
    private(set) var source: Source?

    private let box = WorkBox()
    private let linesPerSecond: Double
    private var waiting: [(Line, Source)] = []
    private var current: Line = []
    private var progress = 0.0
    private var finished = 0

    /// 지금까지 올라간 거리(줄 단위). 시간에 정확히 비례해 늘어난다.
    var scrolled: Double { Double(finished) + progress }
    /// 화면에서 맨 아래 줄이 아직 덜 올라간 거리(줄 단위).
    var offset: Double { 1 - progress }

    /// prefill 은 처음부터 화면에 채워 둘 줄 수.
    init(linesPerSecond: Double, prefill: Int) {
        self.linesPerSecond = linesPerSecond
        for _ in 0..<prefill {
            take()
            pane.append(current)
        }
        take()
        pane.append([])
    }

    private func take() {
        if waiting.isEmpty {
            for file in box.next().files {
                let first = Source(file: file, number: 1)
                waiting.append(([], first))
                waiting.append(([Span(text: "━━ " + file.path + " " + String(repeating: "━", count: 24), style: .heading)], first))
                for (i, raw) in file.lines.enumerated() {
                    let number = String(i + 1)
                    let gutter = String(repeating: " ", count: max(0, 4 - number.count)) + number + "  "
                    waiting.append(([Span(text: gutter, style: .dim)] + Highlighter.highlight(raw), Source(file: file, number: i + 1)))
                }
            }
        }
        (current, source) = waiting.removeFirst()
    }

    func advance(_ dt: Double) {
        // 줄 길이와 상관없이 한 줄에 같은 시간을 쓴다. 그래야 멈칫거리지 않는다.
        progress += dt * linesPerSecond
        while progress >= 1 {
            progress -= 1
            finished += 1
            pane.replaceLast(current)
            take()
            pane.append([])
        }
        let length = current.reduce(0) { $0 + $1.text.count }
        pane.replaceLast(Text.prefix(current, Int((Double(length) * progress * 1.25).rounded(.up))))
    }
}
