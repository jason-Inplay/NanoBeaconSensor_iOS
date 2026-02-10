import XCTest
@testable import NanoBeacon_Thermostat

final class ThresholdTests: XCTestCase {
    func testViolationLowOnly() {
        var profile = DeviceProfile.default(id: "test", localName: "IN120")
        profile.lowThresholdEnabled = true
        profile.lowThresholdC = 10
        profile.highThresholdEnabled = false
        XCTAssertTrue(ThresholdEvaluator.isViolation(temperatureC: 5, profile: profile))
        XCTAssertFalse(ThresholdEvaluator.isViolation(temperatureC: 12, profile: profile))
    }

    func testViolationHighOnly() {
        var profile = DeviceProfile.default(id: "test", localName: "IN120")
        profile.highThresholdEnabled = true
        profile.highThresholdC = 30
        profile.lowThresholdEnabled = false
        XCTAssertTrue(ThresholdEvaluator.isViolation(temperatureC: 35, profile: profile))
        XCTAssertFalse(ThresholdEvaluator.isViolation(temperatureC: 25, profile: profile))
    }

    func testViolationDirection() {
        var profile = DeviceProfile.default(id: "test", localName: "IN120")
        profile.lowThresholdEnabled = true
        profile.lowThresholdC = 0
        profile.highThresholdEnabled = true
        profile.highThresholdC = 30
        XCTAssertEqual(ThresholdEvaluator.violationDirection(temperatureC: -1, profile: profile), .low)
        XCTAssertEqual(ThresholdEvaluator.violationDirection(temperatureC: 40, profile: profile), .high)
        XCTAssertNil(ThresholdEvaluator.violationDirection(temperatureC: 20, profile: profile))
    }
}
