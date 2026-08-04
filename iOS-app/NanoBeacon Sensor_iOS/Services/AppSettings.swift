import Foundation
import Combine

enum MacEndianness: String, Codable, CaseIterable {
    case big
    case little
}

enum TemperatureUnit: String, Codable, CaseIterable {
    case c
    case f
}

struct MacExtractionConfig: Codable, Equatable {
    var macOffset: Int
    var macLen: Int
    var macEndianness: MacEndianness

    static let `default` = MacExtractionConfig(macOffset: 0, macLen: 6, macEndianness: .big)
}

struct AppSettingsSnapshot: Codable, Equatable {
    var macExtractionConfig: MacExtractionConfig
    var manufacturerCompanyId: UInt16
    var bdAddressOffsetFromCompanyId: Int?
    var bdAddressLength: Int
    var debugBypassAllFilters: Bool

    var loggingEnabled: Bool
    var loggingIntervalSeconds: Int
    var maxLogDays: Int

    static let `default` = AppSettingsSnapshot(
        macExtractionConfig: .default,
        manufacturerCompanyId: 0x0505,
        bdAddressOffsetFromCompanyId: nil,
        bdAddressLength: 6,
        debugBypassAllFilters: false,
        loggingEnabled: true,
        loggingIntervalSeconds: 10,
        maxLogDays: 7
    )

    init(macExtractionConfig: MacExtractionConfig, manufacturerCompanyId: UInt16, bdAddressOffsetFromCompanyId: Int?, bdAddressLength: Int, debugBypassAllFilters: Bool, loggingEnabled: Bool, loggingIntervalSeconds: Int, maxLogDays: Int) {
        self.macExtractionConfig = macExtractionConfig
        self.manufacturerCompanyId = manufacturerCompanyId
        self.bdAddressOffsetFromCompanyId = bdAddressOffsetFromCompanyId
        self.bdAddressLength = bdAddressLength
        self.debugBypassAllFilters = debugBypassAllFilters
        self.loggingEnabled = loggingEnabled
        self.loggingIntervalSeconds = loggingIntervalSeconds
        self.maxLogDays = maxLogDays
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        macExtractionConfig = try container.decodeIfPresent(MacExtractionConfig.self, forKey: .macExtractionConfig) ?? .default
        manufacturerCompanyId = try container.decodeIfPresent(UInt16.self, forKey: .manufacturerCompanyId) ?? 0x0505
        bdAddressOffsetFromCompanyId = try container.decodeIfPresent(Int.self, forKey: .bdAddressOffsetFromCompanyId)
        bdAddressLength = try container.decodeIfPresent(Int.self, forKey: .bdAddressLength) ?? 6
        debugBypassAllFilters = try container.decodeIfPresent(Bool.self, forKey: .debugBypassAllFilters) ?? false
        loggingEnabled = try container.decodeIfPresent(Bool.self, forKey: .loggingEnabled) ?? true
        loggingIntervalSeconds = try container.decodeIfPresent(Int.self, forKey: .loggingIntervalSeconds) ?? 10
        maxLogDays = try container.decodeIfPresent(Int.self, forKey: .maxLogDays) ?? 7
    }
}

/// Global (app-wide) settings persisted to UserDefaults.
final class AppSettings: ObservableObject {
    @Published var snapshot: AppSettingsSnapshot {
        didSet { persist() }
    }

    static let storageKey = "NanoBeaconThermostat.AppSettings"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        StartupProfiler.mark("AppSettings init start")
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(AppSettingsSnapshot.self, from: data) {
            snapshot = AppSettings.normalize(snapshot: decoded)
        } else {
            snapshot = AppSettingsSnapshot.default
        }
        persist()
        StartupProfiler.mark("AppSettings init end")
    }

    private func persist() {
        let normalized = AppSettings.normalize(snapshot: snapshot)
        if normalized != snapshot {
            snapshot = normalized
            return
        }
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    private static func normalize(snapshot: AppSettingsSnapshot) -> AppSettingsSnapshot {
        var copy = snapshot
        if copy.loggingIntervalSeconds <= 0 { copy.loggingIntervalSeconds = 10 }
        if copy.maxLogDays <= 0 { copy.maxLogDays = 7 }
        if copy.macExtractionConfig.macOffset < 0 { copy.macExtractionConfig.macOffset = 0 }
        if copy.macExtractionConfig.macLen <= 0 { copy.macExtractionConfig.macLen = 6 }
        if let offset = copy.bdAddressOffsetFromCompanyId, offset < 0 {
            copy.bdAddressOffsetFromCompanyId = nil
        }
        if copy.bdAddressLength <= 0 { copy.bdAddressLength = 6 }
        return copy
    }

    static func parseCompanyIdInput(_ input: String) -> UInt16? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()

        if lower.hasPrefix("0x") {
            return UInt16(String(lower.dropFirst(2)), radix: 16)
        }
        if lower.contains(where: { ("a"..."f").contains($0) }) {
            return UInt16(lower, radix: 16)
        }
        if lower.allSatisfy({ $0.isNumber }) {
            if lower.hasPrefix("0"), lower.count > 1 {
                return UInt16(lower, radix: 16)
            }
            return UInt16(lower, radix: 10)
        }
        return nil
    }

    static func companyIdHexString(_ value: UInt16) -> String {
        String(format: "0x%04X", value)
    }
}

/// Legacy settings snapshot used for migration into per-device profiles.
struct LegacyAppSettingsSnapshot: Codable, Equatable {
    var companyIdHexString: String
    var enableCompanyIdFilter: Bool
    var enableLocalNameFilter: Bool
    var localNameFilterText: String
    var tempDataOffset: Int
    var tempDataLen: Int
    var tempSlope: Double
    var tempOffset: Double
    var tempEndianness: MacEndianness
    var tempUnit: TemperatureUnit
    var customNamesByLocalName: [String: String]
}

enum MacAddress {
    static func normalize(_ value: String) -> String? {
        let hex = value.uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        guard hex.count == 12 else { return nil }
        var result: [String] = []
        var index = hex.startIndex
        for _ in 0..<6 {
            let next = hex.index(index, offsetBy: 2)
            result.append(String(hex[index..<next]))
            index = next
        }
        return result.joined(separator: ":")
    }

    static func isValid(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard trimmed.allSatisfy({ $0.isHexDigit || $0 == ":" || $0 == "-" }) else { return false }
        let hex = trimmed.filter { $0.isHexDigit }
        return hex.count == 12
    }

    static func validationError(for value: String) -> String? {
        isValid(value) ? nil : "Invalid advertised device ID. Use format AA:BB:CC:DD:EE:FF"
    }
}

enum TemperatureConverter {
    static func toDisplay(_ celsius: Double, unit: TemperatureUnit) -> Double {
        switch unit {
        case .c: return celsius
        case .f: return celsius * 9.0 / 5.0 + 32.0
        }
    }

    static func symbol(for unit: TemperatureUnit) -> String {
        switch unit {
        case .c: return "°C"
        case .f: return "°F"
        }
    }
}
