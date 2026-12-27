import XCTest
@testable import TiBaBaCore
final class SmokeTests: XCTestCase { func testVersion() { XCTAssertEqual(TiBaBaCore.version, "1.0.0") } }
