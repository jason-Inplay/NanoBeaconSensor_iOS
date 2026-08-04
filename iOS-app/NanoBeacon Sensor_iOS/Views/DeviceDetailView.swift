import SwiftUI
import UIKit

struct DeviceDetailView: View {
    let deviceId: String
    let mac: String?

    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var addedStore: AddedSensorsStore
    @EnvironmentObject var logStore: TemperatureLogStore

    @State private var range: ChartRange = .hour
    @State private var records: [TemperatureLogRecord] = []
    @State private var showAdvertisementData = false
    private var deviceKey: String { deviceId }

    private var device: DiscoveredDevice? {
        bleManager.device(for: deviceKey)
    }

    private var profile: DeviceProfile? {
        profileStore.profile(for: deviceKey)
    }

    private var liveState: LiveDeviceState? {
        bleManager.liveDevicesByKey[deviceKey]
    }

    private var savedSensor: SavedSensor? {
        addedStore.sensor(for: deviceKey)
    }

    private var iconVisual: NanoBeaconSensorVisual {
        NanoBeaconSensorVisualResolver.resolve(
            profile: profile,
            savedSensor: savedSensor,
            hasTemperature: temperatureSupported,
            hasVcc: (profile?.vccDataLength ?? 0) > 0 || liveState?.batteryVoltage != nil,
            hasGpio: (profile?.gpioDataLength ?? 0) > 0 || liveState?.gpioStateHigh != nil,
            gpioHigh: liveState?.gpioStateHigh == true,
            hasLogging: profile?.importAdvSetId != nil && temperatureSupported,
            isRecentlySeen: device?.isConnected == true,
            isConfigured: profile != nil
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                    .padding(.horizontal)
                dialSection
                    .padding(.horizontal)
                actionRow
                    .padding(.horizontal)
                if temperatureSupported {
                    historySection
                        .padding(.horizontal)
                } else {
                    temperatureUnavailableSection
                        .padding(.horizontal)
                }
                advertisementSection
                    .padding(.horizontal)
                gpioSection
                    .padding(.horizontal)
                if temperatureSupported {
                    readingsSection
                        .padding(.horizontal)
                }
            }
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            reloadRecords()
        }
        .onChange(of: range) { _ in
            reloadRecords()
        }
        .onChange(of: logStore.lastUpdateToken) { _ in
            reloadRecords()
        }
    }

private var headerSection: some View {
    Card {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                NanoBeaconSensorIconView(visual: iconVisual, size: 68)

                VStack(alignment: .leading, spacing: 6) {
                    Text(device?.displayName ?? "Unknown")
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .foregroundColor(AppStyle.primaryText)
                    Text(subtitleText)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let lastSeen = device?.lastSeen {
                let seconds = Int(Date().timeIntervalSince(lastSeen))
                StatusPill(text: "Last seen \(seconds)s ago", color: AppStyle.secondaryText)
            }

            if !metadataChips.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(metadataChips, id: \.text) { chip in
                            detailChip(text: chip.text, tint: chip.tint)
                        }
                    }
                }
            }

            if liveState?.companyMatch == false {
                Text("Company ID mismatch (parsing still applied).")
                    .font(.caption)
                    .foregroundColor(AppStyle.warning)
            }

        }
    }
}

    private var dialSection: some View {
        Card {
            VStack(spacing: 16) {
                if device == nil && liveState == nil {
                    Text("No recent broadcasts")
                        .foregroundColor(AppStyle.secondaryText)
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else if !temperatureSupported {
                    VStack(spacing: 8) {
                        Text("Temperature: N/A")
                            .font(.headline)
                            .foregroundColor(AppStyle.primaryText)
                        Text("Temperature not available for this device.")
                            .font(.subheadline)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    ThermostatDialDisplayView(
                        temperatureC: liveState?.temperatureC,
                        isViolation: isViolation,
                        lastUpdated: liveState?.lastSeen,
                        unit: profile?.unit ?? .c,
                        lowThreshold: profile?.lowThresholdEnabled == true ? profile?.lowThresholdC : nil,
                        highThreshold: profile?.highThresholdEnabled == true ? profile?.highThresholdC : nil
                    )
                    .frame(height: 260)
                }

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Low")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        Text(thresholdText(value: profile?.lowThresholdEnabled == true ? profile?.lowThresholdC : nil))
                            .font(.headline)
                            .foregroundColor(AppStyle.primaryText)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("High")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        Text(thresholdText(value: profile?.highThresholdEnabled == true ? profile?.highThresholdC : nil))
                            .font(.headline)
                            .foregroundColor(AppStyle.primaryText)
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Battery")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        if let voltage = liveState?.batteryVoltage {
                            Text(String(format: "%.2f V", voltage))
                                .font(.headline)
                                .foregroundColor(AppStyle.primaryText)
                        } else {
                            Text("—")
                                .font(.headline)
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button(action: toggleScan) {
                Text(bleManager.isScanningEnabled ? "Stop Scan" : "Scan")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppStyle.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            NavigationLink {
                DeviceSettingsView(
                    profileKey: deviceKey,
                    suggestedLocalName: profile?.localName ?? device?.advertisedName ?? device?.displayName
                )
            } label: {
                Image(systemName: "gearshape")
                    .font(.headline)
                    .foregroundColor(AppStyle.primaryText)
                    .frame(width: 44, height: 44)
                    .background(AppStyle.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: AppStyle.shadow, radius: 8, x: 0, y: 4)
            }
        }
    }

    private var gpioSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "GPIO Status")
            Card {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Circle()
                            .fill((liveState?.gpioStateHigh == true) ? AppStyle.accent : AppStyle.secondaryText.opacity(0.45))
                            .frame(width: 16, height: 16)
                        Text(gpioStateText)
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .foregroundColor(AppStyle.primaryText)
                    }
                    Text(gpioLastUpdateText)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                    Text("GPIO can represent key press or tamper event depending on your sensor configuration.")
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                }
            }
        }
    }

    private var advertisementSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Advertisement Data")
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Button(showAdvertisementData ? "Collapse" : "Expand") {
                            showAdvertisementData.toggle()
                        }
                        .buttonStyle(.bordered)
                        Spacer()
                        Button("Copy") {
                            UIPasteboard.general.string = advertisementCopyText
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    if showAdvertisementData {
                        if let expectedBd = savedSensor?.expectedBdAddress, !expectedBd.isEmpty {
                            row("Expected BD Address", expectedBd)
                        }
                        row("Advertised Device ID", device?.mac ?? mac ?? "—")
                        Text("Derived from advertisement payload (not the real Bluetooth address)")
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        let companyText = formattedCompanyIds
                        row("Company IDs", companyText.isEmpty ? "—" : companyText)
                        row("RAW payload", (device?.rawAdvHex?.isEmpty == false ? device?.rawAdvHex : nil) ?? "—")
                        row("Last updated", device?.lastSeen.formatted(date: .omitted, time: .standard) ?? "—")
                        #if DEBUG
                        if let endianness = savedSensor?.bdMatchEndianness {
                            row("BD Match Endianness", endianness == .normal ? "normal" : "reversed")
                        }
                        #endif
                    }
                }
            }
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "History")

            Picker("Range", selection: $range) {
                ForEach(ChartRange.allCases, id: \.self) { range in
                    Text(range.label).tag(range)
                }
            }
            .pickerStyle(.segmented)

            Card {
                HistoryChartView(
                    records: records,
                    unit: profile?.unit ?? .c,
                    lowThresholdEnabled: profile?.lowThresholdEnabled ?? false,
                    lowThresholdC: profile?.lowThresholdC ?? 0.0,
                    highThresholdEnabled: profile?.highThresholdEnabled ?? false,
                    highThresholdC: profile?.highThresholdC ?? 0.0
                )
            }
        }
    }

    private var readingsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Recent Readings")
            Card {
                VStack(spacing: 10) {
                    if records.isEmpty {
                        Text("No readings yet")
                            .foregroundColor(AppStyle.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ForEach(records.suffix(12)) { record in
                            HStack {
                                Text(record.timestamp.formatted(date: .omitted, time: .standard))
                                    .font(.caption)
                                    .foregroundColor(AppStyle.secondaryText)
                                Spacer()
                                let display = TemperatureConverter.toDisplay(record.temperatureC, unit: profile?.unit ?? .c)
                                Text("\(String(format: "%.2f", display)) \(TemperatureConverter.symbol(for: profile?.unit ?? .c))")
                                    .font(.caption)
                                    .foregroundColor(record.isViolation ? AppStyle.warning : AppStyle.primaryText)
                            }
                        }
                    }
                }
            }
        }
    }

private var recognitionLabel: NanoBeaconRecognitionLabel {
    NanoBeaconRecognitionResolver.resolve(
        profile: profile,
        savedSensor: savedSensor,
        isConfigured: profile != nil || savedSensor != nil
    )
}

private struct DetailHeaderChip {
    let text: String
    let tint: Color
}

private var metadataChips: [DetailHeaderChip] {
    var chips: [DetailHeaderChip] = [DetailHeaderChip(text: recognitionLabel.text, tint: recognitionLabel.tint)]
    if savedSensor?.isBDProvisioned == true {
        chips.append(DetailHeaderChip(text: "Linked via QR", tint: Color(red: 0.13, green: 0.60, blue: 0.68)))
    }
    if let profile, let advSet = profile.importAdvSetId {
        chips.append(DetailHeaderChip(text: "Profile Applied • AdvSet \(advSet)", tint: AppStyle.accent))
    } else if let savedSensor {
        let file = savedSensor.configFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = file.lowercased()
        if !file.isEmpty, lowered != "manual", lowered != "legacy", lowered != "qr" {
            chips.append(DetailHeaderChip(text: file, tint: AppStyle.accent))
        }
    }
    if let companyId = liveState?.companyId ?? device?.companyId {
        chips.append(DetailHeaderChip(text: String(format: "Company 0x%04X", companyId), tint: AppStyle.secondaryText))
    }
    return chips
}

@ViewBuilder
private func detailChip(text: String, tint: Color) -> some View {
    Text(text)
        .font(.caption.weight(.semibold))
        .foregroundColor(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.10))
        .clipShape(Capsule())
}

    private var statusText: String {
        if isConnected {
            return "Connected"
        }
        if bleManager.isScanningActive {
            return "Scanning"
        }
        return "Disconnected"
    }

    private var statusColor: Color {
        if isViolation { return AppStyle.warning }
        if isConnected { return AppStyle.accent }
        return AppStyle.secondaryText
    }

    private func thresholdText(value: Double?) -> String {
        guard let value else { return "—" }
        let display = TemperatureConverter.toDisplay(value, unit: profile?.unit ?? .c)
        return String(format: "%.1f", display)
    }

    private func toggleScan() {
        bleManager.toggleScanningEnabled()
    }

    private func reloadRecords() {
        let since = Date().addingTimeInterval(-range.duration)
        records = logStore.fetchRecent(deviceId: deviceKey, since: since)
    }

    private var isViolation: Bool {
        guard temperatureSupported else { return false }
        guard let temp = liveState?.temperatureC, let profile else { return false }
        return ThresholdEvaluator.isViolation(temperatureC: temp, profile: profile)
    }

    private var temperatureSupported: Bool {
        (profile?.tempDataLength ?? 0) > 0
    }

    private var temperatureUnavailableSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "History")
            Card {
                Text("Temperature not available for this device.")
                    .foregroundColor(AppStyle.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var isConnected: Bool {
        guard let liveState else { return false }
        return liveState.companyMatch && Date().timeIntervalSince(liveState.lastSeen) <= NanoBeaconFreshness.recentlySeenInterval
    }

    private var subtitleText: String {
        let identifier = mac ?? deviceKey
        if let localName = profile?.localName, !(profile?.customName.isEmpty ?? true) {
            return "\(localName) • \(identifier)"
        }
        return profile?.localName ?? identifier
    }

    private var gpioStateText: String {
        guard let gpio = liveState?.gpioStateHigh else { return "Not available" }
        return gpio ? "HIGH" : "LOW"
    }

    private var gpioLastUpdateText: String {
        guard let updated = liveState?.gpioLastUpdated else { return "Last update: —" }
        return "Last update: \(updated.formatted(date: .omitted, time: .standard))"
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundColor(AppStyle.secondaryText)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
                .foregroundColor(AppStyle.primaryText)
        }
        .font(.caption)
    }

    private var formattedCompanyIds: String {
        guard let ids = device?.companyIds, !ids.isEmpty else { return "" }
        return ids.sorted().map { String(format: "0x%04X", $0) }.joined(separator: ", ")
    }

    private var advertisementCopyText: String {
        ([savedSensor?.expectedBdAddress].compactMap { value in
            guard let value, !value.isEmpty else { return nil }
            return "Expected BD Address: \(value)"
        } + [
            "Advertised Device ID: \(device?.mac ?? mac ?? "—")",
            "Company IDs: \(formattedCompanyIds.isEmpty ? "—" : formattedCompanyIds)",
            "RAW payload: \((device?.rawAdvHex?.isEmpty == false ? device?.rawAdvHex : nil) ?? "—")",
            "Last updated: \(device?.lastSeen.formatted(date: .omitted, time: .standard) ?? "—")"
        ]).joined(separator: "\n")
    }
}

enum ChartRange: CaseIterable {
    case hour
    case day
    case week

    var duration: TimeInterval {
        switch self {
        case .hour: return 60 * 60
        case .day: return 60 * 60 * 24
        case .week: return 60 * 60 * 24 * 7
        }
    }

    var label: String {
        switch self {
        case .hour: return "1h"
        case .day: return "24h"
        case .week: return "7d"
        }
    }
}
