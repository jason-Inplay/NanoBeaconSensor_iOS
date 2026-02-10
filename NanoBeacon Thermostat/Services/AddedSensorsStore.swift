import Foundation
import os

/// Persists the list of user-added sensors (profile keys).
@MainActor
final class AddedSensorsStore: ObservableObject {
    @Published private(set) var sensorKeys: [String] = []

    private let defaults: UserDefaults
    private let storageKey = "NanoBeaconThermostat.AddedSensors"
    private let logger = Logger(subsystem: "com.inplaytech.nanobeaconthermostat", category: "AddedSensors")

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            sensorKeys = decoded
        }
      logger.info("Loaded added sensors: \(self.sensorKeys.count, privacy: .public)")
    }

    func isAdded(_ key: String) -> Bool {
        sensorKeys.contains(key)
    }

    func add(_ key: String) {
        guard !sensorKeys.contains(key) else { return }
        sensorKeys.append(key)
        persist()
    }

    func remove(_ key: String) {
        sensorKeys.removeAll { $0 == key }
        persist()
    }

    func migrateKey(from oldKey: String, to newKey: String) {
        guard oldKey != newKey else { return }
        guard sensorKeys.contains(oldKey) else { return }
        sensorKeys.removeAll { $0 == oldKey }
        if !sensorKeys.contains(newKey) {
            sensorKeys.append(newKey)
        }
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(sensorKeys) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
