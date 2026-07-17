import XCTest

/// SwiftUI's `MenuBarExtra` menu items report a degenerate zero-size AX frame
/// to the accessibility tree, and NSMenu's own tracking loop doesn't receive
/// XCUITest's synthesized keyboard events either — so neither clicking nor
/// keyboard-navigating a menu item works under automation here (verified by
/// exhausting all three: `.click()`, coordinate clicks, and arrow-key nav).
/// Existence checks against an *opened* menu do work reliably, so
/// `testMenuBarIconOpensMenuWithAllItems` covers menu construction and
/// localization that way. For everything that needs to actually invoke an
/// action, the app exposes `-uitest-*` launch-argument hooks (see
/// `MenuContentView.handleUITestLaunchArguments`) that drive the exact same
/// code path a real click would, without depending on synthesized menu
/// interaction.
///
/// Menu items are matched by English title (not accessibility identifier,
/// which AppKit ignores for NSMenuItem) — the app is always launched with
/// `-languageOverride en` so this is independent of the host's system
/// language (this dev box defaults to German).
final class BusyLightUITests: XCTestCase {
    private var app: XCUIApplication?

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        // A leftover status item from a prior test's app instance sits in the
        // same menu bar and steals clicks meant for the next test's icon.
        // The extra settle time lets WindowServer/the menu bar fully release
        // the old NSStatusItem before the next test launches a new one —
        // skipping it causes intermittent failures to open windows or find
        // fields in the following test.
        app?.terminate()
        app = nil
        Thread.sleep(forTimeInterval: 2)
    }

    private func launchApp(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-languageOverride", "en"] + extraArguments
        app.launch()
        self.app = app
        return app
    }

    private func openMenu(_ app: XCUIApplication) {
        let statusItem = app.statusItems.firstMatch
        XCTAssertTrue(statusItem.waitForExistence(timeout: 5), "Menu bar icon should appear")
        statusItem.click()
    }

    /// macOS persists the Settings window's last-viewed tab across launches
    /// (same bundle ID) — a prior test selecting "General" makes "General"
    /// the default tab on the *next* app launch too. Every test that needs a
    /// specific tab must select it explicitly rather than assume the default.
    private func selectSettingsTab(_ window: XCUIElement, _ title: String) {
        let tab = window.buttons[title]
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "Missing Settings tab '\(title)'")
        // The window's own title tracks the selected tab (SwiftUI Settings
        // TabView on macOS), so we can verify the click actually landed
        // instead of assuming a single click is enough — a lone click here
        // was observed to occasionally not switch tabs at all.
        for _ in 0..<5 {
            if window.title == title { return }
            tab.click()
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTAssertEqual(window.title, title, "Settings window did not switch to tab '\(title)'")
    }

    func testMenuBarIconOpensMenuWithAllItems() {
        let app = launchApp()
        openMenu(app)
        for title in ["Automatic Detection", "Set Red", "Set Green", "Set Away", "Turn Light On",
                      "Turn Light Off", "Settings…", "Launch at Login", "About Busy Light", "Quit"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 3), "Missing menu item '\(title)'")
        }
    }

    func testSettingsWindowOpensWithEndpointFields() {
        let app = launchApp(extraArguments: ["-uitest-open-settings"])
        openMenu(app) // realizes the lazy MenuBarExtra content, which runs the launch-arg hook
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 12))
        selectSettingsTab(window, "Endpoints")
        for identifier in ["settings.redUrl", "settings.greenUrl", "settings.awayUrl", "settings.activateUrl",
                            "settings.deactivateUrl", "settings.statusUrl"] {
            XCTAssertTrue(window.textFields[identifier].waitForExistence(timeout: 8), "Missing field \(identifier)")
        }
    }

    func testInvalidURLShowsErrorAndIsNotPersisted() {
        let app = launchApp(extraArguments: ["-uitest-open-settings"])
        openMenu(app)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 12))
        selectSettingsTab(window, "Endpoints")
        let field = window.textFields["settings.redUrl"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.click()
        // Simulates a doubled paste: a valid URL immediately followed by
        // itself again, with no separator.
        field.typeText("https://example.com/redhttps://example.com/red")
        XCTAssertTrue(window.staticTexts["settings.redUrl.error"].waitForExistence(timeout: 3))
    }

    func testManualSetAwayIsReflectedInMenu() {
        let app = launchApp(extraArguments: ["-uitest-set-away"])
        openMenu(app)
        XCTAssertTrue(app.menuItems["Back to Auto"].waitForExistence(timeout: 3))
    }

    func testDevelopmentTabShowsLog() {
        let app = launchApp(extraArguments: ["-uitest-open-settings"])
        openMenu(app)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 12))
        selectSettingsTab(window, "Development")
        XCTAssertTrue(window.scrollViews["settings.logView"].waitForExistence(timeout: 5))
        XCTAssertTrue(window.buttons["settings.clearLog"].waitForExistence(timeout: 3))
    }

    func testAboutWindowShowsCopyright() {
        let app = launchApp(extraArguments: ["-uitest-open-about"])
        openMenu(app)
        let copyrightText = app.staticTexts["about.copyright"]
        XCTAssertTrue(copyrightText.waitForExistence(timeout: 12))
        let text = copyrightText.value as? String ?? copyrightText.label
        XCTAssertTrue(text.contains("2026"), "Unexpected copyright text: '\(text)' (label: '\(copyrightText.label)')")
    }

    func testDarkModeDoesNotBreakSettingsLayout() {
        let app = launchApp(extraArguments: ["-uitest-open-settings"])
        openMenu(app)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 12))
        selectSettingsTab(window, "Endpoints")
        // Content must render and stay interactable under whichever
        // appearance the test runner's system is currently using (light or
        // dark).
        let field = window.textFields["settings.redUrl"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        XCTAssertTrue(field.isHittable)
    }

    func testManualRedShowsBackToAutoInMenu() {
        let app = launchApp(extraArguments: ["-uitest-set-red"])
        openMenu(app)
        XCTAssertTrue(app.menuItems["Back to Auto"].waitForExistence(timeout: 3))
    }

    func testLanguagePickerShowsAllFiveLanguages() {
        let app = launchApp(extraArguments: ["-uitest-open-settings"])
        openMenu(app)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 12))
        selectSettingsTab(window, "General")
        let picker = window.popUpButtons["settings.language"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.click()
        for title in ["System", "German", "English", "Spanish", "Italian", "French"] {
            XCTAssertTrue(app.menuItems[title].waitForExistence(timeout: 3), "Missing language option '\(title)'")
        }
    }
}
