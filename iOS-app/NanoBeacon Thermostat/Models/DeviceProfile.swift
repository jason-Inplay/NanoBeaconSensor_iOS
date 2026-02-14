import Foundation

enum LocalNameSource: String, Codable, CaseIterable {
    case utf8
    case bdaddr
    case custID
}

/// Per-device settings profile for parsing and display.
struct DeviceProfile: Codable, Equatable, Identifiable {
    var id: String
    var localName: String
    var mac: String?

    var filterByLocalNameEnabled: Bool
    var localNameFilter: String

    var tempDataOffset: Int
    var tempDataLength: Int
    var vccDataOffset: Int
    var vccDataLength: Int
    var vccScale: Double?
    var gpioDataOffset: Int
    var gpioDataLength: Int
    var localNameSource: LocalNameSource
    var localNameDataLength: Int
    var importAdvSetId: Int?
    var importCompanyId: UInt16?
    var importRemainingPrefixHex: String?
    var importExpectedMinLen: Int?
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
        filterByLocalNameEnabled: Bool,
        localNameFilter: String,
        tempDataOffset: Int,
        tempDataLength: Int,
        vccDataOffset: Int,
        vccDataLength: Int,
        vccScale: Double?,
        gpioDataOffset: Int,
        gpioDataLength: Int,
        localNameSource: LocalNameSource,
        localNameDataLength: Int,
        importAdvSetId: Int? = nil,
        importCompanyId: UInt16? = nil,
        importRemainingPrefixHex: String? = nil,
        importExpectedMinLen: Int? = nil,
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
        self.filterByLocalNameEnabled = filterByLocalNameEnabled
        self.localNameFilter = localNameFilter
        self.tempDataOffset = tempDataOffset
        self.tempDataLength = tempDataLength
        self.vccDataOffset = vccDataOffset
        self.vccDataLength = vccDataLength
        self.vccScale = vccScale
        self.gpioDataOffset = gpioDataOffset
        self.gpioDataLength = gpioDataLength
        self.localNameSource = localNameSource
        self.localNameDataLength = localNameDataLength
        self.importAdvSetId = importAdvSetId
        self.importCompanyId = importCompanyId
        self.importRemainingPrefixHex = importRemainingPrefixHex
        self.importExpectedMinLen = importExpectedMinLen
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
            filterByLocalNameEnabled: false,
            localNameFilter: localName,
            tempDataOffset: 1,
            tempDataLength: 2,
            vccDataOffset: 0,
            vccDataLength: 1,
            vccScale: nil,
            gpioDataOffset: 0,
            gpioDataLength: 0,
            localNameSource: .utf8,
            localNameDataLength: 0,
            importAdvSetId: nil,
            importCompanyId: nil,
            importRemainingPrefixHex: nil,
            importExpectedMinLen: nil,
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
        filterByLocalNameEnabled = try container.decodeIfPresent(Bool.self, forKey: .filterByLocalNameEnabled) ?? false
        localNameFilter = try container.decodeIfPresent(String.self, forKey: .localNameFilter) ?? localName
        tempDataOffset = try container.decodeIfPresent(Int.self, forKey: .tempDataOffset) ?? 0
        tempDataLength = try container.decodeIfPresent(Int.self, forKey: .tempDataLength) ?? 0
        vccDataOffset = try container.decodeIfPresent(Int.self, forKey: .vccDataOffset) ?? 0
        vccDataLength = try container.decodeIfPresent(Int.self, forKey: .vccDataLength) ?? 1
        vccScale = try container.decodeIfPresent(Double.self, forKey: .vccScale)
        gpioDataOffset = try container.decodeIfPresent(Int.self, forKey: .gpioDataOffset) ?? 0
        gpioDataLength = try container.decodeIfPresent(Int.self, forKey: .gpioDataLength) ?? 0
        localNameSource = try container.decodeIfPresent(LocalNameSource.self, forKey: .localNameSource) ?? .utf8
        localNameDataLength = try container.decodeIfPresent(Int.self, forKey: .localNameDataLength) ?? 0
        importAdvSetId = try container.decodeIfPresent(Int.self, forKey: .importAdvSetId)
        importCompanyId = try container.decodeIfPresent(UInt16.self, forKey: .importCompanyId)
        importRemainingPrefixHex = try container.decodeIfPresent(String.self, forKey: .importRemainingPrefixHex)
        importExpectedMinLen = try container.decodeIfPresent(Int.self, forKey: .importExpectedMinLen)
        slope = try container.decodeIfPresent(Double.self, forKey: .slope) ?? 0.0078125
        temperatureOffset = try container.decodeIfPresent(Double.self, forKey: .temperatureOffset) ?? 0.0
        unit = try container.decodeIfPresent(TemperatureUnit.self, forKey: .unit) ?? .c
        tempEndianness = try container.decodeIfPresent(MacEndianness.self, forKey: .tempEndianness) ?? .little
        customName = try container.decodeIfPresent(String.self, forKey: .customName) ?? ""
        enableThresholdAlerts = try container.decodeIfPresent(Bool.self, forKey: .enableThresholdAlerts) ?? false
        lowThresholdEnabled = try container.decodeIfPresent(Bool.self, forKey: .lowThresholdEnabled) ?? false
        lowThresholdC = try container.decodeIfPresent(Double.self, forKey: .lowThresholdC) ?? 0.0
        highThresholdEnabled = try container.decodeIfPresent(Bool.self, forKey: .highThresholdEnabled) ?? false
        highThresholdC = try container.decodeIfPresent(Double.self, forKey: .highThresholdC) ?? 30.0
        alertCooldownSeconds = try container.decodeIfPresent(Int.self, forKey: .alertCooldownSeconds) ?? 300
    }
}
