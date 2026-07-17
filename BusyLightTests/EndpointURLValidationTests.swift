import XCTest
@testable import BusyLight

final class EndpointURLValidationTests: XCTestCase {
    func testEmptyURLIsValid() {
        XCTAssertTrue(EndpointConfig().isValidOrEmpty)
    }

    func testPlainHTTPAndHTTPSAreValid() {
        XCTAssertTrue(EndpointConfig.isValidHTTPURL("http://example.com/red"))
        XCTAssertTrue(EndpointConfig.isValidHTTPURL("https://example.com:8080/red"))
    }

    func testMissingSchemeIsInvalid() {
        XCTAssertFalse(EndpointConfig.isValidHTTPURL("example.com/red"))
    }

    func testNonHTTPSchemeIsInvalid() {
        XCTAssertFalse(EndpointConfig.isValidHTTPURL("ftp://example.com/red"))
    }

    func testDoublePastedURLIsInvalid() {
        // Simulates hitting Cmd+V twice into the same field.
        XCTAssertFalse(EndpointConfig.isValidHTTPURL("https://example.com/redhttps://example.com/red"))
    }

    func testWhitespaceOnlyIsInvalid() {
        XCTAssertFalse(EndpointConfig.isValidHTTPURL("   "))
    }
}
