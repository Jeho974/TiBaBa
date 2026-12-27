import XCTest
final class LaunchUITests: XCTestCase { func testLaunch() { let a = XCUIApplication(); a.launch(); XCTAssertTrue(a.wait(for: .runningForeground, timeout: 30)) } }
