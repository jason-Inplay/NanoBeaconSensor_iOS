import Foundation

/// Per-device settings profile for parsing and display.
struct DeviceProfile: Codable, Equatable, Identifiable {
    var id: String
    var localName: String
    var mac: String?

    var filterByCompanyIdEnabled: Bool
    var companyIdHexString: String
    var filterByLocalNameEnabled: Bool
    var localNameFilter: String

    var tempDataOffset: Int
    var tempDataLength: Int
    var vccDataOffset: Int
    var slope: Double
    var temperatureOffset: Double
    var unit: TemperatureUnit
    var tempEndianness: MacEndianness

    var customName: String
    var enableThresholdAlerts: Bool
    var lowThresholdEnabled: Bool
    var lowThresholdC: Double
    var highThresholdEnabled: Bool
    var highThresholdC: Double
    var alertCooldownSeconds: Int

    init(
        id: String,
        localName: String,
        mac: String? = nil,
        filterByCompanyIdEnabled: Bool,
        companyIdHexString: String,
        filterByLocalNameEnabled: Bool,
        localNameFilter: String,
        tempDataOffset: Int,
        tempDataLength: Int,
        vccDataOffset: Int,
        slope: Double,
        temperatureOffset: Double,
        unit: TemperatureUnit,
        tempEndianness: MacEndianness,
        customName: String,
        enableThresholdAlerts: Bool,
        lowThresholdEnabled: Bool,
        lowThresholdC: Double,
        highThresholdEnabled: Bool,
        highThresholdC: Double,
        alertCooldownSeconds: Int
    ) {
        self.id = id
        self.localName = localName
        self.mac = mac
        self.filterByCompanyIdEnabled = filterByCompanyIdEnabled
        self.companyIdHexString = companyIdHexString
        self.filterByLocalNameEnabled = filterByLocalNameEnabled
        self.localNameFilter = localNameFilter
        self.tempDataOffset = tempDataOffset
        self.tempDataLength = tempDataLength
        self.vccDataOffset = vccDataOffset
        self.slope = slope
        self.temperatureOffset = temperatureOffset
        self.unit = unit
        self.tempEndianness = tempEndianness
        self.customName = customName
        self.enableThresholdAlerts = enableThresholdAlerts
        self.lowThresholdEnabled = lowThresholdEnabled
        self.lowThresholdC = lowThresholdC
        self.highThresholdEnabled = highThresholdEnabled
        self.highThresholdC = highThresholdC
        self.alertCooldownSeconds = alertCooldownSeconds
    }

    static func `default`(id: String, localName: String) -> DeviceProfile {
        DeviceProfile(
            id: id,
            localName: localName,
            mac: nil,
            filterByCompanyIdEnabled: true,
            companyIdHexString: "0505",
            filterByLocalNameEnabled: false,
            localNameFilter: localName,
            tempDataOffset: 1,
            tempDataLength: 2,
            vccDataOffset: 0,
            slope: 0.0078125,
            temperatureOffset: 0.0,
            unit: TemperatureUnit.c,
            tempEndianness: MacEndianness.little,
            customName: "",
            enableThresholdAlerts: false,
            lowThresholdEnabled: false,
            lowThresholdC: 0.0,
            highThresholdEnabled: false,
            highThresholdC: 30.0,
            alertCooldownSeconds: 300
        )
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        localName = try container.decode(String.self, forKey: .localName)
        mac = try container.decodeIfPresent(String.self, forKey: .mac)
        filterByCompanyIdEnabled = try container.decode(Bool.self, forKey: .filterByCompanyIdEnabled)
        companyIdHexString = try container.decode(String.self, forKey: .companyIdHexString)
        filterByLocalNameEnabled = try container.decode(Bool.self, forKey: .filterByLocalNameEnabled)
        localNameFilter = try container.decode(String.self, forKey: .localNameFilter)
        tempDataOffset = try container.decode(Int.self, forKey: .tempDataOffset)
        tempDataLength = try container.decode(Int.self, forKey: .tempDataLength)
        vccDataOffset = try container.decodeIfPresent(Int.self, forKey: .vccDataOffset) ?? 0
        slope = try container.decode(Double.self, forKey: .slope)
        temperatureOffset = try container.decode(Double.self, forKey: .temperatureOffset)
        unit = try container.decode(TemperatureUnit.self, forKey: .unit)
        tempEndianness = try container.decode(MacEndianness.self, forKey: .tempEndianness)
        customName = try container.decode(String.self, forKey: .customName)
        enableThresholdAlerts = try container.decode(Bool.self, forKey: .enableThresholdAlerts)
        lowThresholdEnabled = try container.decode(Bool.self, forKey: .lowThresholdEnabled)
        lowThresholdC = try container.decode(Double.self, forKey: .lowThresholdC)
        highThresholdEnabled = try container.decode(Bool.self, forKey: .highThresholdEnabled)
        highThresholdC = try container.decode(Double.self, forKey: .highThresholdC)
        alertCooldownSeconds = try container.decode(Int.self, forKey: .alertCooldownSeconds)
    }
}
