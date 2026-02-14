import Foundation

/// Live in-memory state for a device observed via BLE advertisements.
struct LiveDeviceState: Equatable {
    var deviceKey: String
    var lastSeen: Date
    var temperatureC: Double?
    var batteryVoltage: Double?
    var gpioStateHigh: Bool?
    var gpioLastUpdated: Date?
    var rssi: Int
    var companyId: UInt16?
    var companyMatch: Bool
}
