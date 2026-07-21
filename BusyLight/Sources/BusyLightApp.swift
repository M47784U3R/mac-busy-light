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
        case .blue: return .systemYellow // "away"
        case .gray: return .systemGray
        case .unknown: return appState.isBusy ? .systemRed : .systemGreen
        }
    }

    /// Draws a rectangular "ON AIR" studio-light badge instead of using an SF
    /// Symbol — menu bar images render as monochrome "template" images by
    /// default and SwiftUI's `.foregroundStyle` can't override that, so this
    /// paints a real colored badge directly.
    private var statusImage: NSImage {
        let size = NSSize(width: 46, height: 18)
        let image = NSImage(size: size)
        image.lockFocus()
        let rect = NSRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
        statusColor.setFill()
        NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3).fill()
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9, weight: .bold),
            .foregroundColor: textColor(on: statusColor),
            .paragraphStyle: paragraph
        ]
        let text = "ON AIR" as NSString
        let textHeight = text.size(withAttributes: attrs).height
        text.draw(in: NSRect(x: 0, y: (size.height - textHeight) / 2, width: size.width, height: textHeight), withAttributes: attrs)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    /// Picks readable text color for a badge background — dark text on light
    /// backgrounds (e.g. yellow), light text on dark ones (e.g. red/gray).
    private func textColor(on background: NSColor) -> NSColor {
        let rgb = background.usingColorSpace(.deviceRGB) ?? .white
        let luminance = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return luminance > 0.6 ? .black : .white
    }
}
