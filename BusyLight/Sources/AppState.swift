import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published private(set) var isBusy: Bool = false
    @Published var autoMode: Bool = true
    @Published private(set) var lastError: String?
    @Published private(set) var iconState: LightIconState = .unknown

    let settings: SettingsStore
    private let micMonitor: MicMonitor
    private let debouncer: Debouncer
    private let lightController: LightController
    private var statusPollTask: Task<Void, Never>?

    init(
        settings: SettingsStore = SettingsStore(),
        micMonitor: MicMonitor = MicMonitor(),
        lightController: LightController = LightController()
    ) {
        self.settings = settings
        self.micMonitor = micMonitor
        self.lightController = lightController
        self.debouncer = Debouncer(
            idleToBusyDelay: settings.idleToBusyDelay,
            busyToIdleDelay: settings.busyToIdleDelay
        )

        micMonitor.onChange = { [weak self] rawBusy in
            self?.handleRawMicChange(rawBusy)
        }
        lightController.onError = { [weak self] message in
            self?.lastError = message
        }
    }

    func start() {
        micMonitor.start()
        startStatusPolling()
    }

    func stop() {
        micMonitor.stop()
        debouncer.cancel()
        statusPollTask?.cancel()
    }

    func restartStatusPolling() {
        startStatusPolling()
    }

    private func startStatusPolling() {
        statusPollTask?.cancel()
        statusPollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshStatus()
                guard let interval = self?.settings.statusPollInterval, interval > 0 else { return }
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func refreshStatus() async {
        let status = await lightController.fetchStatus(config: settings.statusEndpoint)
        iconState = LightIconState.from(status)
    }

    /// Fired after a command is sent so the icon catches up with the light's
    /// real state without waiting for the next poll cycle.
    private func scheduleStatusRefresh(after delay: TimeInterval = 1.0) {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            await self?.refreshStatus()
        }
    }

    func updateDebounceDelays() {
        debouncer.updateDelays(
            idleToBusyDelay: settings.idleToBusyDelay,
            busyToIdleDelay: settings.busyToIdleDelay
        )
    }

    // MARK: - Auto mode

    private func handleRawMicChange(_ rawBusy: Bool) {
        guard autoMode else { return } // manual override has priority
        debouncer.submit(rawBusy: rawBusy) { [weak self] committedBusy in
            self?.applyAuto(busy: committedBusy)
        }
    }

    private func applyAuto(busy: Bool) {
        isBusy = busy
        lightController.trigger(busy ? .red : .green, config: busy ? settings.redEndpoint : settings.greenEndpoint)
        scheduleStatusRefresh()
    }

    func setAutoMode(_ enabled: Bool) {
        autoMode = enabled
        if enabled {
            reconcile()
        } else {
            debouncer.cancel()
        }
    }

    /// Re-evaluate against the current real mic state, bypassing debounce —
    /// used when re-entering auto mode so the light snaps to truth immediately.
    private func reconcile() {
        let rawBusy = MicMonitor.inputDeviceIDs().contains { MicMonitor.isRunningSomewhere($0) }
        applyAuto(busy: rawBusy)
    }

    // MARK: - Manual mode

    func manualSetRed() {
        autoMode = false
        debouncer.cancel()
        isBusy = true
        lightController.trigger(.red, config: settings.redEndpoint)
        scheduleStatusRefresh()
    }

    func manualSetGreen() {
        autoMode = false
        debouncer.cancel()
        isBusy = false
        lightController.trigger(.green, config: settings.greenEndpoint)
        scheduleStatusRefresh()
    }

    func manualSetAway() {
        autoMode = false
        debouncer.cancel()
        isBusy = false
        lightController.trigger(.away, config: settings.awayEndpoint)
        scheduleStatusRefresh()
    }

    func manualActivate() {
        autoMode = false
        lightController.trigger(.activate, config: settings.activateEndpoint)
        scheduleStatusRefresh()
    }

    func manualDeactivate() {
        autoMode = false
        lightController.trigger(.deactivate, config: settings.deactivateEndpoint)
        scheduleStatusRefresh()
    }

    func backToAuto() {
        setAutoMode(true)
    }
}
