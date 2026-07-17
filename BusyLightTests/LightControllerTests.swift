import XCTest
@testable import BusyLight

@MainActor
final class LightControllerTests: XCTestCase {
    override func setUp() { MockURLProtocol.reset() }
    override func tearDown() { MockURLProtocol.reset() }

    func testSkipsEmptyURL() async {
        let controller = LightController(session: MockURLProtocol.makeSession())
        let ok = await controller.triggerAndWait(.red, config: EndpointConfig())
        XCTAssertFalse(ok)
        XCTAssertEqual(MockURLProtocol.requestsSeen.count, 0)
    }

    func testSendsConfiguredMethodAndBody() async {
        let controller = LightController(session: MockURLProtocol.makeSession())
        let config = EndpointConfig(url: "https://example.com/red", method: "PUT", body: "on")
        let ok = await controller.triggerAndWait(.red, config: config)
        XCTAssertTrue(ok)
        XCTAssertEqual(MockURLProtocol.requestsSeen.count, 1)
        XCTAssertEqual(MockURLProtocol.requestsSeen.first?.httpMethod, "PUT")
    }

    func testRetriesOnFailureThenSucceeds() async {
        MockURLProtocol.failCount = 2
        let controller = LightController(maxRetries: 2, session: MockURLProtocol.makeSession())
        let config = EndpointConfig(url: "https://example.com/red")
        let ok = await controller.triggerAndWait(.red, config: config)
        XCTAssertTrue(ok)
        XCTAssertEqual(MockURLProtocol.requestsSeen.count, 3)
    }

    func testGivesUpAfterMaxRetriesAndReportsError() async {
        MockURLProtocol.failCount = 99
        let controller = LightController(maxRetries: 1, session: MockURLProtocol.makeSession())
        var reportedError: String?
        controller.onError = { reportedError = $0 }
        let config = EndpointConfig(url: "https://example.com/red")
        let ok = await controller.triggerAndWait(.red, config: config)
        XCTAssertFalse(ok)
        XCTAssertEqual(MockURLProtocol.requestsSeen.count, 2) // initial + 1 retry
        XCTAssertNotNil(reportedError)
    }

    func testFetchStatusDecodesJSONBody() async {
        MockURLProtocol.handler = { _ in
            (200, #"{"status":"on","red":255,"green":0,"blue":0}"#.data(using: .utf8)!)
        }
        let controller = LightController(session: MockURLProtocol.makeSession())
        let status = await controller.fetchStatus(config: EndpointConfig(url: "https://example.com/status", method: "GET"))
        XCTAssertEqual(status?.status, "on")
        XCTAssertEqual(status?.red, 255)
        XCTAssertEqual(MockURLProtocol.requestsSeen.first?.httpMethod, "GET")
    }

    func testFetchStatusReturnsNilOnEmptyURL() async {
        let controller = LightController(session: MockURLProtocol.makeSession())
        let status = await controller.fetchStatus(config: EndpointConfig())
        XCTAssertNil(status)
    }

    func testFetchStatusReturnsNilOnMalformedJSON() async {
        MockURLProtocol.handler = { _ in (200, "not json".data(using: .utf8)!) }
        let controller = LightController(session: MockURLProtocol.makeSession())
        let status = await controller.fetchStatus(config: EndpointConfig(url: "https://example.com/status"))
        XCTAssertNil(status)
    }
}
