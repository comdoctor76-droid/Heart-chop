import XCTest
@testable import AutoCoderCore

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 29)
    }
}

final class CoreTests: XCTestCase {
    private func plain(_ line: Line) -> String { line.map(\.text).joined() }

    func testHighlightKeepsEveryCharacter() {
        for stack in Stack.all {
            for file in stack.files {
                for line in file.body.components(separatedBy: "\n") {
                    XCTAssertEqual(plain(Highlighter.highlight(line)), line)
                }
            }
        }
        // 닫히지 않은 따옴표나 끝에 걸린 역슬래시도 안전해야 한다.
        for odd in ["\"abc", "'a\\", "\"\"\"", ""] {
            XCTAssertEqual(plain(Highlighter.highlight(odd)), odd)
        }
    }

    func testHighlightStyles() {
        let line = Highlighter.highlight("return \"a\" # note")
        XCTAssertEqual(line.first, Span(text: "return", style: .keyword))
        XCTAssertTrue(line.contains(Span(text: "\"a\"", style: .string)))
        XCTAssertEqual(line.last, Span(text: "# note", style: .comment))
    }

    func testWrapRespectsKoreanWidth() {
        let text = "택배사마다 조회 화면이 달라서 번거롭다 averyveryverylongword"
        let rows = Text.wrap(text, columns: 12)
        XCTAssertTrue(rows.allSatisfy { !$0.isEmpty && Text.width($0) <= 12 }, "\(rows)")
        XCTAssertEqual(rows.joined().replacingOccurrences(of: " ", with: ""),
                       text.replacingOccurrences(of: " ", with: ""))
    }

    func testEveryProjectFillsAllPlaceholders() {
        var rng: RandomNumberGenerator = Seeded(state: 1)
        let tokens = ["{E}", "{e}", "{es}", "{t}", "{T}", "{n}", "{N}", "{max}"]
        for domain in Domain.all {
            for stack in Stack.all {
                for step in ProjectSource.build(domain, stack, &rng) {
                    let text = "\(step)"
                    XCTAssertFalse(tokens.contains { text.contains($0) }, text)
                }
            }
        }
    }

    /// 화면에 나오는 글은 모두 영문이다.
    func testScreenTextIsEnglish() {
        func hasKorean(_ s: String) -> Bool { s.unicodeScalars.contains { (0x1100...0xD7A3).contains($0.value) && !(0x2000...0x2FFF).contains($0.value) } }
        var rng: RandomNumberGenerator = Seeded(state: 3)
        for domain in Domain.all {
            for stack in Stack.all {
                for step in ProjectSource.build(domain, stack, &rng) {
                    XCTAssertFalse(hasKorean("\(step)"), "\(step)")
                }
            }
        }
        let director = Director(rng: Seeded(state: 3))
        for _ in 0..<3000 {
            director.advance(0.05)
            XCTAssertFalse(hasKorean(director.activity + director.projectTitle))
        }
        let report = SystemReport().lines(SystemSample(uptime: 90061), columns: 50)
        XCTAssertFalse(report.contains { hasKorean(plain($0)) })
    }

    /// 고치는 줄이 실제로 앞에서 작성한 코드에 있어야 이야기가 맞는다.
    func testFixRefersToWrittenCode() {
        for stack in Stack.all {
            let file = stack.files.first { $0.path == stack.fixPath }
            XCTAssertEqual(file?.body.contains(stack.wrong), true, stack.fixPath)
        }
    }

    func testRunsForHoursWithoutStallingOrGrowing() {
        let director = Director(rng: Seeded(state: 7))
        var titles: Set<String> = []
        var changesAt = 0.0
        var lastID = -1
        var longestQuiet = 0.0
        var time = 0.0
        while time < 2 * 3600 {
            director.advance(1.0 / 30)
            time += 1.0 / 30
            titles.insert(director.projectTitle)
            let id = (director.left.rows.last?.id ?? 0) + (director.right.rows.last?.id ?? 0)
            if id != lastID { lastID = id; changesAt = time }
            longestQuiet = max(longestQuiet, time - changesAt)
        }
        XCTAssertGreaterThanOrEqual(titles.count, Domain.all.count)
        XCTAssertLessThanOrEqual(director.right.rows.count, 160)
        XCTAssertLessThan(longestQuiet, 4)
        print("titles", titles.count, "longest quiet", longestQuiet)
    }

    func testReport() {
        var report = SystemReport()
        let sample = SystemSample(cores: [0, 0.5, 1], memoryUsed: 8 * 1_073_741_824, memoryTotal: 16 * 1_073_741_824,
                                  swapUsed: 0, load: [1, 2, 3], netIn: 2048, netOut: 1_048_576, uptime: 90061)
        report.record(sample)
        let lines = report.lines(sample, columns: 50).map(plain)
        XCTAssertTrue(lines[0].contains("50.0 %"), lines[0])
        XCTAssertEqual(lines[2], "CORE  ▁▅█")
        XCTAssertTrue(lines[3].contains("8.0 / 16 GB"), lines[3])
        XCTAssertEqual(lines[6], "NET   ↓ 2 KB/s  ↑ 1.0 MB/s")
        XCTAssertEqual(lines[7], "UP    1d 01:01:01")
        XCTAssertTrue(lines.allSatisfy { Text.width($0) <= 50 })
        // 값을 읽지 못하면 지어내지 않고 -- 로 표시한다.
        XCTAssertTrue(report.lines(SystemSample(), columns: 50).map(plain)[0].hasSuffix("--"))
    }

    func testSettingsSurviveBadValues() {
        XCTAssertEqual(Settings(storedScene: nil, storedSpeed: nil), Settings(scene: .classic, speed: 1))
        XCTAssertEqual(Settings(storedScene: "nope", storedSpeed: 99), Settings(scene: .classic, speed: 4))
        XCTAssertEqual(Settings(storedScene: "city", storedSpeed: .nan).speed, 1)
        for scene in SceneKind.allCases.map(Optional.some) + [nil] {
            let saved = Settings(scene: scene, speed: 2)
            XCTAssertEqual(Settings(storedScene: saved.storedScene, storedSpeed: saved.speed), saved)
        }
        XCTAssertNil(Settings(storedScene: "all", storedSpeed: 1).scene)
        let random = Settings(scene: nil)
        var last = SceneKind.classic
        var seen: Set<SceneKind> = []
        for _ in 0..<300 {
            let next = random.pick(avoiding: last)
            XCTAssertNotEqual(next, last)
            seen.insert(next)
            last = next
        }
        XCTAssertEqual(seen.count, SceneKind.allCases.count)
        XCTAssertEqual(Settings(scene: .city).pick(avoiding: .city), .city)
    }

    /// 모든 화면을 여러 비율과 속도로 오래 돌려도 멀쩡해야 한다.
    func testEveryScene() {
        var meters = Meters()
        meters.receive(SystemSample(cores: [0.1, 0.9], memoryUsed: 8e9, memoryTotal: 16e9, netIn: 5e5, netOut: 1e4))
        meters.settle(1)
        for kind in SceneKind.allCases {
            for (width, speed) in [(1200.0, 0.25), (1440, 1), (2150, 4)] {
                let scene = kind.make(), canvas = CheckingCanvas(width: width)
                for i in 0..<4000 {
                    scene.advance(speed / 15)
                    if i % 40 == 0 { scene.draw(canvas, meters, clock: Double(i) / 15) }
                    if i == 0 { scene.draw(canvas, Meters(), clock: 0) }
                }
                XCTAssertGreaterThan(canvas.count, 1000, kind.rawValue)
                XCTAssertEqual(canvas.opacity, 1)
                XCTAssertNil(canvas.problem, "\(kind) \(width)")
            }
        }
    }

    /// 왼쪽은 어느 1초를 잘라도 새 글이 올라와야 한다.
    func testLeftPaneNeverPauses() {
        let director = Director(rng: Seeded(state: 9))
        director.leftColumns = 50
        var last = -1
        for second in 0..<600 {
            for _ in 0..<30 { director.advance(1.0 / 30) }
            let id = director.left.rows.last?.id ?? -1
            XCTAssertGreaterThan(id, last, "\(second)초에 멈춤")
            last = id
        }
    }

    /// 중앙 코드는 프로젝트가 바뀌어도 비워지지 않고 이어서 올라간다.
    func testCodeFeedNeverRestarts() {
        let feed = CodeFeed(linesPerSecond: 4, prefill: 34)
        var files: Set<String> = []
        var last = feed.pane.rows.last!.id
        for second in 0..<900 {
            for _ in 0..<30 {
                feed.advance(1.0 / 30)
                files.insert(feed.source!.file.path)
                XCTAssertGreaterThanOrEqual(feed.pane.rows.count, 34)
            }
            let id = feed.pane.rows.last!.id
            XCTAssertGreaterThan(id, last, "\(second)초에 멈춤")
            last = id
        }
        XCTAssertGreaterThan(files.count, 20)
    }

    /// 매 화면마다 똑같은 거리만큼 올라가야 끊겨 보이지 않는다.
    func testCodeFeedScrollsEvenly() {
        let feed = CodeFeed(linesPerSecond: 4, prefill: 34)
        var last = feed.scrolled
        for _ in 0..<9000 {
            feed.advance(1.0 / 30)
            XCTAssertEqual(feed.scrolled - last, 4.0 / 30, accuracy: 1e-6)
            XCTAssertTrue((0...1).contains(feed.offset))
            last = feed.scrolled
        }
    }

    func testSpeedChangesHowFastCodeRises() {
        func rows(_ speed: Double) -> Int {
            let d = Director(rng: Seeded(state: 5))
            for _ in 0..<600 { d.advance(speed / 30) }
            return d.right.rows.last?.id ?? 0
        }
        XCTAssertGreaterThan(rows(1), rows(0.25))
        XCTAssertGreaterThan(rows(3), rows(1))
    }
}

/// 그리지 않고 값만 검사하는 판.
private final class CheckingCanvas: Canvas {
    let width: Double
    var opacity = 1.0
    var count = 0
    var problem: String?

    init(width: Double) { self.width = width }

    private func check(_ values: [Double], _ ink: Ink) {
        count += 1
        if !values.allSatisfy(\.isFinite) || !(0...1).contains(ink.alpha) { problem = "\(values) \(ink)" }
    }

    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink) { check([x, y, w, h], ink); if w < 0 || h < 0 { problem = "size \(w) \(h)" } }
    func frame(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: Ink, _ line: Double) { check([x, y, w, h], ink) }
    func poly(_ points: [Point], _ ink: Ink) { check(points.flatMap { [$0.x, $0.y] }, ink) }
    func path(_ points: [Point], _ ink: Ink, _ line: Double, dash: [Double]) { check(points.flatMap { [$0.x, $0.y] }, ink) }
    func glyphs(_ glyphs: [Glyph], size: Double, _ ink: Ink, bold: Bool) {
        check(glyphs.flatMap { [$0.x, $0.y] }, ink)
        if let bad = glyphs.first(where: { (0xAC00...0xD7A3).contains($0.character.unicodeScalars.first!.value) }) { problem = "한글 \(bad)" }
    }
    func vertical(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ stops: [Stop]) { stops.forEach { check([x, y, w, h], $0.ink) } }
    func radial(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ stops: [Stop]) { stops.forEach { check([x, y, rx, ry], $0.ink) } }
    func clip(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ body: () -> Void) { if w < 0 || h < 0 { problem = "clip \(w) \(h)" }; body() }
    func still(_ key: String, _ body: () -> Void) { body() }
}
