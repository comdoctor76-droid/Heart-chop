import Foundation

/// 만들 주제. 코드 틀의 빈칸을 채우는 데 쓴다.
struct Domain {
    let title: String       // 화면에 표시할 제목
    let entity: String      // 타입 이름
    let name: String        // 변수 이름
    let plural: String      // 복수형
    let text: String        // 글자 필드
    let number: String      // 숫자 필드
    let limit: String       // 숫자 필드의 상한
    let reason: String      // 왜 만드는가

    static let all: [Domain] = [
        Domain(title: "Parcel Tracking Service", entity: "Parcel", name: "parcel", plural: "parcels", text: "carrier", number: "weight", limit: "30",
               reason: "Every carrier has its own tracking page, which is a pain. Let's bring them all into one place."),
        Domain(title: "Plant Watering Reminder", entity: "Plant", name: "plant", plural: "plants", text: "species", number: "moisture", limit: "100",
               reason: "Watering days are easy to forget. It should read the soil moisture and speak up first."),
        Domain(title: "Neighborhood Book Swap", entity: "Book", name: "book", plural: "books", text: "author", number: "pages", limit: "2000",
               reason: "Finished books just pile up on the shelf. Let neighbors trade them with each other."),
        Domain(title: "Running Log Analyzer", entity: "Run", name: "run", plural: "runs", text: "route", number: "distance", limit: "100",
               reason: "The logs keep growing, but am I getting faster? Show the trend at a glance."),
        Domain(title: "Coffee Bean Inventory", entity: "Bean", name: "bean", plural: "beans", text: "origin", number: "stock", limit: "500",
               reason: "I only reorder after the beans run out. Predict the run-out date ahead of time."),
        Domain(title: "Meeting Room Booking", entity: "Room", name: "room", plural: "rooms", text: "floor", number: "seats", limit: "40",
               reason: "Double bookings happen too often. The key is to stop conflicts before they are saved."),
        Domain(title: "Weather Station Collector", entity: "Reading", name: "reading", plural: "readings", text: "station", number: "humidity", limit: "100",
               reason: "Each station reports on its own schedule. Late readings still have to land in the right slot."),
        Domain(title: "EV Charger Finder", entity: "Charger", name: "charger", plural: "chargers", text: "operator", number: "power", limit: "350",
               reason: "Arriving at a broken charger is the worst. Put live status first."),
        Domain(title: "Music Recommender", entity: "Track", name: "track", plural: "tracks", text: "artist", number: "tempo", limit: "220",
               reason: "Hearing similar songs over and over gets dull. Let's shape the flow around tempo."),
        Domain(title: "Expense Auto-Sorter", entity: "Expense", name: "expense", plural: "expenses", text: "merchant", number: "amount", limit: "100000",
               reason: "Picking categories by hand gets old fast. Sort them automatically by merchant name."),
        Domain(title: "Pet Health Journal", entity: "Pet", name: "pet", plural: "pets", text: "breed", number: "weight", limit: "120",
               reason: "Weight changes are hard to notice day to day. Send an alert when the shift is large."),
        Domain(title: "Stargazing Planner", entity: "Target", name: "target", plural: "targets", text: "constellation", number: "altitude", limit: "90",
               reason: "Clear nights are short. Plan the session starting with the highest targets."),
    ]

    func fill(_ template: String) -> String {
        var s = template
        for (key, value) in [("{E}", entity), ("{e}", name), ("{es}", plural), ("{t}", text),
                             ("{n}", number), ("{N}", number.prefix(1).uppercased() + number.dropFirst()),
                             ("{T}", text.prefix(1).uppercased() + text.dropFirst()), ("{max}", limit)] {
            s = s.replacingOccurrences(of: key, with: value)
        }
        return s
    }
}

/// 주제와 기술 구성을 섞어 프로젝트를 끝없이 만들어낸다.
struct ProjectSource {
    private var domains: [Domain] = []
    private var stacks: [Stack] = []

    mutating func next(using rng: inout RandomNumberGenerator) -> [Step] {
        let (domain, stack) = pick(&rng)
        return Self.build(domain, stack, &rng)
    }

    mutating func nextWork(using rng: inout RandomNumberGenerator) -> Work {
        let (domain, stack) = pick(&rng)
        return Work(domain, stack)
    }

    private mutating func pick(_ rng: inout RandomNumberGenerator) -> (Domain, Stack) {
        // 한 바퀴를 다 돌기 전에는 같은 주제가 다시 나오지 않는다.
        if domains.isEmpty { domains = Self.shuffled(Domain.all, &rng) }
        if stacks.isEmpty { stacks = Self.shuffled(Stack.all, &rng) }
        return (domains.removeLast(), stacks.removeLast())
    }

    private static func shuffled<T>(_ items: [T], _ rng: inout RandomNumberGenerator) -> [T] {
        var items = items
        for i in stride(from: items.count - 1, to: 0, by: -1) {
            items.swapAt(i, Int.random(in: 0...i, using: &rng))
        }
        return items
    }

    static func build(_ d: Domain, _ stack: Stack, _ rng: inout RandomNumberGenerator) -> [Step] {
        var steps: [Step] = [
            .project(d.title),
            .think(d.reason),
            .think(stack.choice),
            .think("Here's the order: data shape first, then storage, rules, API, and tests."),
            .command(stack.setup),
        ]
        for package in shuffled(stack.packages, &rng) {
            let ms = Int.random(in: 12...480, using: &rng)
            steps.append(.output("  + \(package)  \(ms)ms", .dim))
        }
        steps.append(.output("  ready", .good))

        for file in stack.files {
            steps.append(.note(d.fill(file.thought)))
            steps.append(.pause(0.6))
            steps.append(.file(d.fill(file.path)))
            steps += lines(d.fill(file.body)).map { .code($0) }
            steps.append(.pause(0.4))
        }

        // 테스트 실패 → 원인 추론 → 수정 → 통과
        let checks = shuffled(["create", "find_by_id", "list_sorted", "reject_empty", "reject_negative",
                               "update", "delete", "missing_returns_404", "concurrent_writes", "summary",
                               "pagination", "unicode_text"], &rng)
        func testRun(failing: Bool) -> [Step] {
            var out: [Step] = [.command(stack.test)]
            for check in checks {
                out.append(.output("  ✓ \(d.name)_\(check)  \(Int.random(in: 1...38, using: &rng))ms", .plain))
            }
            out.append(failing ? .output("  ✗ \(d.name)_accepts_upper_limit", .bad)
                               : .output("  ✓ \(d.name)_accepts_upper_limit  2ms", .good))
            return out
        }
        steps.append(.think("Time to run everything. The boundary values worry me a little."))
        steps += testRun(failing: true)
        steps += [
            .output("    \(d.number) = \(d.limit) was rejected, expected it to be accepted", .bad),
            .output("  \(checks.count) passed, 1 failed", .bad),
            .think("The boundary, as suspected. \(d.limit) should be allowed, but the comparison blocks the equal case too."),
            .file(d.fill(stack.fixPath)),
            .diff("- " + d.fill(stack.wrong)),
            .diff("+ " + d.fill(stack.right)),
            .think("One character, but real users would get stuck right here. Run it again."),
        ]
        steps += testRun(failing: false)
        steps.append(.output("  all \(checks.count + 1) passed", .good))
        steps.append(.note("All green. Package it for release, check response times, and wrap up."))
        steps.append(.command(d.fill(stack.release)))
        for i in 1...14 {
            let hash = (0..<12).map { _ in String(Int.random(in: 0...15, using: &rng), radix: 16) }.joined()
            steps.append(.output("  [\(i < 10 ? " " : "")\(i)/14] \(hash)  \(Int.random(in: 8...900, using: &rng)) KB", .dim))
        }
        steps += [
            .output("  build complete", .good),
            .command("bench /\(d.plural) --requests 2000"),
        ]
        for p in ["p50", "p90", "p99"] {
            let base = p == "p50" ? 2...6 : p == "p90" ? 8...15 : 18...40
            steps.append(.output("  \(p)  \(Int.random(in: base, using: &rng)) ms", .plain))
        }
        steps += [
            .think("\(d.title) is done, and it responds fast enough. Short break, then on to the next idea."),
            .pause(2.5),
        ]
        return steps
    }

    private static func lines(_ s: String) -> [String] { s.components(separatedBy: "\n") }
}
