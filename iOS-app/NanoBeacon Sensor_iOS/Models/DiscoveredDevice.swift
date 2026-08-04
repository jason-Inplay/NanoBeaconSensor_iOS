import Foundation

struct DiscoveredDevice: Identifiable, Equatable, Hashable {
    let id: String
    let deviceKey: String
    let uuid: String
    var mac: String?
    var advertisedLocalName: String?
    var advertisedName: String?
    var customName: String?
    var displayName: String
    var companyIds: Set<UInt16>
    var rawAdvHex: String?
    var manufacturerSummary: String?
    var temperatureC: Double?
    var rssi: Int
    var firstSeenAt: Date
    var lastSeen: Date
    var isViolation: Bool
    var isConnected: Bool
    var manufacturerDataLength: Int?
    var payloadLength: Int?
    var companyId: UInt16?
    var batteryVoltage: Double?
    var gpioStateHigh: Bool?
    var gpioLastUpdated: Date?
    var companyMatch: Bool?
    var manufacturerData: Data?
    var filteredReason: String? = nil

    func hash(into hasher: inout Hasher) {
        hasher.combine(deviceKey)
    }
}
