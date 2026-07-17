import XCTest
@testable import BusyLight

@MainActor
final class DebouncerTests: XCTestCase {
    func testCommitsAfterDelayElapses() async {
        let debouncer = Debouncer(idleToBusyDelay: 0.05, busyToIdleDelay: 0.05)
        let expectation = expectation(description: "commit")
        var committed: Bool?
        debouncer.submit(rawBusy: true) { value in
            committed = value
            expectation.fulfill()
        }
        await fulfillment(of: [expectation], timeout: 1)
        XCTAssertEqual(committed, true)
    }

    func testCancelsWhenRawStateFlipsBackBeforeDelay() async {
        let debouncer = Debouncer(idleToBusyDelay: 0.2, busyToIdleDelay: 0.2)
        var commitCount = 0
        debouncer.submit(rawBusy: true) { _ in commitCount += 1 }
        try? await Task.sleep(nanoseconds: 50_000_000)
        debouncer.submit(rawBusy: false) { _ in commitCount += 1 }
        try? await Task.sleep(nanoseconds: 400_000_000)
        // Only the second (false) submission should have committed, exactly once.
        XCTAssertEqual(commitCount, 1)
    }

    func testUsesAsymmetricDelays() async {
        let debouncer = Debouncer(idleToBusyDelay: 0.05, busyToIdleDelay: 0.3)
        let busyExpectation = expectation(description: "busy commit")
        let start = Date()
        var busyElapsed: TimeInterval = 0
        debouncer.submit(rawBusy: true) { _ in
            busyElapsed = Date().timeIntervalSince(start)
            busyExpectation.fulfill()
        }
        await fulfillment(of: [busyExpectation], timeout: 1)
        XCTAssertLessThan(busyElapsed, 0.3)
    }
}
