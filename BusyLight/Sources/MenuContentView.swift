import SwiftUI

struct MenuContentView: View {
    @ObservedObject var appState: AppState
    @ObservedObject var localization = LocalizationManager.shared
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    private var statusKey: String {
        switch (appState.isBusy, appState.autoMode) {
        case (true, true): return "status.busy.auto"
        case (false, true): return "status.free.auto"
        case (true, false): return "status.busy.manual"
        case (false, false): return "status.free.manual"
        }
    }

    /// UI tests can't reliably click SwiftUI `MenuBarExtra` menu items —
    /// AppKit reports a degenerate zero-size AX frame for them, and NSMenu's
    /// tracking loop doesn't receive XCUITest's synthesized events either.
    /// These launch-argument hooks let tests drive app state and open
    /// windows directly instead, without any change to real app behavior.
    private func handleUITestLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-open-settings") { openSettings() }
        if args.contains("-uitest-open-about") { openWindow(id: "about") }
        if args.contains("-uitest-set-red") { appState.manualSetRed() }
        if args.contains("-uitest-set-away") { appState.manualSetAway() }
    }

    var body: some View {
        Group {
            Label(L(statusKey), systemImage: appState.isBusy ? "circle.fill" : "circle")
                .foregroundStyle(appState.isBusy ? .red : .green)

            if let error = appState.lastError {
                Text(String(format: L("status.error.prefix"), error))
                    .foregroundStyle(.secondary)
            }

            Divider()

            Toggle(L("menu.autoDetection"), isOn: Binding(
                get: { appState.autoMode },
                set: { appState.setAutoMode($0) }
            ))
            .accessibilityIdentifier("menu.autoDetection")

            Divider()

            Button(L("menu.setRed")) { appState.manualSetRed() }
                .accessibilityIdentifier("menu.setRed")
            Button(L("menu.setGreen")) { appState.manualSetGreen() }
                .accessibilityIdentifier("menu.setGreen")
            Button(L("menu.setAway")) { appState.manualSetAway() }
                .accessibilityIdentifier("menu.setAway")
            Button(L("menu.activate")) { appState.manualActivate() }
                .accessibilityIdentifier("menu.activate")
            Button(L("menu.deactivate")) { appState.manualDeactivate() }
                .accessibilityIdentifier("menu.deactivate")

            if !appState.autoMode {
                Button(L("menu.backToAuto")) { appState.backToAuto() }
                    .accessibilityIdentifier("menu.backToAuto")
            }

            Divider()

            Button(L("menu.settings")) { openSettings() }
                .accessibilityIdentifier("menu.settings")

            Toggle(L("menu.launchAtLogin"), isOn: Binding(
                get: { appState.settings.launchAtLogin },
                set: { appState.settings.launchAtLogin = $0 }
            ))
            .accessibilityIdentifier("menu.launchAtLogin")

            Button(L("menu.about")) { openWindow(id: "about") }
                .accessibilityIdentifier("menu.about")

            Divider()

            Button(L("menu.quit")) { NSApplication.shared.terminate(nil) }
                .accessibilityIdentifier("menu.quit")
        }
        .onAppear { handleUITestLaunchArguments() }
    }
}
