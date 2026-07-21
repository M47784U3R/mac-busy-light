import SwiftUI

struct SettingsView: View {
    let appState: AppState
    @ObservedObject var settings: SettingsStore
    @ObservedObject var localization = LocalizationManager.shared
    @ObservedObject var logger = AppLogger.shared

    init(appState: AppState) {
        self.appState = appState
        self.settings = appState.settings
    }

    var body: some View {
        TabView {
            endpointsTab
                .tabItem { Text(L("settings.endpoints")) }
            generalTab
                .tabItem { Text(L("settings.general")) }
            developmentTab
                .tabItem { Text(L("settings.development")) }
        }
        .padding()
        .frame(width: 460, height: 420)
        .background(WindowFrontifier())
    }

    private var endpointsTab: some View {
        Form {
            endpointSection(titleKey: "settings.redUrl", identifier: "settings.redUrl", config: $settings.redEndpoint)
            endpointSection(titleKey: "settings.greenUrl", identifier: "settings.greenUrl", config: $settings.greenEndpoint)
            endpointSection(titleKey: "settings.awayUrl", identifier: "settings.awayUrl", config: $settings.awayEndpoint)
            endpointSection(titleKey: "settings.activateUrl", identifier: "settings.activateUrl", config: $settings.activateEndpoint)
            endpointSection(titleKey: "settings.deactivateUrl", identifier: "settings.deactivateUrl", config: $settings.deactivateEndpoint)
            endpointSection(titleKey: "settings.statusUrl", identifier: "settings.statusUrl", config: $settings.statusEndpoint)
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func endpointSection(titleKey: String, identifier: String, config: Binding<EndpointConfig>) -> some View {
        Section(L(titleKey)) {
            ValidatedURLField(titleKey: titleKey, identifier: identifier, url: config.url)
            Picker(L("settings.method"), selection: config.method) {
                Text("POST").tag("POST")
                Text("GET").tag("GET")
                Text("PUT").tag("PUT")
            }
            TextField(L("settings.body"), text: config.body)
        }
    }

    private var generalTab: some View {
        Form {
            Section(L("settings.debounce")) {
                HStack {
                    Text(L("settings.redDelay"))
                    Spacer()
                    TextField("", value: $settings.idleToBusyDelay, format: .number)
                        .frame(width: 60)
                        .onChange(of: appState.settings.idleToBusyDelay) { _, _ in appState.updateDebounceDelays() }
                }
                HStack {
                    Text(L("settings.greenDelay"))
                    Spacer()
                    TextField("", value: $settings.busyToIdleDelay, format: .number)
                        .frame(width: 60)
                        .onChange(of: appState.settings.busyToIdleDelay) { _, _ in appState.updateDebounceDelays() }
                }
            }
            Section(L("settings.polling")) {
                HStack {
                    Text(L("settings.pollInterval"))
                    Spacer()
                    TextField("", value: $settings.statusPollInterval, format: .number)
                        .frame(width: 60)
                        .onChange(of: settings.statusPollInterval) { _, _ in appState.restartStatusPolling() }
                }
            }
            Section(L("settings.general")) {
                Toggle(L("menu.launchAtLogin"), isOn: $settings.launchAtLogin)
                Picker(L("settings.language"), selection: Binding(
                    get: { appState.settings.languageOverride },
                    set: {
                        appState.settings.languageOverride = $0
                        localization.override = $0
                    }
                )) {
                    ForEach(AppLanguage.allCases) { lang in
                        Text(L(lang.displayKey))
                            .tag(lang.rawValue)
                            .accessibilityIdentifier("language.\(lang.rawValue)")
                    }
                }
                .accessibilityIdentifier("settings.language")
            }
        }
        .formStyle(.grouped)
    }

    private var developmentTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L("settings.log"))
                    .font(.headline)
                Spacer()
                Button(L("settings.clearLog")) { logger.clear() }
                    .accessibilityIdentifier("settings.clearLog")
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(logger.entries.enumerated()), id: \.offset) { _, entry in
                        Text(entry)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityIdentifier("settings.logView")
            .border(Color.secondary.opacity(0.3))
        }
    }
}

/// As a menu bar (.accessory) app, the Settings window can otherwise open
/// behind other apps' windows instead of on top — bump its level and
/// activate the app once the window exists.
private struct WindowFrontifier: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.level = .floating
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// Shows what the user typed immediately (so partial input while typing
/// isn't reverted), but only writes into the bound settings value — and thus
/// only ever persists — once the text parses as a valid http(s) URL. Guards
/// against e.g. a URL accidentally getting pasted twice into the same field.
private struct ValidatedURLField: View {
    let titleKey: String
    let identifier: String
    @Binding var url: String

    @State private var draft: String = ""
    @State private var isInvalid: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField(L(titleKey), text: $draft)
                .accessibilityIdentifier(identifier)
                .onAppear { draft = url }
                .onChange(of: draft) { _, newValue in validate(newValue) }
            if isInvalid {
                Text(L("settings.invalidUrl"))
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("\(identifier).error")
            }
        }
    }

    private func validate(_ value: String) {
        if value.isEmpty || EndpointConfig.isValidHTTPURL(value) {
            isInvalid = false
            url = value
        } else {
            isInvalid = true
        }
    }
}
