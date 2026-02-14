import Foundation
import os

enum StartupProfiler {
    private static let logger = Logger(subsystem: "com.inplaytech.nanobeaconthermostat", category: "Startup")
    private static let start = CFAbsoluteTimeGetCurrent()

    static func mark(_ label: String) {
        let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000
        logger.info("[Startup] \(label, privacy: .public) @ \(elapsed, privacy: .public)ms")
    }
}
