import Foundation

/// 제작 과정을 이루는 한 단계.
enum Step {
    case project(String)            // 새 프로젝트 시작
    case think(String)              // 왼쪽에 생각을 쓰고, 다 쓸 때까지 기다린다
    case note(String)               // 왼쪽에 생각을 쓰면서 오른쪽 작업은 계속한다
    case file(String)               // 새 파일 열기
    case code(String)               // 코드 한 줄 타이핑
    case diff(String)               // +/- 로 시작하는 수정 줄
    case command(String)            // 터미널 명령 타이핑
    case output(String, Style)      // 명령 출력. 한꺼번에 쏟아진다
    case pause(Double)
}

/// 아래에서 위로 밀려 올라가는 줄 묶음.
final class Pane {
    struct Row {
        let id: Int
        var line: Line
    }

    private(set) var rows: [Row] = []
    /// 부드러운 스크롤을 위해 아직 덜 올라간 거리(줄 단위). 0으로 줄어든다.
    private(set) var lag = 0.0
    private var nextID = 0
    private let capacity = 160

    func append(_ line: Line) {
        rows.append(Row(id: nextID, line: line))
        nextID += 1
        lag = min(lag + 1, 5)
        if rows.count > capacity { rows.removeFirst(rows.count - capacity) }
    }

    func replaceLast(_ line: Line) {
        guard !rows.isEmpty else { return }
        // 내용이 바뀌면 새 id를 줘서 화면 쪽 캐시가 옛 내용을 쓰지 않게 한다.
        rows[rows.count - 1] = Row(id: nextID, line: line)
        nextID += 1
    }

    func settle(_ dt: Double) { lag *= exp(-14 * dt) }
}

/// 한 글자씩 써 내려가는 도구. 시간이 남으면 남은 시간을 돌려준다.
private struct Typist {
    let line: Line
    let total: Int
    let rate: Double
    var typed: Double

    init(line: Line, rate: Double, skipIndent: Bool) {
        self.line = line
        self.rate = rate
        let text = line.map(\.text).joined()
        total = text.count
        typed = skipIndent ? Double(text.prefix { $0 == " " }.count) : 0
    }

    mutating func advance(_ dt: Double) -> Double {
        let need = (Double(total) - typed) / rate
        if need <= dt {
            typed = Double(total)
            return dt - max(need, 0)
        }
        typed += dt * rate
        return 0
    }

    var done: Bool { typed >= Double(total) }
    var visible: Line { Text.prefix(line, Int(typed)) }
}

/// 생각하고, 코드를 쓰고, 실행하고, 고치는 과정을 끝없이 진행한다.
final class Director {
    /// 코드 타이핑 속도(초당 글자 수). 키우면 더 빠르게 쏟아진다.
    static let codeRate = 230.0
    static let thoughtRate = 70.0
    static let traceRate = 90.0

    let left = Pane()
    let right = Pane()
    var leftColumns = 40

    private(set) var projectTitle = ""
    private(set) var activity = ""
    private(set) var progress = 0.0

    private var steps: [Step] = []
    private var cursor = 0
    private var wait = 0.0
    private var waitingForThought = false
    private var codeTypist: Typist?
    private var lineNumber = 1

    private var thoughtQueue: [Line] = []
    private var thoughtTypist: Typist?
    /// 지금 쓰는 왼쪽 줄이 진짜 생각이 아니라 작업 기록이면 true.
    private var typingTrace = false
    /// 오른쪽 작업에서 뽑은 기록. 생각이 없는 동안 왼쪽을 채운다.
    private var traces: [String] = []
    private var idleCount = 0

    private var rng: RandomNumberGenerator
    private var projects: ProjectSource

    init(rng: RandomNumberGenerator = SystemRandomNumberGenerator()) {
        self.rng = rng
        projects = ProjectSource()
    }

    var isThinking: Bool { (thoughtTypist != nil && !typingTrace) || !thoughtQueue.isEmpty }

    func advance(_ dt: Double) {
        advanceThoughts(dt)
        advanceWork(dt)
        left.settle(dt)
        right.settle(dt)
    }

    // MARK: 왼쪽: 생각

    private func say(_ text: String) {
        let rows = Text.wrap(text, columns: leftColumns - 2)
        for (i, row) in rows.enumerated() {
            thoughtQueue.append([
                Span(text: i == 0 ? "› " : "  ", style: .dim),
                Span(text: row, style: .plain),
            ])
        }
        thoughtQueue.append([])
    }

    private func advanceThoughts(_ dt: Double) {
        var budget = dt
        while budget > 0 {
            if thoughtTypist == nil {
                typingTrace = thoughtQueue.isEmpty
                let line = typingTrace ? nextTrace() : thoughtQueue.removeFirst()
                thoughtTypist = Typist(line: line, rate: typingTrace ? Self.traceRate : Self.thoughtRate, skipIndent: true)
                left.append([])
            }
            budget = thoughtTypist!.advance(budget)
            left.replaceLast(thoughtTypist!.visible)
            if thoughtTypist!.done { thoughtTypist = nil }
        }
    }

    private func nextTrace() -> Line {
        let text: String
        if traces.isEmpty {
            let phrases = ["reviewing " + (activity.isEmpty ? "the plan" : activity), "checking edge cases",
                           "tracing the data flow", "comparing with the rules", "reading it once more",
                           "progress \(Int(progress * 100))%", "looking for duplicates", "naming things clearly"]
            text = phrases[idleCount % phrases.count]
            idleCount += 1
        } else {
            text = traces.removeFirst()
        }
        return [Span(text: "  · ", style: .dim), Span(text: String(text.prefix(max(8, leftColumns - 4))), style: .comment)]
    }

    private func trace(_ text: String) {
        traces.append(text)
        // 지금 일어나는 일에서 멀어지지 않도록 오래된 것은 버린다.
        if traces.count > 4 { traces.removeFirst() }
    }

    private func traceCode(_ source: String, line: Int) {
        let code = source.trimmingCharacters(in: .whitespaces)
        guard code.count > 3 else { return }
        func starts(_ words: [String]) -> Bool { words.contains { code.hasPrefix($0) } }
        let label: String
        if starts(["import ", "from "]) { label = "import " }
        else if starts(["def ", "async def ", "func ", "export function", "function "]) { label = "define " }
        else if starts(["class ", "type ", "export class", "export interface", "CREATE "]) { label = "model  " }
        else if starts(["if ", "case "]) { label = "check  " }
        else if starts(["return"]) { label = "result " }
        else if starts(["assert", "expect", "require."]) { label = "verify " }
        else { label = "line \(line) " }
        trace(label + " " + code)
    }

    // MARK: 오른쪽: 작업

    private func advanceWork(_ dt: Double) {
        var budget = dt
        while budget > 0 {
            if codeTypist != nil {
                budget = codeTypist!.advance(budget)
                right.replaceLast(codeTypist!.visible)
                if codeTypist!.done { codeTypist = nil }
                continue
            }
            if wait > 0 {
                let used = min(wait, budget)
                wait -= used
                budget -= used
                continue
            }
            if waitingForThought {
                if isThinking { return }
                waitingForThought = false
                wait = 0.35
                continue
            }
            if cursor >= steps.count {
                steps = projects.next(using: &rng)
                cursor = 0
            }
            let step = steps[cursor]
            cursor += 1
            progress = Double(cursor) / Double(steps.count)
            perform(step)
        }
    }

    private func type(_ line: Line, rate: Double) {
        right.append([])
        codeTypist = Typist(line: line, rate: rate, skipIndent: true)
    }

    private func perform(_ step: Step) {
        switch step {
        case .project(let title):
            projectTitle = title
            activity = "planning"
            left.append([Span(text: "◆ " + title, style: .heading)])
            left.append([])
            wait = 0.5
        case .think(let text):
            say(text)
            waitingForThought = true
        case .note(let text):
            say(text)
        case .file(let path):
            activity = path
            trace("open    " + path)
            lineNumber = 1
            right.append([])
            right.append([Span(text: "━━ " + path + " ", style: .heading),
                          Span(text: String(repeating: "━", count: 24), style: .dim)])
            wait = 0.25
        case .code(let source):
            let gutter = String(repeating: " ", count: max(0, 4 - String(lineNumber).count)) + "\(lineNumber)  "
            traceCode(source, line: lineNumber)
            lineNumber += 1
            type([Span(text: gutter, style: .dim)] + Highlighter.highlight(source),
                 rate: Self.codeRate * Double.random(in: 0.6...1.9, using: &rng))
            // 가끔 멈칫하며 생각하는 느낌
            if source.isEmpty { wait = Double.random(in: 0.02...0.22, using: &rng) }
        case .diff(let source):
            type([Span(text: "      " + source, style: source.hasPrefix("+") ? .good : .bad)], rate: 90)
            wait = 0.15
        case .command(let command):
            activity = "$ " + command
            trace("run     " + command)
            right.append([])
            type([Span(text: "$ ", style: .dim), Span(text: command, style: .bright)], rate: 45)
            wait = 0.4
        case .output(let text, let style):
            trace("log     " + text.trimmingCharacters(in: .whitespaces))
            right.append([Span(text: text, style: style)])
            wait = Double.random(in: 0.01...0.09, using: &rng)
        case .pause(let seconds):
            wait = seconds
        }
    }
}
