import Foundation

struct ThresholdEvaluator {
    static func isViolation(temperatureC: Double, profile: DeviceProfile) -> Bool {
        let lowViolated = profile.lowThresholdEnabled && temperatureC < profile.lowThresholdC
        let highViolated = profile.highThresholdEnabled && temperatureC > profile.highThresholdC
        return lowViolated || highViolated
    }

    static func violationDirection(temperatureC: Double, profile: DeviceProfile) -> ThresholdDirection? {
        if profile.lowThresholdEnabled && temperatureC < profile.lowThresholdC {
            return .low
        }
        if profile.highThresholdEnabled && temperatureC > profile.highThresholdC {
            return .high
        }
        return nil
    }
}

enum ThresholdDirection: String {
    case low
    case high
}

struct LogThrottler {
    static func shouldLog(lastLoggedAt: Date?, now: Date, interval: TimeInterval) -> Bool {
        guard interval > 0 else { return true }
        guard let lastLoggedAt else { return true }
        return now.timeIntervalSince(lastLoggedAt) >= interval
    }
}
