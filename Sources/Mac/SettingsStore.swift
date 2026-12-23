import ScreenSaver

/// 사용자가 고른 값을 macOS 의 화면보호기 설정에 저장한다.
enum SettingsStore {
    static let name = "local.autocoder.screensaver"

    static func load() -> Settings {
        guard let store = ScreenSaverDefaults(forModuleWithName: name) else { return Settings() }
        store.synchronize()
        return Settings(storedScene: store.string(forKey: "scene"), storedSpeed: store.object(forKey: "speed") as? Double)
    }

    /// 직전에 무작위로 보여준 화면. 같은 것이 연달아 나오지 않게 한다.
    static func lastRandom() -> SceneKind? {
        ScreenSaverDefaults(forModuleWithName: name)?.string(forKey: "lastRandom").flatMap(SceneKind.init)
    }

    static func saveLastRandom(_ kind: SceneKind) {
        let store = ScreenSaverDefaults(forModuleWithName: name)
        store?.set(kind.rawValue, forKey: "lastRandom")
        store?.synchronize()
    }

    static func save(_ settings: Settings) {
        guard let store = ScreenSaverDefaults(forModuleWithName: name) else { return }
        store.set(settings.storedScene, forKey: "scene")
        store.set(settings.speed, forKey: "speed")
        store.synchronize()
    }
}
