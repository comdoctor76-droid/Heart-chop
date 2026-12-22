import ScreenSaver

/// 사용자가 고른 값을 macOS 의 화면보호기 설정에 저장한다.
enum SettingsStore {
    static let name = "local.autocoder.screensaver"

    static func load() -> Settings {
        guard let store = ScreenSaverDefaults(forModuleWithName: name) else { return Settings() }
        store.synchronize()
        return Settings(storedScene: store.string(forKey: "scene"), storedSpeed: store.object(forKey: "speed") as? Double)
    }

    static func save(_ settings: Settings) {
        guard let store = ScreenSaverDefaults(forModuleWithName: name) else { return }
        store.set(settings.storedScene, forKey: "scene")
        store.set(settings.speed, forKey: "speed")
        store.synchronize()
    }
}
