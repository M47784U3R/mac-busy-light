import Foundation

/// UserDefaults-backed settings. Kept as a plain class (not @AppStorage) so
/// non-primitive values (EndpointConfig) can be stored as JSON and so this is
/// testable without touching the real UserDefaults suite in unit tests.
@MainActor
final class SettingsStore: ObservableObject {
    private let defaults: UserDefaults

    @Published var redEndpoint: EndpointConfig { didSet { save(.redEndpoint, redEndpoint) } }
    @Published var greenEndpoint: EndpointConfig { didSet { save(.greenEndpoint, greenEndpoint) } }
    @Published var awayEndpoint: EndpointConfig { didSet { save(.awayEndpoint, awayEndpoint) } }
    @Published var activateEndpoint: EndpointConfig { didSet { save(.activateEndpoint, activateEndpoint) } }
    @Published var deactivateEndpoint: EndpointConfig { didSet { save(.deactivateEndpoint, deactivateEndpoint) } }
    @Published var statusEndpoint: EndpointConfig { didSet { save(.statusEndpoint, statusEndpoint) } }

    @Published var idleToBusyDelay: TimeInterval { didSet { defaults.set(idleToBusyDelay, forKey: Key.idleToBusyDelay.rawValue) } }
    @Published var busyToIdleDelay: TimeInterval { didSet { defaults.set(busyToIdleDelay, forKey: Key.busyToIdleDelay.rawValue) } }
    @Published var statusPollInterval: TimeInterval { didSet { defaults.set(statusPollInterval, forKey: Key.statusPollInterval.rawValue) } }

    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Key.launchAtLogin.rawValue)
            LoginItem.setEnabled(launchAtLogin)
        }
    }

    @Published var languageOverride: String {
        didSet { defaults.set(languageOverride, forKey: Key.languageOverride.rawValue) }
    }

    private enum Key: String {
        case redEndpoint, greenEndpoint, awayEndpoint, activateEndpoint, deactivateEndpoint, statusEndpoint
        case idleToBusyDelay, busyToIdleDelay, statusPollInterval, launchAtLogin, languageOverride
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.redEndpoint = Self.load(.redEndpoint, from: defaults) ?? EndpointConfig()
        self.greenEndpoint = Self.load(.greenEndpoint, from: defaults) ?? EndpointConfig()
        self.awayEndpoint = Self.load(.awayEndpoint, from: defaults) ?? EndpointConfig()
        self.activateEndpoint = Self.load(.activateEndpoint, from: defaults) ?? EndpointConfig()
        self.deactivateEndpoint = Self.load(.deactivateEndpoint, from: defaults) ?? EndpointConfig()
        self.statusEndpoint = Self.load(.statusEndpoint, from: defaults) ?? EndpointConfig(method: "GET")
        self.idleToBusyDelay = defaults.object(forKey: Key.idleToBusyDelay.rawValue) as? TimeInterval ?? 0.5
        self.busyToIdleDelay = defaults.object(forKey: Key.busyToIdleDelay.rawValue) as? TimeInterval ?? 5.0
        self.statusPollInterval = defaults.object(forKey: Key.statusPollInterval.rawValue) as? TimeInterval ?? 30.0
        self.launchAtLogin = defaults.bool(forKey: Key.launchAtLogin.rawValue)
        self.languageOverride = defaults.string(forKey: Key.languageOverride.rawValue) ?? "system"
    }

    private func save(_ key: Key, _ value: EndpointConfig) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key.rawValue)
        }
    }

    private static func load(_ key: Key, from defaults: UserDefaults) -> EndpointConfig? {
        guard let data = defaults.data(forKey: key.rawValue) else { return nil }
        return try? JSONDecoder().decode(EndpointConfig.self, from: data)
    }
}
