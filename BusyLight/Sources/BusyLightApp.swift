import SwiftUI

@main
struct BusyLightApp: App {
    @StateObject private var appState = AppState()

    init() {
        let override = UserDefaults.standard.string(forKey: "languageOverride") ?? "system"
        LocalizationManager.shared.override = override

        // Menu bar apps are easy to accidentally launch twice (e.g. once
        // from Xcode, once from /Applications) — two instances would each
        // register their own status item and fight over the mic monitor.
        // `exit(0)` (not `NSApp.terminate`) because NSApplication isn't
        // fully set up yet this early in App.init() — calling AppKit APIs
        // here can crash (see the activation-policy fix above).
        let bundleID = Bundle.main.bundleIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID ?? "")
        if others.contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(appState: appState)
        } label: {
            // MenuBarExtra's content closure is lazy (built only once the
            // menu is first opened) but the label is rendered immediately at
            // launch — start monitoring here so it runs from app launch, not
            // from the user's first menu click.
            Image(nsImage: statusImage)
                .onAppear {
                    // LSUIElement in Info.plist can be ignored by a stale
                    // LaunchServices registration left over from an earlier
                    // build at the same bundle path (shows a Dock icon
                    // despite the plist being correct) — set it again here,
                    // once AppKit is actually up (NSApp isn't ready in
                    // App.init(), calling it there crashes at launch).
                    NSApp.setActivationPolicy(.accessory)
                    appState.start()
                }
        }

        Window(L("about.title"), id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView(appState: appState)
        }
    }

    private var statusColor: NSColor {
        switch appState.iconState {
        case .red: return .systemRed
        case .green: return .systemGreen
        case .blue: return .systemBlue
        case .gray: return .systemGray
        case .unknown: return appState.isBusy ? .systemRed : .systemGreen
        }
    }

    /// Menu bar images render as monochrome "template" images by default —
    /// SwiftUI's `.foregroundStyle` doesn't override that for a
    /// `MenuBarExtra` label. Building a non-template `NSImage` directly is
    /// the only way to get an actual colored dot in the menu bar.
    private var statusImage: NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [statusColor]))
        let image = NSImage(systemSymbolName: "lightbulb.fill", accessibilityDescription: "Busy Light")?
            .withSymbolConfiguration(config) ?? NSImage()
        image.isTemplate = false
        return image
    }
}
