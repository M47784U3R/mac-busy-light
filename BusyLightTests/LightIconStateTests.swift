import XCTest
@testable import BusyLight

final class LightIconStateTests: XCTestCase {
    func testOffStatusIsGrayRegardlessOfColor() {
        let status = LightStatusResponse(status: "off", red: 255, green: 0, blue: 0)
        XCTAssertEqual(LightIconState.from(status), .gray)
    }

    func testOnWithRedIsRed() {
        let status = LightStatusResponse(status: "on", red: 255, green: 0, blue: 0)
        XCTAssertEqual(LightIconState.from(status), .red)
    }

    func testOnWithGreenIsGreen() {
        let status = LightStatusResponse(status: "on", red: 0, green: 255, blue: 0)
        XCTAssertEqual(LightIconState.from(status), .green)
    }

    func testOnWithBlueIsBlue() {
        let status = LightStatusResponse(status: "on", red: 0, green: 0, blue: 255)
        XCTAssertEqual(LightIconState.from(status), .blue)
    }

    func testOnWithNoColorIsUnknown() {
        let status = LightStatusResponse(status: "on", red: 0, green: 0, blue: 0)
        XCTAssertEqual(LightIconState.from(status), .unknown)
    }

    func testNilStatusIsUnknown() {
        XCTAssertEqual(LightIconState.from(nil), .unknown)
    }

    func testDecodesStreamDeckStyleJSON() throws {
        let json = #"{"status":"on","red":255,"green":0,"blue":0}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(LightStatusResponse.self, from: json)
        XCTAssertEqual(decoded.status, "on")
        XCTAssertEqual(decoded.red, 255)
    }
}
