import Foundation

/// 고를 수 있는 화면 방식.
enum SceneKind: String, CaseIterable {
    case classic, rain, blueprint, city, crt, line

    var title: String {
        switch self {
        case .classic: return "분할 작업 화면 (원안)"
        case .rain: return "솟구치는 비"
        case .blueprint: return "설계도"
        case .city: return "코드 도시"
        case .crt: return "앰버 CRT"
        case .line: return "한 줄"
        }
    }

    func make() -> Scene {
        switch self {
        case .classic: return ClassicScene()
        case .rain: return RainScene()
        case .blueprint: return BlueprintScene()
        case .city: return CityScene()
        case .crt: return CRTScene()
        case .line: return LineScene()
        }
    }
}

struct Settings: Equatable {
    static let speeds = 0.25...4.0
    /// 번갈아 보기에서 한 화면이 머무는 시간(초).
    static let rotation = 120.0

    /// nil 이면 모든 화면을 번갈아 보여준다.
    var scene: SceneKind? = .classic
    var speed = 1.0

    init(scene: SceneKind? = .classic, speed: Double = 1) {
        self.scene = scene
        self.speed = speed.isFinite ? min(max(speed, Self.speeds.lowerBound), Self.speeds.upperBound) : 1
    }

    // 저장 형식. 알 수 없는 값이 들어 있으면 기본값으로 돌아간다.
    init(storedScene: String?, storedSpeed: Double?) {
        self.init(scene: storedScene == "all" ? nil : storedScene.flatMap(SceneKind.init) ?? .classic,
                  speed: storedSpeed ?? 1)
    }

    var storedScene: String { scene?.rawValue ?? "all" }

    func kind(at elapsed: Double) -> SceneKind {
        let all = SceneKind.allCases
        return scene ?? all[Int(elapsed / Self.rotation) % all.count]
    }
}
