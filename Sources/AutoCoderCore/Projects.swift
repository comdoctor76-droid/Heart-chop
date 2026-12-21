import Foundation

/// 만들 주제. 코드 틀의 빈칸을 채우는 데 쓴다.
struct Domain {
    let title: String       // 한글 제목
    let entity: String      // 타입 이름
    let name: String        // 변수 이름
    let plural: String      // 복수형
    let text: String        // 글자 필드
    let number: String      // 숫자 필드
    let limit: String       // 숫자 필드의 상한
    let reason: String      // 왜 만드는가

    static let all: [Domain] = [
        Domain(title: "택배 추적 서비스", entity: "Parcel", name: "parcel", plural: "parcels", text: "carrier", number: "weight", limit: "30",
               reason: "택배사마다 조회 화면이 달라서 번거롭다. 한곳에 모아 보여주자."),
        Domain(title: "식물 물주기 알림 서비스", entity: "Plant", name: "plant", plural: "plants", text: "species", number: "moisture", limit: "100",
               reason: "물 주는 날을 자꾸 잊는다. 흙의 수분 값을 보고 먼저 알려주면 좋겠다."),
        Domain(title: "동네 도서 교환 서비스", entity: "Book", name: "book", plural: "books", text: "author", number: "pages", limit: "2000",
               reason: "다 읽은 책이 책장에 쌓인다. 가까운 이웃끼리 바꿔 읽게 해보자."),
        Domain(title: "러닝 기록 분석 서비스", entity: "Run", name: "run", plural: "runs", text: "route", number: "distance", limit: "100",
               reason: "기록은 쌓이는데 늘고 있는지는 모르겠다. 추세를 한눈에 보여주자."),
        Domain(title: "커피 원두 재고 서비스", entity: "Bean", name: "bean", plural: "beans", text: "origin", number: "stock", limit: "500",
               reason: "원두가 떨어진 뒤에야 주문하게 된다. 소진 시점을 미리 계산하자."),
        Domain(title: "회의실 예약 서비스", entity: "Room", name: "room", plural: "rooms", text: "floor", number: "seats", limit: "40",
               reason: "예약이 겹치는 일이 잦다. 충돌을 저장 전에 막는 것이 핵심이다."),
        Domain(title: "날씨 관측 수집 서비스", entity: "Reading", name: "reading", plural: "readings", text: "station", number: "humidity", limit: "100",
               reason: "관측소마다 전송 주기가 다르다. 늦게 온 값도 제자리에 넣어야 한다."),
        Domain(title: "전기차 충전소 안내 서비스", entity: "Charger", name: "charger", plural: "chargers", text: "operator", number: "power", limit: "350",
               reason: "도착했는데 고장이면 곤란하다. 실시간 상태를 가장 먼저 보여주자."),
        Domain(title: "음악 추천 서비스", entity: "Track", name: "track", plural: "tracks", text: "artist", number: "tempo", limit: "220",
               reason: "비슷한 곡만 계속 나오면 지루하다. 템포를 기준으로 흐름을 만들어보자."),
        Domain(title: "가계부 자동 분류 서비스", entity: "Expense", name: "expense", plural: "expenses", text: "merchant", number: "amount", limit: "100000",
               reason: "항목을 손으로 고르다 보면 금방 포기한다. 상호명으로 분류를 자동화하자."),
        Domain(title: "반려동물 건강 기록 서비스", entity: "Pet", name: "pet", plural: "pets", text: "breed", number: "weight", limit: "120",
               reason: "체중 변화는 매일 보면 눈치채기 어렵다. 변화가 크면 알려주자."),
        Domain(title: "우주 관측 일정 서비스", entity: "Target", name: "target", plural: "targets", text: "constellation", number: "altitude", limit: "90",
               reason: "맑은 밤은 짧다. 고도가 높은 천체부터 순서를 짜주면 좋겠다."),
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
        // 한 바퀴를 다 돌기 전에는 같은 주제가 다시 나오지 않는다.
        if domains.isEmpty { domains = Self.shuffled(Domain.all, &rng) }
        if stacks.isEmpty { stacks = Self.shuffled(Stack.all, &rng) }
        return Self.build(domains.removeLast(), stacks.removeLast(), &rng)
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
            .think("순서는 이렇게. 데이터 모양을 먼저 정하고, 저장, 규칙, API, 테스트 순으로 쌓는다."),
            .command(stack.setup),
        ]
        for package in shuffled(stack.packages, &rng) {
            let ms = Int.random(in: 12...480, using: &rng)
            steps.append(.output("  + \(package)  \(ms)ms", .dim))
        }
        steps.append(.output("  준비 완료", .good))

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
        steps.append(.think("이제 전체를 돌려보자. 경계값이 조금 걱정된다."))
        steps += testRun(failing: true)
        steps += [
            .output("    \(d.number) = \(d.limit) 이 거부됨. 허용되어야 함", .bad),
            .output("  \(checks.count)개 통과, 1개 실패", .bad),
            .think("역시 경계값이다. \(d.limit) 까지는 허용인데 비교식이 같은 값까지 막고 있다."),
            .file(d.fill(stack.fixPath)),
            .diff("- " + d.fill(stack.wrong)),
            .diff("+ " + d.fill(stack.right)),
            .think("한 글자 차이지만 실제 사용자는 여기서 막힌다. 다시 확인."),
        ]
        steps += testRun(failing: false)
        steps.append(.output("  \(checks.count + 1)개 모두 통과", .good))
        steps.append(.note("전부 통과. 배포용으로 묶고 응답 속도까지 보고 마무리하자."))
        steps.append(.command(d.fill(stack.release)))
        for i in 1...14 {
            let hash = (0..<12).map { _ in String(Int.random(in: 0...15, using: &rng), radix: 16) }.joined()
            steps.append(.output("  [\(i < 10 ? " " : "")\(i)/14] \(hash)  \(Int.random(in: 8...900, using: &rng)) KB", .dim))
        }
        steps += [
            .output("  빌드 완료", .good),
            .command("bench /\(d.plural) --requests 2000"),
        ]
        for p in ["p50", "p90", "p99"] {
            let base = p == "p50" ? 2...6 : p == "p90" ? 8...15 : 18...40
            steps.append(.output("  \(p)  \(Int.random(in: base, using: &rng)) ms", .plain))
        }
        steps += [
            .think("\(d.title) 완성. 응답 속도도 충분하다. 잠깐 쉬고 다음 아이디어로 넘어가자."),
            .pause(2.5),
        ]
        return steps
    }

    private static func lines(_ s: String) -> [String] { s.components(separatedBy: "\n") }
}
