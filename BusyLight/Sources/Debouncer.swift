import Foundation

/// Asymmetric debounce: a raw state must hold stable for `delay` before it commits.
/// Any flip of the raw state before the delay elapses cancels the pending commit.
@MainActor
final class Debouncer {
    private var idleToBusyDelay: TimeInterval
    private var busyToIdleDelay: TimeInterval
    private var pendingTask: Task<Void, Never>?

    init(idleToBusyDelay: TimeInterval, busyToIdleDelay: TimeInterval) {
        self.idleToBusyDelay = idleToBusyDelay
        self.busyToIdleDelay = busyToIdleDelay
    }

    func updateDelays(idleToBusyDelay: TimeInterval, busyToIdleDelay: TimeInterval) {
        self.idleToBusyDelay = idleToBusyDelay
        self.busyToIdleDelay = busyToIdleDelay
    }

    /// Feed a raw (unfiltered) state change. `onCommit` fires once the state has
    /// held stable for the applicable delay. Calling this again before that
    /// cancels any pending commit for the previous raw state.
    func submit(rawBusy: Bool, onCommit: @escaping (Bool) -> Void) {
        pendingTask?.cancel()
        let delay = rawBusy ? idleToBusyDelay : busyToIdleDelay
        pendingTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.pendingTask = nil
            onCommit(rawBusy)
        }
    }

    func cancel() {
        pendingTask?.cancel()
        pendingTask = nil
    }
}
