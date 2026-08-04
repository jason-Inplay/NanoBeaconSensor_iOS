import Foundation
import os

struct SavedSensor: Codable, Equatable, Identifiable {
    var id: String
    var expectedLocalName: String
    var displayName: String?
    var configFileName: String
    var expectedBdAddress: String?
    var isBDProvisioned: Bool
    var bdMatchEndianness: BDEndianness?
    var tempOffset: Int?
    var tempLen: Int?
    var vccOffset: Int?
    var vccLen: Int?
    var gpioOffset: Int?
    var gpioLen: Int?
    let createdAt: Date

    init(id: String, expectedLocalName: String, displayName: String?, configFileName: String, expectedBdAddress: String? = nil, isBDProvisioned: Bool = false, bdMatchEndianness: BDEndianness? = nil, tempOffset: Int?, tempLen: Int?, vccOffset: Int?, vccLen: Int?, gpioOffset: Int?, gpioLen: Int?, createdAt: Date) {
        self.id = id
        self.expectedLocalName = expectedLocalName
        self.displayName = displayName
        self.configFileName = configFileName
        self.expectedBdAddress = expectedBdAddress
        self.isBDProvisioned = isBDProvisioned
        self.bdMatchEndianness = bdMatchEndianness
        self.tempOffset = tempOffset
        self.tempLen = tempLen
        self.vccOffset = vccOffset
        self.vccLen = vccLen
        self.gpioOffset = gpioOffset
        self.gpioLen = gpioLen
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        expectedLocalName = try container.decodeIfPresent(String.self, forKey: .expectedLocalName) ?? id
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        configFileName = try container.decodeIfPresent(String.self, forKey: .configFileName) ?? "Legacy"
        expectedBdAddress = try container.decodeIfPresent(String.self, forKey: .expectedBdAddress)
        isBDProvisioned = try container.decodeIfPresent(Bool.self, forKey: .isBDProvisioned) ?? false
        bdMatchEndianness = try container.decodeIfPresent(BDEndianness.self, forKey: .bdMatchEndianness)
        tempOffset = try container.decodeIfPresent(Int.self, forKey: .tempOffset)
        tempLen = try container.decodeIfPresent(Int.self, forKey: .tempLen)
        vccOffset = try container.decodeIfPresent(Int.self, forKey: .vccOffset)
        vccLen = try container.decodeIfPresent(Int.self, forKey: .vccLen)
        gpioOffset = try container.decodeIfPresent(Int.self, forKey: .gpioOffset)
        gpioLen = try container.decodeIfPresent(Int.self, forKey: .gpioLen)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
    }
}

/// Persists the list of user-added sensors (profile keys).
@MainActor
final class AddedSensorsStore: ObservableObject {
    @Published private(set) var sensors: [SavedSensor] = []
    var sensorKeys: [String] { sensors.map(\.id) }

    private let defaults: UserDefaults
    private let storageKey = "NanoBeaconThermostat.AddedSensors"
    private let logger = Logger(subsystem: "com.inplaytech.nanobeaconthermostat", category: "AddedSensors")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        StartupProfiler.mark("AddedSensorsStore init start")
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([SavedSensor].self, from: data) {
            sensors = decoded
        } else if let data = defaults.data(forKey: storageKey),
                  let legacyKeys = try? JSONDecoder().decode([String].self, from: data) {
            sensors = legacyKeys.map {
                SavedSensor(
                    id: $0,
                    expectedLocalName: $0,
                    displayName: nil,
                    configFileName: "Legacy",
                    expectedBdAddress: nil,
                    isBDProvisioned: false,
                    bdMatchEndianness: nil,
                    tempOffset: nil,
                    tempLen: nil,
                    vccOffset: nil,
                    vccLen: nil,
                    gpioOffset: nil,
                    gpioLen: nil,
                    createdAt: Date()
                )
            }
        }
      logger.info("Loaded added sensors: \(self.sensors.count, privacy: .public)")
      StartupProfiler.mark("AddedSensorsStore init end")
    }

    func isAdded(_ key: String) -> Bool {
        sensors.contains(where: { $0.id == key })
    }

    func add(_ key: String) {
        guard !isAdded(key) else { return }
        sensors.append(
            SavedSensor(
                id: key,
                expectedLocalName: key,
                displayName: nil,
                configFileName: "Manual",
                expectedBdAddress: nil,
                isBDProvisioned: false,
                bdMatchEndianness: nil,
                tempOffset: nil,
                tempLen: nil,
                vccOffset: nil,
                vccLen: nil,
                gpioOffset: nil,
                gpioLen: nil,
                createdAt: Date()
            )
        )
        persist()
    }

func addOrUpdate(_ sensor: SavedSensor) {
    if let bd = sensor.expectedBdAddress,
       let normalized = BLEParser.normalizeBdAddress(input: bd),
       let index = sensors.firstIndex(where: { BLEParser.normalizeBdAddress(input: $0.expectedBdAddress ?? "") == normalized }) {
        var replacement = sensor
        replacement.id = sensors[index].id
        replacement.expectedBdAddress = BLEParser.formatBdAddress(normalized: normalized)
        sensors[index] = replacement
        persist()
        return
    }

    var normalizedSensor = sensor
    if let bd = sensor.expectedBdAddress,
       let normalized = BLEParser.normalizeBdAddress(input: bd) {
        normalizedSensor.expectedBdAddress = BLEParser.formatBdAddress(normalized: normalized)
    }

    if let index = sensors.firstIndex(where: { $0.id == sensor.id }) {
        sensors[index] = normalizedSensor
    } else {
        sensors.append(normalizedSensor)
    }
    persist()
}

func sensor(matchingExpectedBdAddress bdAddress: String) -> SavedSensor? {

        guard let normalized = BLEParser.normalizeBdAddress(input: bdAddress) else { return nil }
        return sensors.first(where: { BLEParser.normalizeBdAddress(input: $0.expectedBdAddress ?? "") == normalized })
    }

    func sensor(for key: String) -> SavedSensor? {
        sensors.first(where: { $0.id == key })
    }

    func remove(_ key: String) {
        sensors.removeAll { $0.id == key }
        persist()
    }

    func migrateKey(from oldKey: String, to newKey: String) {
        guard oldKey != newKey else { return }
        guard let index = sensors.firstIndex(where: { $0.id == oldKey }) else { return }
        var migrated = sensors[index]
        migrated = SavedSensor(
            id: newKey,
            expectedLocalName: migrated.expectedLocalName,
            displayName: migrated.displayName,
            configFileName: migrated.configFileName,
            expectedBdAddress: migrated.expectedBdAddress,
            isBDProvisioned: migrated.isBDProvisioned,
            bdMatchEndianness: migrated.bdMatchEndianness,
            tempOffset: migrated.tempOffset,
            tempLen: migrated.tempLen,
            vccOffset: migrated.vccOffset,
            vccLen: migrated.vccLen,
            gpioOffset: migrated.gpioOffset,
            gpioLen: migrated.gpioLen,
            createdAt: migrated.createdAt
        )
        sensors.removeAll { $0.id == oldKey }
        if !sensors.contains(where: { $0.id == newKey }) {
            sensors.append(migrated)
        }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(sensors) {
            defaults.set(data, forKey: storageKey)
        }
    }
}

