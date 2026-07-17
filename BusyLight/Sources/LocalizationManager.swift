import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, de, en, es, it, fr
    var id: String { rawValue }

    var displayKey: String {
        switch self {
        case .system: return "language.system"
        case .de: return "language.de"
        case .en: return "language.en"
        case .es: return "language.es"
        case .it: return "language.it"
        case .fr: return "language.fr"
        }
    }
}

/// Resolves localized strings against a manually-picked .lproj bundle when the
/// user overrides the language in Settings, instead of always following the
/// system locale. Falls back to `Bundle.main` (system-driven) for "system".
@MainActor
final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    @Published var override: String = "system" {
        didSet { bundle = Self.resolveBundle(for: override) }
    }

    private(set) var bundle: Bundle = .main

    private static func resolveBundle(for override: String) -> Bundle {
        guard override != "system",
              let path = Bundle.main.path(forResource: override, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else {
            return .main
        }
        return bundle
    }

    func string(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}

@MainActor
func L(_ key: String) -> String {
    LocalizationManager.shared.string(key)
}
