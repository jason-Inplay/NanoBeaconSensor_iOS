import Foundation

struct TemperatureLogRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var deviceId: String
    var mac: String?
    var timestamp: Date
    var temperatureC: Double
    var isViolation: Bool

    init(id: UUID = UUID(), deviceId: String, mac: String?, timestamp: Date, temperatureC: Double, isViolation: Bool) {
        self.id = id
        self.deviceId = deviceId
        self.mac = mac
        self.timestamp = timestamp
        self.temperatureC = temperatureC
        self.isViolation = isViolation
    }
}
