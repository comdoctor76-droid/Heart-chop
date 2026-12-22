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
