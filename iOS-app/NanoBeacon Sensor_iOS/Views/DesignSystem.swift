import SwiftUI

enum AppStyle {
    static let background = Color(.systemBackground)
    static let cardBackground = Color(.secondarySystemBackground)
    static let primaryText = Color.primary
    static let secondaryText = Color.secondary
    static let accent = Color(red: 0.20, green: 0.45, blue: 0.95)
    static let warning = Color(red: 0.95, green: 0.35, blue: 0.25)
    static let dialInner = Color(.secondarySystemBackground)
    static let dialOuter = Color(.tertiarySystemBackground)

    static let cornerRadius: CGFloat = 18
    static let shadow = Color.black.opacity(0.08)
}

struct Card<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding()
            .background(AppStyle.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppStyle.cornerRadius, style: .continuous))
            .shadow(color: AppStyle.shadow, radius: 10, x: 0, y: 6)
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundColor(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundColor(AppStyle.primaryText)
    }
}

enum NanoBeaconFreshness {
    static let recentlySeenInterval: TimeInterval = 30
}

enum NanoBeaconSensorIconType: String {
    case temperatureSensor
    case temperatureLogger
    case gpioSensor
    case batterySensor
    case multiSensor
    case genericSensor
    case unknownProfile
}

enum NanoBeaconProvisioningMarker {
    case qrProvisioned
    case importedConfig
    case unconfigured
}

enum NanoBeaconSensorStatusBadge {
    case offline
    case alert
}

struct NanoBeaconSensorVisual: Equatable {
    let type: NanoBeaconSensorIconType
    let provisioningMarker: NanoBeaconProvisioningMarker?
    let statusBadge: NanoBeaconSensorStatusBadge?
    let isRecentlySeen: Bool
    let accessibilityLabel: String
}

enum NanoBeaconRecognitionLabel {
    case recognized
    case profileApplied
    case linkedViaQR
    case unrecognized

    var text: String {
        switch self {
        case .recognized: return "Recognized"
        case .profileApplied: return "Profile Applied"
        case .linkedViaQR: return "Linked via QR"
        case .unrecognized: return "Unrecognized"
        }
    }

    var tint: Color {
        switch self {
        case .recognized: return AppStyle.secondaryText
        case .profileApplied: return AppStyle.accent
        case .linkedViaQR: return Color(red: 0.13, green: 0.60, blue: 0.68)
        case .unrecognized: return AppStyle.secondaryText
        }
    }
}

enum NanoBeaconRecognitionResolver {
    static func resolve(profile: DeviceProfile?, savedSensor: SavedSensor?, isConfigured: Bool) -> NanoBeaconRecognitionLabel {
        if savedSensor?.isBDProvisioned == true {
            return .linkedViaQR
        }
        if importedConfig(profile: profile, savedSensor: savedSensor) {
            return .profileApplied
        }
        return isConfigured ? .recognized : .unrecognized
    }

    private static func importedConfig(profile: DeviceProfile?, savedSensor: SavedSensor?) -> Bool {
        if profile?.importAdvSetId != nil || profile?.importCompanyId != nil {
            return true
        }
        guard let fileName = savedSensor?.configFileName.trimmingCharacters(in: .whitespacesAndNewlines), !fileName.isEmpty else {
            return false
        }
        let normalized = fileName.lowercased()
        return normalized != "manual" && normalized != "legacy" && normalized != "qr"
    }
}

enum NanoBeaconSensorVisualResolver {
    static func resolve(
        profile: DeviceProfile?,
        savedSensor: SavedSensor?,
        hasTemperature: Bool,
        hasVcc: Bool,
        hasGpio: Bool,
        gpioHigh: Bool = false,
        hasLogging: Bool = false,
        isRecentlySeen: Bool,
        isConfigured explicitConfigured: Bool? = nil
    ) -> NanoBeaconSensorVisual {
        let hasImportedConfig = importedConfig(profile: profile, savedSensor: savedSensor)
        let isQRProvisioned = savedSensor?.isBDProvisioned == true
        let isConfigured = explicitConfigured ?? inferredConfigured(
            profile: profile,
            savedSensor: savedSensor,
            hasTemperature: hasTemperature,
            hasVcc: hasVcc,
            hasGpio: hasGpio,
            hasImportedConfig: hasImportedConfig
        )

        let type = resolveType(
            hasTemperature: hasTemperature,
            hasVcc: hasVcc,
            hasGpio: hasGpio,
            hasLogging: hasLogging,
            isConfigured: isConfigured
        )

        let provisioningMarker: NanoBeaconProvisioningMarker?
        if isQRProvisioned {
            provisioningMarker = .qrProvisioned
        } else if hasImportedConfig {
            provisioningMarker = .importedConfig
        } else if !isConfigured {
            provisioningMarker = .unconfigured
        } else {
            provisioningMarker = nil
        }

        let statusBadge: NanoBeaconSensorStatusBadge?
        if !isRecentlySeen {
            statusBadge = .offline
        } else if hasGpio && gpioHigh {
            statusBadge = .alert
        } else {
            statusBadge = nil
        }

        return NanoBeaconSensorVisual(
            type: type,
            provisioningMarker: provisioningMarker,
            statusBadge: statusBadge,
            isRecentlySeen: isRecentlySeen,
            accessibilityLabel: accessibilityLabel(
                type: type,
                provisioningMarker: provisioningMarker,
                statusBadge: statusBadge,
                isRecentlySeen: isRecentlySeen
            )
        )
    }

    static func resolve(
        device: DiscoveredDevice,
        profile: DeviceProfile?,
        savedSensor: SavedSensor? = nil,
        hasLogging: Bool = false,
        configured: Bool? = nil
    ) -> NanoBeaconSensorVisual {
        resolve(
            profile: profile,
            savedSensor: savedSensor,
            hasTemperature: (profile?.tempDataLength ?? 0) > 0 || device.temperatureC != nil,
            hasVcc: (profile?.vccDataLength ?? 0) > 0 || device.batteryVoltage != nil,
            hasGpio: (profile?.gpioDataLength ?? 0) > 0 || device.gpioStateHigh != nil,
            gpioHigh: device.gpioStateHigh == true,
            hasLogging: hasLogging,
            isRecentlySeen: Date().timeIntervalSince(device.lastSeen) <= NanoBeaconFreshness.recentlySeenInterval,
            isConfigured: configured
        )
    }

    private static func resolveType(
        hasTemperature: Bool,
        hasVcc: Bool,
        hasGpio: Bool,
        hasLogging: Bool,
        isConfigured: Bool
    ) -> NanoBeaconSensorIconType {
        let capabilityCount = [hasTemperature, hasVcc, hasGpio].filter { $0 }.count
        if !isConfigured && capabilityCount == 0 {
            return .unknownProfile
        }
        if hasLogging {
            return .temperatureLogger
        }
        if capabilityCount >= 2 {
            return .multiSensor
        }
        if hasTemperature {
            return .temperatureSensor
        }
        if hasGpio {
            return .gpioSensor
        }
        if hasVcc {
            return .batterySensor
        }
        return isConfigured ? .genericSensor : .unknownProfile
    }

    private static func inferredConfigured(
        profile: DeviceProfile?,
        savedSensor: SavedSensor?,
        hasTemperature: Bool,
        hasVcc: Bool,
        hasGpio: Bool,
        hasImportedConfig: Bool
    ) -> Bool {
        if hasTemperature || hasVcc || hasGpio || hasImportedConfig || savedSensor != nil {
            return true
        }
        guard let profile else { return false }
        return profile.localNameSource != .utf8 ||
            profile.localNameDataLength > 0 ||
            profile.tempDataLength > 0 ||
            profile.vccDataLength > 0 ||
            profile.gpioDataLength > 0
    }

    private static func importedConfig(profile: DeviceProfile?, savedSensor: SavedSensor?) -> Bool {
        if profile?.importAdvSetId != nil || profile?.importCompanyId != nil {
            return true
        }
        guard let fileName = savedSensor?.configFileName.trimmingCharacters(in: .whitespacesAndNewlines), !fileName.isEmpty else {
            return false
        }
        let normalized = fileName.lowercased()
        return normalized != "manual" && normalized != "legacy" && normalized != "qr"
    }

    private static func accessibilityLabel(
        type: NanoBeaconSensorIconType,
        provisioningMarker: NanoBeaconProvisioningMarker?,
        statusBadge: NanoBeaconSensorStatusBadge?,
        isRecentlySeen: Bool
    ) -> String {
        var parts: [String] = []
        switch type {
        case .temperatureSensor: parts.append("Temperature sensor")
        case .temperatureLogger: parts.append("Temperature logger")
        case .gpioSensor: parts.append("GPIO or tamper sensor")
        case .batterySensor: parts.append("Battery sensor")
        case .multiSensor: parts.append("Multi sensor")
        case .genericSensor: parts.append("Generic sensor")
        case .unknownProfile: parts.append("Unknown sensor profile")
        }
        switch provisioningMarker {
        case .qrProvisioned: parts.append("Linked via QR")
        case .importedConfig: parts.append("Profile Applied")
        case .unconfigured: parts.append("Unrecognized")
        case .none: break
        }
        switch statusBadge {
        case .offline: parts.append("Offline")
        case .alert: parts.append("Alert active")
        case .none:
            parts.append(isRecentlySeen ? "Recently seen" : "Not seen recently")
        }
        return parts.joined(separator: ", ")
    }
}

struct NanoBeaconSensorIconView: View {
    let visual: NanoBeaconSensorVisual
    var size: CGFloat = 54

    private var baseColor: Color {
        if !visual.isRecentlySeen {
            return AppStyle.secondaryText
        }
        switch visual.type {
        case .temperatureSensor:
            return Color(red: 0.93, green: 0.39, blue: 0.27)
        case .temperatureLogger:
            return Color(red: 0.12, green: 0.62, blue: 0.58)
        case .gpioSensor:
            return Color(red: 0.91, green: 0.57, blue: 0.19)
        case .batterySensor:
            return Color(red: 0.26, green: 0.66, blue: 0.38)
        case .multiSensor:
            return AppStyle.accent
        case .genericSensor:
            return Color(red: 0.31, green: 0.42, blue: 0.55)
        case .unknownProfile:
            return AppStyle.secondaryText
        }
    }

    private var badgeColor: Color {
        switch visual.provisioningMarker {
        case .qrProvisioned:
            return Color(red: 0.13, green: 0.60, blue: 0.68)
        case .importedConfig:
            return Color(red: 0.24, green: 0.49, blue: 0.90)
        case .unconfigured:
            return AppStyle.secondaryText
        case .none:
            return baseColor
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            baseColor.opacity(visual.isRecentlySeen ? 0.22 : 0.12),
                            baseColor.opacity(visual.isRecentlySeen ? 0.08 : 0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .stroke(baseColor.opacity(visual.isRecentlySeen ? 0.28 : 0.18), lineWidth: 1)
                )
                .frame(width: size, height: size)

            mainGlyph
                .frame(width: size, height: size)

            if let provisioningMarker = visual.provisioningMarker {
                markerBadge(provisioningMarker)
                    .offset(x: -4, y: -4)
            }

            if let statusBadge = visual.statusBadge {
                statusBadgeView(statusBadge)
                    .offset(x: size - 22, y: size - 22)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(visual.accessibilityLabel)
    }

    @ViewBuilder
    private var mainGlyph: some View {
        switch visual.type {
        case .temperatureSensor:
            Image(systemName: "thermometer.medium")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(baseColor)
        case .temperatureLogger:
            ZStack {
                Image(systemName: "thermometer.medium")
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundStyle(baseColor)
                    .offset(x: -4, y: -2)
                HStack(alignment: .bottom, spacing: 3) {
                    Capsule().frame(width: 4, height: 10)
                    Capsule().frame(width: 4, height: 14)
                    Capsule().frame(width: 4, height: 8)
                }
                .foregroundStyle(baseColor.opacity(0.9))
                .offset(x: 10, y: 10)
            }
        case .gpioSensor:
            Image(systemName: "switch.2")
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(baseColor)
        case .batterySensor:
            Image(systemName: "battery.100")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(baseColor)
        case .multiSensor:
            ZStack {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(baseColor)
                HStack(spacing: 4) {
                    Circle().frame(width: 4, height: 4)
                    Circle().frame(width: 4, height: 4)
                    Circle().frame(width: 4, height: 4)
                }
                .foregroundStyle(baseColor.opacity(0.9))
                .offset(y: 12)
            }
        case .genericSensor:
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(baseColor)
        case .unknownProfile:
            Image(systemName: "questionmark.circle")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(baseColor)
        }
    }

    private func markerBadge(_ marker: NanoBeaconProvisioningMarker) -> some View {
        let symbol: String
        switch marker {
        case .qrProvisioned:
            symbol = "qrcode.viewfinder"
        case .importedConfig:
            symbol = "doc.text"
        case .unconfigured:
            symbol = "questionmark"
        }

        return Image(systemName: symbol)
            .font(.system(size: size * 0.16, weight: .bold))
            .foregroundColor(.white)
            .padding(5)
            .background(badgeColor)
            .clipShape(Circle())
            .overlay(Circle().stroke(AppStyle.background, lineWidth: 1))
    }

    private func statusBadgeView(_ badge: NanoBeaconSensorStatusBadge) -> some View {
        let symbol: String
        let color: Color
        switch badge {
        case .offline:
            symbol = "slash.circle.fill"
            color = AppStyle.secondaryText
        case .alert:
            symbol = "exclamationmark.triangle.fill"
            color = AppStyle.warning
        }

        return Image(systemName: symbol)
            .font(.system(size: size * 0.18, weight: .bold))
            .foregroundColor(color)
            .padding(4)
            .background(AppStyle.background)
            .clipShape(Circle())
            .overlay(Circle().stroke(color.opacity(0.2), lineWidth: 1))
    }
}
