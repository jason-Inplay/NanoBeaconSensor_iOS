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
        if let legacyDefaults {
            self.defaultTemplate = DeviceProfile(
                id: "__default__",
                localName: "",
                mac: nil,
                filterByCompanyIdEnabled: legacyDefaults.enableCompanyIdFilter,
                companyIdHexString: legacyDefaults.companyIdHexString,
                filterByLocalNameEnabled: legacyDefaults.enableLocalNameFilter,
                localNameFilter: legacyDefaults.localNameFilterText,
                tempDataOffset: legacyDefaults.tempDataOffset,
                tempDataLength: legacyDefaults.tempDataLen,
                vccDataOffset: 0,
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
            filterByCompanyIdEnabled: defaultTemplate.filterByCompanyIdEnabled,
            companyIdHexString: defaultTemplate.companyIdHexString,
            filterByLocalNameEnabled: defaultTemplate.filterByLocalNameEnabled,
            localNameFilter: defaultTemplate.localNameFilter.isEmpty ? localName : defaultTemplate.localNameFilter,
            tempDataOffset: defaultTemplate.tempDataOffset,
            tempDataLength: defaultTemplate.tempDataLength,
            vccDataOffset: defaultTemplate.vccDataOffset,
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
        copy.companyIdHexString = normalizeHex(copy.companyIdHexString)
        copy.localNameFilter = copy.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.customName = copy.customName.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.tempDataOffset < 0 { copy.tempDataOffset = 0 }
        if copy.tempDataLength <= 0 { copy.tempDataLength = 1 }
        if copy.vccDataOffset < 0 { copy.vccDataOffset = 0 }
        if copy.slope <= 0 { copy.slope = defaultTemplate.slope }
        return copy
    }

    private func normalizeHex(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let cleaned = trimmed.hasPrefix("0X") ? String(trimmed.dropFirst(2)) : trimmed
        let filtered = cleaned.filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        if filtered.isEmpty { return defaultTemplate.companyIdHexString }
        return filtered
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
