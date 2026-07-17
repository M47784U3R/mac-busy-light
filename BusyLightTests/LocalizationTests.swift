import XCTest
@testable import BusyLight

@MainActor
final class LocalizationTests: XCTestCase {
    private let keys = [
        "status.busy.auto", "status.free.auto", "status.busy.manual", "status.free.manual",
        "status.error.prefix", "menu.autoDetection", "menu.setRed", "menu.setGreen", "menu.setAway",
        "menu.activate", "menu.deactivate", "menu.backToAuto", "menu.settings",
        "menu.launchAtLogin", "menu.quit", "menu.about",
        "settings.title", "settings.endpoints", "settings.redUrl", "settings.greenUrl", "settings.awayUrl",
        "settings.activateUrl", "settings.deactivateUrl", "settings.statusUrl", "settings.method", "settings.body",
        "settings.invalidUrl", "settings.development", "settings.log", "settings.clearLog",
        "settings.debounce", "settings.redDelay", "settings.greenDelay", "settings.general",
        "settings.polling", "settings.pollInterval", "settings.language",
        "language.system", "language.de", "language.en", "language.es", "language.it", "language.fr",
        "about.title", "about.copyright",
    ]

    func testEveryKeyIsTranslatedInEveryLanguage() {
        let manager = LocalizationManager()
        for language in ["de", "en", "es", "it", "fr"] {
            manager.override = language
            for key in keys {
                let value = manager.string(key)
                XCTAssertNotEqual(value, key, "Missing \(language) translation for \(key)")
                XCTAssertFalse(value.isEmpty, "Empty \(language) translation for \(key)")
            }
        }
    }

    func testAboutCopyrightMatchesRequiredFormat() {
        let manager = LocalizationManager()
        for language in ["de", "en", "es", "it", "fr"] {
            manager.override = language
            XCTAssertTrue(manager.string("about.copyright").contains("2026 by Ministry of Code"))
        }
    }
}
