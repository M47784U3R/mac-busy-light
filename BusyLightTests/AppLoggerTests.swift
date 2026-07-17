import XCTest
@testable import BusyLight

@MainActor
final class AppLoggerTests: XCTestCase {
    func testLogAppendsEntry() {
        let logger = AppLogger()
        logger.log("hello")
        XCTAssertEqual(logger.entries.count, 1)
        XCTAssertTrue(logger.entries[0].hasSuffix("hello"))
    }

    func testClearRemovesAllEntries() {
        let logger = AppLogger()
        logger.log("one")
        logger.log("two")
        logger.clear()
        XCTAssertTrue(logger.entries.isEmpty)
    }

    func testEntriesAreCappedAtMaxCount() {
        let logger = AppLogger()
        for i in 0..<600 {
            logger.log("entry \(i)")
        }
        XCTAssertEqual(logger.entries.count, 500)
        XCTAssertTrue(logger.entries.last?.hasSuffix("entry 599") ?? false)
    }
}
