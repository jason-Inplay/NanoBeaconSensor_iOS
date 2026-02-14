import XCTest
@testable import NanoBeacon_Thermostat

final class LogThrottlerTests: XCTestCase {
    func testShouldLogWithNoPrevious() {
        let now = Date()
        XCTAssertTrue(LogThrottler.shouldLog(lastLoggedAt: nil, now: now, interval: 10))
    }

    func testShouldLogRespectsInterval() {
        let now = Date()
        let last = now.addingTimeInterval(-5)
        XCTAssertFalse(LogThrottler.shouldLog(lastLoggedAt: last, now: now, interval: 10))
        let last2 = now.addingTimeInterval(-11)
        XCTAssertTrue(LogThrottler.shouldLog(lastLoggedAt: last2, now: now, interval: 10))
    }
}
