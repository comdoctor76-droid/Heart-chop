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
}
