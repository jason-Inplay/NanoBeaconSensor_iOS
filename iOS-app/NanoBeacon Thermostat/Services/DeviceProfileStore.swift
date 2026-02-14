import Foundation

/// Stores per-device profiles and persists them using UserDefaults.
@MainActor
final class DeviceProfileStore: ObservableObject {
    @Published private(set) var profiles: [String: DeviceProfile] = [:]

    private let defaults: UserDefaults
    private let storageKey = "NanoBeaconThermostat.DeviceProfiles"
    private let defaultTemplate: DeviceProfile
    private let legacyCustomNames: [String: String]

    init(defaults: UserDefaults = .standard, legacyDefaults: LegacyAppSettingsSnapshot?) {
        self.defaults = defaults
        StartupProfiler.mark("DeviceProfileStore init start")
        if let legacyDefaults {
            self.defaultTemplate = DeviceProfile(
                id: "__default__",
                localName: "",
                mac: nil,
                filterByLocalNameEnabled: legacyDefaults.enableLocalNameFilter,
                localNameFilter: legacyDefaults.localNameFilterText,
                tempDataOffset: legacyDefaults.tempDataOffset,
                tempDataLength: legacyDefaults.tempDataLen,
                vccDataOffset: 0,
                vccDataLength: 1,
                vccScale: nil,
                gpioDataOffset: 0,
                gpioDataLength: 0,
                localNameSource: .utf8,
                localNameDataLength: 0,
                slope: legacyDefaults.tempSlope,
                temperatureOffset: legacyDefaults.tempOffset,
                unit: legacyDefaults.tempUnit,
                tempEndianness: legacyDefaults.tempEndianness,
                customName: "",
                enableThresholdAlerts: false,
                lowThresholdEnabled: false,
                lowThresholdC: 0.0,
                highThresholdEnabled: false,
                highThresholdC: 30.0,
                alertCooldownSeconds: 300
            )
        } else {
            self.defaultTemplate = DeviceProfile.default(id: "__default__", localName: "")
        }
        self.legacyCustomNames = legacyDefaults?.customNamesByLocalName ?? [:]

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([String: DeviceProfile].self, from: data) {
            profiles = decoded
        }
        StartupProfiler.mark("DeviceProfileStore init end")
    }

    func profile(for key: String, localName: String?, mac: String?) -> DeviceProfile {
        let normalizedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if var existing = profiles[normalizedKey] {
            var changed = false
            if let localName, !localName.isEmpty, existing.localName != localName {
                existing.localName = localName
                changed = true
            }
            if let mac, existing.mac == nil {
                existing.mac = mac
                changed = true
            }
            if changed {
                profiles[normalizedKey] = normalize(profile: existing)
                persist()
            }
            return existing
        }

        let base = makeDefaultProfile(id: normalizedKey, localName: localName ?? normalizedKey)
        profiles[normalizedKey] = normalize(profile: base)
        persist()
        return base
    }

    func profile(for key: String) -> DeviceProfile? {
        profiles[key]
    }

    func update(_ profile: DeviceProfile) {
        profiles[profile.id] = normalize(profile: profile)
        persist()
    }

    func migrateKey(from oldKey: String, to newKey: String, localName: String, mac: String?, legacyProfile: DeviceProfile) {
        guard oldKey != newKey else { return }
        guard profiles[oldKey] != nil else { return }
        var migrated = legacyProfile
        migrated.id = newKey
        migrated.localName = localName
        if migrated.mac == nil {
            migrated.mac = mac
        }
        profiles.removeValue(forKey: oldKey)
        profiles[newKey] = normalize(profile: migrated)
        persist()
    }

    private func makeDefaultProfile(id: String, localName: String) -> DeviceProfile {
        var profile = DeviceProfile(
            id: id,
            localName: localName,
            mac: defaultTemplate.mac,
            filterByLocalNameEnabled: defaultTemplate.filterByLocalNameEnabled,
            localNameFilter: defaultTemplate.localNameFilter.isEmpty ? localName : defaultTemplate.localNameFilter,
            tempDataOffset: defaultTemplate.tempDataOffset,
            tempDataLength: defaultTemplate.tempDataLength,
            vccDataOffset: defaultTemplate.vccDataOffset,
            vccDataLength: defaultTemplate.vccDataLength,
            vccScale: defaultTemplate.vccScale,
            gpioDataOffset: defaultTemplate.gpioDataOffset,
            gpioDataLength: defaultTemplate.gpioDataLength,
            localNameSource: defaultTemplate.localNameSource,
            localNameDataLength: defaultTemplate.localNameDataLength,
            slope: defaultTemplate.slope,
            temperatureOffset: defaultTemplate.temperatureOffset,
            unit: defaultTemplate.unit,
            tempEndianness: defaultTemplate.tempEndianness,
            customName: defaultTemplate.customName,
            enableThresholdAlerts: defaultTemplate.enableThresholdAlerts,
            lowThresholdEnabled: defaultTemplate.lowThresholdEnabled,
            lowThresholdC: defaultTemplate.lowThresholdC,
            highThresholdEnabled: defaultTemplate.highThresholdEnabled,
            highThresholdC: defaultTemplate.highThresholdC,
            alertCooldownSeconds: defaultTemplate.alertCooldownSeconds
        )
        if let custom = legacyCustomNames[normalizeLocalName(localName)] {
            profile.customName = custom
        }
        return profile
    }

    private func normalize(profile: DeviceProfile) -> DeviceProfile {
        var copy = profile
        copy.localNameFilter = copy.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.customName = copy.customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.tempDataOffset < 0 { copy.tempDataOffset = 0 }
        if copy.tempDataLength < 0 { copy.tempDataLength = 0 }
        if copy.vccDataOffset < 0 { copy.vccDataOffset = 0 }
        if copy.vccDataLength < 0 { copy.vccDataLength = 0 }
        if copy.gpioDataOffset < 0 { copy.gpioDataOffset = 0 }
        if copy.gpioDataLength < 0 { copy.gpioDataLength = 0 }
        if copy.localNameDataLength < 0 { copy.localNameDataLength = 0 }
        if let advSet = copy.importAdvSetId, advSet < 0 { copy.importAdvSetId = nil }
        if let minLen = copy.importExpectedMinLen, minLen < 0 { copy.importExpectedMinLen = nil }
        if let prefix = copy.importRemainingPrefixHex {
            let normalized = prefix.uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
            copy.importRemainingPrefixHex = normalized.isEmpty ? nil : normalized
        }
        if let vccScale = copy.vccScale, vccScale <= 0 {
            copy.vccScale = nil
        }
        if copy.slope <= 0 { copy.slope = defaultTemplate.slope }
        return copy
    }

    private func normalizeLocalName(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(profiles) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
