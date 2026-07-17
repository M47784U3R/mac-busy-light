import XCTest
@testable import BusyLight

/// Integration tests: wire MicMonitor -> Debouncer -> LightController through
/// the real AppState, using a fake mic source and a mocked HTTP session.
@MainActor
final class AppStateIntegrationTests: XCTestCase {
    override func setUp() { MockURLProtocol.reset() }
    override func tearDown() { MockURLProtocol.reset() }

    private func makeAppState() -> (AppState, MicMonitor) {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        settings.redEndpoint = EndpointConfig(url: "https://example.com/red")
        settings.greenEndpoint = EndpointConfig(url: "https://example.com/green")
        settings.idleToBusyDelay = 0.02
        settings.busyToIdleDelay = 0.02
        let micMonitor = MicMonitor()
        let lightController = LightController(session: MockURLProtocol.makeSession())
        let appState = AppState(settings: settings, micMonitor: micMonitor, lightController: lightController)
        return (appState, micMonitor)
    }

    func testMicBusyTriggersRedAfterDebounce() async {
        let (appState, micMonitor) = makeAppState()
        micMonitor.onChange?(true)
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(appState.isBusy)
        XCTAssertTrue(MockURLProtocol.requestsSeen.contains { $0.url?.path == "/red" })
    }

    func testManualOverrideIgnoresMicChanges() async {
        let (appState, micMonitor) = makeAppState()
        appState.manualSetGreen()
        try? await Task.sleep(nanoseconds: 50_000_000)
        MockURLProtocol.requestsSeen = []

        micMonitor.onChange?(true) // should be ignored: manual has priority
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertFalse(appState.isBusy)
        XCTAssertTrue(MockURLProtocol.requestsSeen.isEmpty)
    }

    func testManualSetAwayTriggersAwayEndpointAndClearsBusy() async {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        settings.awayEndpoint = EndpointConfig(url: "https://example.com/away")
        let lightController = LightController(session: MockURLProtocol.makeSession())
        let appState = AppState(settings: settings, micMonitor: MicMonitor(), lightController: lightController)

        appState.manualSetAway()
        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertFalse(appState.isBusy)
        XCTAssertFalse(appState.autoMode)
        XCTAssertTrue(MockURLProtocol.requestsSeen.contains { $0.url?.path == "/away" })
    }

    func testBackToAutoReconcilesImmediately() async {
        let (appState, _) = makeAppState()
        appState.manualSetRed()
        try? await Task.sleep(nanoseconds: 50_000_000)

        appState.backToAuto()
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(appState.autoMode)
    }

    func testStatusPollingUpdatesIconState() async {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        settings.statusEndpoint = EndpointConfig(url: "https://example.com/status", method: "GET")
        settings.statusPollInterval = 10 // long enough that only the immediate poll fires
        let lightController = LightController(session: MockURLProtocol.makeSession())
        MockURLProtocol.handler = { _ in
            (200, #"{"status":"on","red":0,"green":255,"blue":0}"#.data(using: .utf8)!)
        }
        let appState = AppState(settings: settings, micMonitor: MicMonitor(), lightController: lightController)

        appState.start()
        try? await Task.sleep(nanoseconds: 100_000_000)
        appState.stop()

        XCTAssertEqual(appState.iconState, .green)
    }

    func testStatusRefreshAfterManualCommandPicksUpOffState() async {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        settings.redEndpoint = EndpointConfig(url: "https://example.com/red")
        settings.statusEndpoint = EndpointConfig(url: "https://example.com/status", method: "GET")
        settings.statusPollInterval = 0 // disable background polling; only manual-triggered refresh should fire
        let lightController = LightController(session: MockURLProtocol.makeSession())
        MockURLProtocol.handler = { _ in
            (200, #"{"status":"off"}"#.data(using: .utf8)!)
        }
        let appState = AppState(settings: settings, micMonitor: MicMonitor(), lightController: lightController)

        appState.manualSetRed()
        try? await Task.sleep(nanoseconds: 1_200_000_000)

        XCTAssertEqual(appState.iconState, .gray)
    }
}
