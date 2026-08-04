import SwiftUI
import UIKit
import AVFoundation

struct DashboardView: View {
    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var addedStore: AddedSensorsStore
    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var settings: AppSettings

    @State private var showAddSensor = false
    @State private var showNearby = false
    @State private var selectedForRename: DiscoveredDevice?
    @State private var renameText: String = ""
    @State private var pendingRemovalKey: String?
    @State private var showSettings = false
    @State private var showAddByQR = false
    @State private var showAddOptions = false

    struct SummaryStats {
        let configured: Int
        let connected: Int
        let alerts: Int
    }

    var body: some View {
        List {
            Section {
                header
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                summaryStrip
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            if let bluetoothBanner = bluetoothBanner {
                Section {
                    bluetoothBanner
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }

#if DEBUG
            Section {
                diagnosticsPanel
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
#endif

            if addedSensors.isEmpty {
                Section {
                    emptyState
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(addedSensors) { device in
                        let profile = profileStore.profile(for: device.deviceKey)
                        let savedSensor = addedStore.sensor(for: device.deviceKey)
                        NavigationLink {
                            DeviceDetailView(deviceId: device.id, mac: device.mac)
                        } label: {
                            NanoBeaconSensorCardView(
                                device: device,
                                unit: profileUnit(for: device),
                                alertsEnabled: profile?.enableThresholdAlerts ?? false,
                                temperatureSupported: (profile?.tempDataLength ?? 0) > 0,
                                vccSupported: (profile?.vccDataLength ?? 0) > 0,
                                gpioSupported: (profile?.gpioDataLength ?? 0) > 0,
                                iconVisual: sensorVisual(for: device, profile: profile, savedSensor: savedSensor),
                                subtitle: savedSensorSubtitle(savedSensor: savedSensor, profile: profile, device: device),
                                savedSensor: savedSensor
                            )
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                    }
                    .onDelete(perform: removeSensors)
                }
            }

            Section {
                nearbySection
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("")
        .modifier(ScrollContentBackgroundHiddenIfAvailable())
        .background(
            NavigationLink(
                destination: SettingsView(),
                isActive: $showSettings,
                label: { EmptyView() }
            )
            .hidden()
        )
        .sheet(isPresented: $showAddSensor) {
            AddSensorFlowView()
        }
        .sheet(isPresented: $showAddByQR) {
            if #available(iOS 16.0, *) {
                NavigationStack { AddByQRView() }
            } else {
                NavigationView { AddByQRView() }
                    .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .confirmationDialog("Add Sensor", isPresented: $showAddOptions, titleVisibility: .visible) {
            Button("Scan Nearby Sensors") {
                showAddSensor = true
            }
            Button("Import IN120 Config (.cfg)") {
                showSettings = true
            }
            Button("Add by QR (BD Address)") {
                showAddByQR = true
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $selectedForRename) { device in
            RenameSensorSheet(device: device, renameText: $renameText) {
                saveRename(for: device)
            }
        }
        .alert("Remove Sensor?", isPresented: Binding(
            get: { pendingRemovalKey != nil },
            set: { if !$0 { pendingRemovalKey = nil } }
        )) {
            Button("Remove", role: .destructive) {
                if let key = pendingRemovalKey {
                    addedStore.remove(key)
                    pendingRemovalKey = nil
                }
            }
            Button("Cancel", role: .cancel) {
                pendingRemovalKey = nil
            }
        } message: {
            Text("This will remove the sensor from your dashboard. You can add it again later.")
        }
    }

    private var bluetoothBanner: AnyView? {
        switch bleManager.bluetoothState {
        case .unauthorized:
            return AnyView(
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bluetooth permission required. Allow Bluetooth access in Settings.")
                            .foregroundColor(AppStyle.warning)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            )
        case .poweredOff:
            return AnyView(
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Bluetooth is Off. Turn on Bluetooth to scan sensors.")
                            .foregroundColor(AppStyle.warning)
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            )
        case .unsupported:
            return AnyView(
                Card {
                    Text("Bluetooth is not supported on this device.")
                        .foregroundColor(AppStyle.warning)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            )
        default:
            return nil
        }
    }

    private var header: some View {
        NanoBeaconDashboardHeaderView(
            onOpenAddOptions: {
                showAddOptions = true
            },
            onOpenAddByQR: {
                showAddByQR = true
            },
            onOpenSettings: {
                showAddSensor = false
                showSettings = true
            }
        )
    }

    private var summaryStats: SummaryStats {
        SummaryStats(
            configured: addedSensors.count,
            connected: addedSensors.filter(\.isConnected).count,
            alerts: addedSensors.filter { $0.isViolation || $0.gpioStateHigh == true }.count
        )
    }

    private var summaryStrip: some View {
        NanoBeaconSummaryStripView(stats: summaryStats)
    }

    private var emptyState: some View {
        Card {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 14) {
                    NanoBeaconSensorIconView(
                        visual: NanoBeaconSensorVisual(
                            type: .genericSensor,
                            provisioningMarker: .unconfigured,
                            statusBadge: nil,
                            isRecentlySeen: true,
                            accessibilityLabel: "No recognized sensors"
                        ),
                        size: 58
                    )
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Add your first NanoBeacon sensor")
                            .font(.headline)
                        Text("Start with a nearby scan, or provision by QR if your sensor broadcasts its BD address.")
                            .font(.subheadline)
                            .foregroundColor(AppStyle.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: 10) {
                    Button("Add Sensor") {
                        showAddOptions = true
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Add by QR") {
                        showAddByQR = true
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var addedSensors: [DiscoveredDevice] {
        addedStore.sensors.compactMap { saved in
            let key = saved.id
            guard let profile = profileStore.profile(for: key) else {
                return placeholderDevice(for: key, localName: key, customName: nil)
            }
            let custom = profile.customName.isEmpty ? nil : profile.customName
            let advSetId = profile.importAdvSetId ?? advSetId(from: key)
            let baseIdentity = preferredIdentity(saved: saved, profile: profile)
            let baseName: String
            if let advSetId {
                baseName = "\(baseIdentity) (AdvSet \(advSetId))"
            } else {
                baseName = saved.displayName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? (saved.displayName ?? profile.localName) : profile.localName
            }
            let display = custom ?? baseName

            if let live = bleManager.liveDevicesByKey[key] {
                return DiscoveredDevice(
                    id: key,
                    deviceKey: key,
                    uuid: key,
                    mac: profile.mac,
                    advertisedLocalName: baseName,
                    advertisedName: baseName,
                    customName: custom,
                    displayName: display,
                    companyIds: live.companyId.map { Set([$0]) } ?? [],
                    rawAdvHex: nil,
                    manufacturerSummary: live.companyId.map { String(format: "CID 0x%04X", $0) },
                    temperatureC: live.temperatureC,
                    rssi: live.rssi,
                    firstSeenAt: live.lastSeen,
                    lastSeen: live.lastSeen,
                    isViolation: live.temperatureC.map { ThresholdEvaluator.isViolation(temperatureC: $0, profile: profile) } == true,
                    isConnected: live.companyMatch && Date().timeIntervalSince(live.lastSeen) <= NanoBeaconFreshness.recentlySeenInterval,
                    manufacturerDataLength: nil,
                    payloadLength: nil,
                    companyId: live.companyId,
                    batteryVoltage: live.batteryVoltage,
                    gpioStateHigh: live.gpioStateHigh,
                    gpioLastUpdated: live.gpioLastUpdated,
                    companyMatch: live.companyMatch,
                    manufacturerData: nil,
                    filteredReason: nil
                )
            }

            return placeholderDevice(for: key, localName: baseName, customName: custom, displayName: display)
        }
    }

    private var nearbyDevices: [DiscoveredDevice] {
        bleManager.publishedDevicesSnapshot
            .filter { !addedStore.isAdded($0.deviceKey) }
    }

    private var nearbySection: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nearby NanoBeacon Devices")
                            .font(.headline)
                            .foregroundColor(AppStyle.primaryText)
                        Text("Live broadcasts filtered for new sensors you can add.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                    Spacer()
                    Text("\(nearbyDevices.count)")
                        .font(.headline.weight(.semibold))
                        .foregroundColor(AppStyle.accent)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        nearbyFilterChip(text: "Company \(AppSettings.companyIdHexString(settings.snapshot.manufacturerCompanyId))")
#if DEBUG
                        if settings.snapshot.debugBypassAllFilters {
                            nearbyFilterChip(text: "Debug bypass", tint: AppStyle.warning)
                        }
#endif
                    }
                }

if nearbyDevices.isEmpty {
    VStack(alignment: .leading, spacing: 8) {
        Text("No matching devices found nearby")
            .font(.subheadline.weight(.semibold))
            .foregroundColor(AppStyle.primaryText)
        Text("Power on the sensor, bring it closer, and verify Bluetooth and Company ID settings.")
            .font(.caption)
            .foregroundColor(AppStyle.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.vertical, 6)
} else {
    Button {
        withAnimation(.easeInOut(duration: 0.2)) {
            showNearby.toggle()
        }
    } label: {
        HStack(spacing: 10) {
            Image(systemName: showNearby ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                .font(.headline)
                .foregroundColor(AppStyle.accent)
            Text(showNearby ? "Hide nearby list" : "Show nearby list")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(AppStyle.primaryText)
            Spacer()
            Text("\(nearbyDevices.count) devices")
                .font(.caption)
                .foregroundColor(AppStyle.secondaryText)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .background(AppStyle.accent.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
    .buttonStyle(.plain)

    if showNearby {
        VStack(spacing: 10) {
            ForEach(Array(nearbyDevices.enumerated()), id: \.element.id) { index, device in
                NanoBeaconNearbyRowView(
                    device: device,
                    unit: profileUnit(for: device),
                    iconVisual: sensorVisual(for: device, profile: profileStore.profile(for: device.deviceKey), savedSensor: nil),
                    isStrongest: index == 0,
                    subtitle: nearbySubtitle(for: device)
                ) {
                    addSensor(device)
                }
            }
        }
    }
}
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

#if DEBUG
    private var diagnosticsPanel: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("Diagnostics")
                    .font(.headline)
                Text("Discovered callbacks/min: \(bleManager.scanDiagnostics.callbacksLastMinute)")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                Text("Total discovered callbacks: \(bleManager.scanDiagnostics.totalDiscovered)")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                Text("Displayed devices: \(bleManager.scanDiagnostics.displayedDeviceCount)")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                Text("Company ID: \(bleManager.scanDiagnostics.companyIdHex)")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                Text("Expected bytes: \(bleManager.scanDiagnostics.expectedCompanyBytesHex)")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                if settings.snapshot.debugBypassAllFilters {
                    Text("Debug bypass: ON")
                        .font(.caption)
                        .foregroundColor(AppStyle.warning)
                }
                if !bleManager.scanDiagnostics.decisionCounts.isEmpty {
                    Divider()
                    ForEach(bleManager.scanDiagnostics.decisionCounts.keys.sorted(), id: \.self) { key in
                        Text("\(key): \(bleManager.scanDiagnostics.decisionCounts[key] ?? 0)")
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
#endif

    private func profileUnit(for device: DiscoveredDevice) -> TemperatureUnit {
        profileStore.profile(for: device.deviceKey)?.unit ?? .c
    }

    private func sensorVisual(for device: DiscoveredDevice, profile: DeviceProfile?, savedSensor: SavedSensor?) -> NanoBeaconSensorVisual {
        NanoBeaconSensorVisualResolver.resolve(
            device: device,
            profile: profile,
            savedSensor: savedSensor,
            hasLogging: profile?.importAdvSetId != nil && ((profile?.tempDataLength ?? 0) > 0)
        )
    }

    private func addSensor(_ device: DiscoveredDevice) {
        addedStore.add(device.deviceKey)
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(.success)
        selectedForRename = device
        renameText = ""
    }

    private func saveRename(for device: DiscoveredDevice) {
        guard var profile = profileStore.profile(for: device.deviceKey) else { return }
        profile.customName = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        profileStore.update(profile)
        selectedForRename = nil
    }

    private func removeSensors(at offsets: IndexSet) {
        let keys = offsets.map { addedSensors[$0].deviceKey }
        if keys.count == 1 {
            pendingRemovalKey = keys[0]
        } else {
            keys.forEach { addedStore.remove($0) }
        }
    }

    private func placeholderDevice(for key: String, localName: String, customName: String?, displayName: String? = nil) -> DiscoveredDevice {
        DiscoveredDevice(
            id: key,
            deviceKey: key,
            uuid: key,
            mac: nil,
            advertisedLocalName: localName,
            advertisedName: localName,
            customName: customName,
            displayName: displayName ?? (customName ?? localName),
            companyIds: [],
            rawAdvHex: nil,
            manufacturerSummary: nil,
            temperatureC: nil,
            rssi: -100,
            firstSeenAt: Date.distantPast,
            lastSeen: Date.distantPast,
            isViolation: false,
            isConnected: false,
            manufacturerDataLength: nil,
            payloadLength: nil,
            companyId: nil,
            batteryVoltage: nil,
            gpioStateHigh: nil,
            gpioLastUpdated: nil,
            companyMatch: nil,
            manufacturerData: nil,
                    filteredReason: nil
        )
    }

    private func advSetId(from key: String) -> Int? {
        guard let range = key.range(of: "#adv", options: .caseInsensitive) else { return nil }
        let suffix = key[range.upperBound...]
        return Int(suffix)
    }

    private func preferredIdentity(saved: SavedSensor, profile: DeviceProfile) -> String {
        let expected = saved.expectedLocalName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !expected.isEmpty, !isTechnicalIdentity(expected) {
            return expected
        }
        let local = profile.localName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !local.isEmpty, !isTechnicalIdentity(local) {
            return local
        }
        return "Sensor"
    }

    private func isTechnicalIdentity(_ value: String) -> Bool {
        let upper = value.uppercased()
        return upper.contains("|") || upper.contains("#ADV") || upper.hasPrefix("PERIPH|")
    }

    private func savedSensorSubtitle(savedSensor: SavedSensor?, profile: DeviceProfile?, device: DiscoveredDevice) -> String {
        var parts: [String] = []
        if let savedSensor {
            if savedSensor.isBDProvisioned {
                parts.append("Linked via QR")
            }
            let fileName = savedSensor.configFileName.trimmingCharacters(in: .whitespacesAndNewlines)
            let lowered = fileName.lowercased()
            if !fileName.isEmpty, lowered != "manual", lowered != "legacy", lowered != "qr" {
                parts.append(fileName)
            }
        }
        if let profile, let advSet = profile.importAdvSetId {
            parts.append("AdvSet \(advSet)")
        }
        if let localName = device.advertisedName, !localName.isEmpty, localName != device.displayName {
            parts.append(localName)
        }
        let recognition = NanoBeaconRecognitionResolver.resolve(profile: profile, savedSensor: savedSensor, isConfigured: profile != nil || savedSensor != nil)
        return ([recognition.text] + parts).joined(separator: " • ")
    }

    private func nearbySubtitle(for device: DiscoveredDevice) -> String {
        let advertised = device.advertisedName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !advertised.isEmpty, advertised != device.displayName {
            return advertised
        }
        let local = device.advertisedLocalName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !local.isEmpty, local != device.displayName {
            return local
        }
        return "Unrecognized • Nearby broadcast"
    }

    @ViewBuilder
    private func nearbyFilterChip(text: String, tint: Color = AppStyle.accent) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundColor(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(tint.opacity(0.10))
            .clipShape(Capsule())
    }
}

private struct NanoBeaconDashboardHeaderView: View {
    let onOpenAddOptions: () -> Void
    let onOpenAddByQR: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("My NanoBeacon Sensors")
                        .font(.title2.weight(.bold))
                        .foregroundColor(AppStyle.primaryText)
                    Text("Live broadcasts from nearby recognized sensors")
                        .font(.subheadline)
                        .foregroundColor(AppStyle.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(AppStyle.primaryText)
                        .frame(width: 42, height: 42)
                        .background(AppStyle.cardBackground)
                        .clipShape(Circle())
                        .shadow(color: AppStyle.shadow, radius: 6, x: 0, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }

            HStack(spacing: 10) {
                Button(action: onOpenAddOptions) {
                    Label("Add Sensor", systemImage: "plus")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AppStyle.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onOpenAddByQR) {
                    Label("Add by QR", systemImage: "qrcode.viewfinder")
                        .font(.headline)
                        .foregroundColor(AppStyle.primaryText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(AppStyle.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(AppStyle.primaryText.opacity(0.06), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
}

private struct NanoBeaconSummaryStripView: View {
    let stats: DashboardView.SummaryStats

    var body: some View {
        HStack(spacing: 12) {
            summaryItem(title: "Recognized", value: "\(stats.configured)", icon: "sensor.tag.radiowaves.forward", tint: AppStyle.accent)
            summaryItem(title: "Seen Recently", value: "\(stats.connected)", icon: "dot.radiowaves.left.and.right", tint: Color(red: 0.18, green: 0.62, blue: 0.43))
            summaryItem(title: "Alerts", value: "\(stats.alerts)", icon: "exclamationmark.triangle", tint: AppStyle.warning)
        }
    }

    @ViewBuilder
    private func summaryItem(title: String, value: String, icon: String, tint: Color) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundColor(tint)
                Text(value)
                    .font(.title3.weight(.bold))
                    .foregroundColor(AppStyle.primaryText)
                Text(title)
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct NanoBeaconSensorCardView: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit
    let alertsEnabled: Bool
    let temperatureSupported: Bool
    let vccSupported: Bool
    let gpioSupported: Bool
    let iconVisual: NanoBeaconSensorVisual
    let subtitle: String
    let savedSensor: SavedSensor?

    private var recognition: NanoBeaconRecognitionLabel {
        let hasParsing = temperatureSupported || vccSupported || gpioSupported
        return NanoBeaconRecognitionResolver.resolve(profile: nil, savedSensor: savedSensor, isConfigured: hasParsing || savedSensor != nil)
    }

    private var lastSeenText: String {
        if device.lastSeen == Date.distantPast {
            return "Last update: —"
        }
        let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
        return "Last update: \(seconds)s ago"
    }

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 16) {
                NanoBeaconSensorIconView(visual: iconVisual, size: 62)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(device.displayName)
                                .font(.headline)
                                .foregroundColor(AppStyle.primaryText)
                                .lineLimit(2)
                            Text(subtitle)
                                .font(.caption)
                                .foregroundColor(AppStyle.secondaryText)
                                .lineLimit(2)
                        }
                        Spacer()
                        StatusPill(text: recognition.text, color: recognition.tint)
                    }

                    if temperatureSupported || vccSupported || gpioSupported {
                        HStack(alignment: .center, spacing: 12) {
                            if temperatureSupported {
                                temperatureMetric
                            }
                            if vccSupported || gpioSupported {
                                VStack(alignment: .leading, spacing: 8) {
                                    if vccSupported {
                                        sensorMetaChip(icon: "battery.100", text: device.batteryVoltage.map { String(format: "%.2f V", $0) } ?? "Battery —")
                                    }
                                    if gpioSupported {
                                        sensorMetaChip(
                                            icon: "switch.2",
                                            text: device.gpioStateHigh.map { $0 ? "GPIO HIGH" : "GPIO LOW" } ?? "GPIO —",
                                            tint: device.gpioStateHigh == true ? AppStyle.warning : AppStyle.secondaryText
                                        )
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Text(lastSeenText)
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        if alertsEnabled {
                            Text("Alerts enabled")
                                .font(.caption)
                                .foregroundColor(AppStyle.accent)
                        }
                        if device.companyMatch == false {
                            Text("Company mismatch")
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }
                    }
                }
            }
        }
    }

    private var temperatureMetric: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            if let temperature = device.temperatureC {
                let display = TemperatureConverter.toDisplay(temperature, unit: unit)
                Text(String(format: "%.1f", display))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundColor(AppStyle.primaryText)
                Text(TemperatureConverter.symbol(for: unit))
                    .font(.headline)
                    .foregroundColor(AppStyle.secondaryText)
            } else {
                Text("—")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundColor(AppStyle.secondaryText)
            }
        }
    }

    @ViewBuilder
    private func sensorMetaChip(icon: String, text: String, tint: Color = AppStyle.secondaryText) -> some View {
        Label {
            Text(text)
                .lineLimit(1)
        } icon: {
            Image(systemName: icon)
        }
        .font(.caption)
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(tint.opacity(0.10))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

private struct NanoBeaconNearbyRowView: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit
    let iconVisual: NanoBeaconSensorVisual
    let isStrongest: Bool
    let subtitle: String
    let onAdd: () -> Void

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                NanoBeaconSensorIconView(visual: iconVisual, size: 50)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(device.displayName)
                            .font(.headline)
                            .foregroundColor(AppStyle.primaryText)
                            .lineLimit(2)
                        if isStrongest {
                            Text("Strongest nearby")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppStyle.accent.opacity(0.12))
                                .foregroundColor(AppStyle.accent)
                                .clipShape(Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                        .lineLimit(1)

                    HStack(spacing: 10) {
                        infoChip(icon: "dot.radiowaves.left.and.right", text: rssiText, tint: rssiColor)
                        infoChip(icon: "clock", text: lastSeenText, tint: AppStyle.secondaryText)
                    }

                    if let gpio = device.gpioStateHigh {
                        HStack(spacing: 8) {
                            infoChip(icon: "switch.2", text: gpio ? "GPIO HIGH" : "GPIO LOW", tint: gpio ? AppStyle.warning : AppStyle.secondaryText)
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 10) {
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(statusColor)
                    Button("Add") {
                        onAdd()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private var statusText: String {
        if Date().timeIntervalSince(device.lastSeen) >= NanoBeaconFreshness.recentlySeenInterval {
            return "Not seen recently"
        }
        return "Scanning"
    }

    private var statusColor: Color {
        AppStyle.secondaryText
    }

    private var rssiText: String {
        if device.rssi <= -127 { return "RSSI —" }
        return "\(device.rssi) dBm"
    }

    private var rssiColor: Color {
        switch device.rssi {
        case -60...0:
            return AppStyle.accent
        case -75..<(-60):
            return AppStyle.primaryText
        default:
            return AppStyle.secondaryText
        }
    }

    private var lastSeenText: String {
        if device.lastSeen == Date.distantPast {
            return "Last seen —"
        }
        let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
        return "\(seconds)s ago"
    }

    @ViewBuilder
    private func infoChip(icon: String, text: String, tint: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.caption2)
            .foregroundColor(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(tint.opacity(0.10))
            .clipShape(Capsule())
    }
}
private struct RenameSensorSheet: View {
    let device: DiscoveredDevice
    @Binding var renameText: String
    let onSave: () -> Void

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Name this sensor")
                .font(.title3)
                .fontWeight(.semibold)

            TextField("Custom name", text: $renameText)
                .textFieldStyle(.roundedBorder)

            HStack(spacing: 8) {
                ForEach(["Living Room", "Garage", "Office", "Kitchen"], id: \.self) { suggestion in
                    Button(suggestion) {
                        renameText = suggestion
                    }
                    .buttonStyle(.bordered)
                }
            }

            Button("Save") {
                onSave()
            }
            .buttonStyle(.borderedProminent)

            Spacer()
        }
        .padding()
    }

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack {
                    content
                        .navigationTitle(device.advertisedName ?? "Sensor")
                        .navigationBarTitleDisplayMode(.inline)
                }
            } else {
                NavigationView {
                    content
                        .navigationBarTitle(device.advertisedName ?? "Sensor", displayMode: .inline)
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }
    }
}

private struct ScrollContentBackgroundHiddenIfAvailable: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.scrollContentBackground(.hidden)
        } else {
            content
        }
    }
}
enum BDAddressNormalizer {
    static func normalize(_ raw: String) -> String? {
        BLEParser.normalizeBdAddress(input: raw)
    }

    static func canonical(_ raw: String) -> String? {
        guard let normalized = normalize(raw) else { return nil }
        return BLEParser.formatBdAddress(normalized: normalized)
    }
}

private struct QRMatchResult {
    let device: DiscoveredDevice
    let endianness: BDEndianness
    let matchedBdAddress: String
}

private struct QRDiagnosticCandidate: Identifiable {
    let id: String
    let source: String
    let normal: String
    let reversed: String
    let matched: Bool
}

private struct QRDiagnosticEntry: Identifiable {
    let id: String
    let peripheralUUID: String
    let displayName: String
    let rssi: Int
    let manufacturerLength: Int
    let manufacturerPrefixHex: String
    let matched: Bool
    let matchedBdAddress: String?
    let candidates: [QRDiagnosticCandidate]
}

struct AddByQRView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var bleManager: BLEObserverManager
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var addedStore: AddedSensorsStore
    @EnvironmentObject private var profileStore: DeviceProfileStore

    @State private var scannedBd: String?
    @State private var validationError: String?
    @State private var manualInput: String = ""
    @State private var matchCandidate: QRMatchResult?
    @State private var searchingStart: Date = Date()
    @State private var diagnostics: [String] = []
    @State private var diagnosticEntries: [QRDiagnosticEntry] = []
    @State private var showDiagnostics = false
    @State private var lastScanValue: String?
    @State private var lastScanAt: Date = .distantPast
    @State private var lastRefreshAt: Date = .distantPast
    @State private var showQrLearnMore = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ZStack {
                    QRScannerView { raw in
                        handleScan(raw)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AppStyle.accent.opacity(0.9), lineWidth: 2)
                        .frame(width: 220, height: 220)
                }
                .frame(height: 280)

                TextField("Paste/Enter BD address", text: $manualInput)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        handleScan(manualInput)
                    }

                Button("Use This BD Address") {
                    handleScan(manualInput)
                }
                .buttonStyle(.bordered)

                qrRequirementNote

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Expected BD Address")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        Text(scannedBd ?? "—")
                            .font(.headline)

                        if let matchCandidate {
                            Divider()
                            HStack(alignment: .top, spacing: 12) {
                                NanoBeaconSensorIconView(
                                    visual: NanoBeaconSensorVisualResolver.resolve(
                                        profile: nil,
                                        savedSensor: SavedSensor(
                                            id: "__qr_preview__",
                                            expectedLocalName: matchCandidate.device.displayName,
                                            displayName: nil,
                                            configFileName: "QR",
                                            expectedBdAddress: scannedBd,
                                            isBDProvisioned: true,
                                            bdMatchEndianness: matchCandidate.endianness,
                                            tempOffset: nil,
                                            tempLen: nil,
                                            vccOffset: nil,
                                            vccLen: nil,
                                            gpioOffset: nil,
                                            gpioLen: nil,
                                            createdAt: Date()
                                        ),
                                        hasTemperature: matchCandidate.device.temperatureC != nil,
                                        hasVcc: matchCandidate.device.batteryVoltage != nil,
                                        hasGpio: matchCandidate.device.gpioStateHigh != nil,
                                        gpioHigh: matchCandidate.device.gpioStateHigh == true,
                                        hasLogging: false,
                                        isRecentlySeen: Date().timeIntervalSince(matchCandidate.device.lastSeen) <= NanoBeaconFreshness.recentlySeenInterval,
                                        isConfigured: true
                                    ),
                                    size: 50
                                )
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Found sensor")
                                        .font(.headline)
                                    if let advertised = matchCandidate.device.advertisedName, !advertised.isEmpty {
                                        Text(advertised)
                                    }
                                    Text("Matched BD Address: \(matchCandidate.matchedBdAddress)")
                                        .font(.subheadline)
                                }
                                Spacer(minLength: 0)
                            }
                            Text("\(matchCandidate.device.rssi <= -127 ? "RSSI —" : "RSSI \(matchCandidate.device.rssi)")  •  Seen \(max(0, Int(Date().timeIntervalSince(matchCandidate.device.lastSeen))))s ago")
                                .font(.caption)
                                .foregroundColor(AppStyle.secondaryText)
                            Text("Peripheral UUID: \(matchCandidate.device.uuid)")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Text("Match order: \(matchCandidate.endianness == .normal ? "normal" : "reversed")")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Button("Add Sensor") {
                                addSensor(matchCandidate)
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            Text("Searching…")
                                .font(.headline)
                            Text("Waiting for a matching broadcast packet…")
                                .font(.subheadline)
                                .foregroundColor(AppStyle.primaryText)
                            Text(helpText)
                                .font(.caption)
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                }

                if scannedBd != nil {
                    Button("Scan Another QR") {
                        resetScanState()
                    }
                    .buttonStyle(.bordered)
                }

                if scannedBd != nil {
                    Button(showDiagnostics ? "Hide diagnostics" : "Show diagnostics") {
                        showDiagnostics.toggle()
                        if showDiagnostics {
                            refreshMatch()
                        }
                    }
                    .buttonStyle(.bordered)
                }

                if showDiagnostics {
                    diagnosticsView
                }

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundColor(AppStyle.warning)
                }
            }
            .padding()
        }
        .navigationTitle("Add by QR")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            bleManager.beginQRDiscoverySession()
            searchingStart = Date()
            refreshMatch()
        }
        .onDisappear {
            bleManager.endQRDiscoverySession()
        }
        .onReceive(bleManager.$qrDevicesSnapshot) { _ in
            guard scannedBd != nil else { return }
            let now = Date()
            guard now.timeIntervalSince(lastRefreshAt) >= 0.2 else { return }
            lastRefreshAt = now
            refreshMatch()
        }
    }

    private var qrRequirementNote: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Label("QR Matching Requirement", systemImage: "info.circle")
                    .font(.headline)
                    .foregroundColor(AppStyle.primaryText)
                Text("This feature works only if the sensor includes its BD/MAC address in the BLE advertising payload. If the address is not broadcast, the device cannot be detected by QR matching.")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                DisclosureGroup(isExpanded: $showQrLearnMore) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("iOS does not expose real Bluetooth MAC addresses to apps.")
                        Text("QR provisioning matches against BD/MAC bytes embedded in the sensor payload, not against a system MAC address.")
                    }
                    .font(.caption2)
                    .foregroundColor(AppStyle.secondaryText)
                    .padding(.top, 4)
                } label: {
                    Text("Learn more")
                        .font(.caption)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    private var diagnosticsView: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Diagnostics")
                    .font(.headline)
                if let expected = scannedBd {
                    Text("Expected BD: \(expected)")
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                }
                if diagnostics.isEmpty && diagnosticEntries.isEmpty {
                    Text("No diagnostics yet.")
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                } else {
                    ForEach(diagnostics, id: \.self) { line in
                        Text(line)
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                    ForEach(diagnosticEntries) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            Divider()
                            Text(entry.displayName)
                                .font(.subheadline)
                            Text("Peripheral UUID: \(entry.peripheralUUID)")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Text("RSSI: \(entry.rssi)")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Text("manufacturerData length: \(entry.manufacturerLength)")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Text("first bytes: \(entry.manufacturerPrefixHex)")
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            Text(entry.matched ? "Matched: \(entry.matchedBdAddress ?? "—")" : "Matched: no")
                                .font(.caption2)
                                .foregroundColor(entry.matched ? AppStyle.accent : AppStyle.secondaryText)
                            if entry.candidates.isEmpty {
                                Text("No BD candidates extracted")
                                    .font(.caption2)
                                    .foregroundColor(AppStyle.secondaryText)
                            } else {
                                ForEach(entry.candidates) { candidate in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(candidate.source)")
                                            .font(.caption2)
                                            .foregroundColor(AppStyle.primaryText)
                                        Text("normal: \(candidate.normal)")
                                            .font(.caption2)
                                            .foregroundColor(AppStyle.secondaryText)
                                        Text("reversed: \(candidate.reversed)")
                                            .font(.caption2)
                                            .foregroundColor(AppStyle.secondaryText)
                                        Text(candidate.matched ? "match: yes" : "match: no")
                                            .font(.caption2)
                                            .foregroundColor(candidate.matched ? AppStyle.accent : AppStyle.secondaryText)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var helpText: String {
        let elapsed = Int(Date().timeIntervalSince(searchingStart))
        if elapsed < 10 {
            return "QR matching requires the sensor to broadcast its BD/MAC address in the advertising payload."
        }
        return "No matching device found. Ensure the sensor is powered on and broadcasting its BD address. If the address is not included in the payload, QR matching will not work."
    }

    private func handleScan(_ raw: String) {
        let rawValue = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let normalized = BDAddressNormalizer.normalize(rawValue) else {
            validationError = "Invalid BD address QR. Expected 12 hex characters."
            return
        }
        let canonical = BLEParser.formatBdAddress(normalized: normalized)
#if DEBUG
        print("QR raw scanned: \(raw)")
        print("QR normalized BD: \(normalized)")
        print("QR canonical BD: \(canonical)")
#endif
        let now = Date()
        if canonical == lastScanValue, now.timeIntervalSince(lastScanAt) < 1.0 {
            return
        }
        lastScanValue = canonical
        lastScanAt = now
        validationError = nil
        manualInput = canonical
        scannedBd = canonical
        searchingStart = Date()
        refreshMatch()
    }

    private func resetScanState() {
        scannedBd = nil
        manualInput = ""
        validationError = nil
        matchCandidate = nil
        diagnostics = []
        diagnosticEntries = []
        searchingStart = Date()
    }

    private func refreshMatch() {
        guard let expected = scannedBd,
              let normalizedExpected = BLEParser.normalizeBdAddress(input: expected) else {
            matchCandidate = nil
            diagnostics = []
            diagnosticEntries = []
            return
        }

        let devices = bleManager.qrDevicesSnapshot
        matchCandidate = bestMatch(in: devices, normalizedExpected: normalizedExpected)

        guard showDiagnostics else {
            diagnostics = []
            diagnosticEntries = []
            return
        }

        diagnostics = [
            "Recent advertisements: \(devices.count)",
            "Configured BD offset: \(settings.snapshot.bdAddressOffsetFromCompanyId.map(String.init) ?? "not set")",
            "Configured BD length: \(settings.snapshot.bdAddressLength)"
        ]

        let recentDevices = Array(devices.prefix(8))
        let inspected = recentDevices.compactMap { device -> (QRDiagnosticEntry, QRMatchResult?)? in
            guard let manufacturerData = device.manufacturerData else { return nil }
            let inspection = inspectAdvertisement(device: device, manufacturerData: manufacturerData, normalizedExpected: normalizedExpected)
            return (inspection.entry, inspection.match)
        }

        diagnosticEntries = inspected.map { $0.0 }
    }

    private func bestMatch(in devices: [DiscoveredDevice], normalizedExpected: String) -> QRMatchResult? {
        var best: QRMatchResult?
        for device in devices {
            guard let candidate = fastMatch(for: device, normalizedExpected: normalizedExpected) else { continue }
            guard let currentBest = best else {
                best = candidate
                continue
            }
            if candidate.device.rssi > currentBest.device.rssi ||
                (candidate.device.rssi == currentBest.device.rssi && candidate.device.lastSeen > currentBest.device.lastSeen) {
                best = candidate
            }
        }
        return best
    }

    private func fastMatch(for device: DiscoveredDevice, normalizedExpected: String) -> QRMatchResult? {
        guard let manufacturerData = device.manufacturerData else { return nil }
        let expectedCanonical = BLEParser.formatBdAddress(normalized: normalizedExpected)

        if let offset = settings.snapshot.bdAddressOffsetFromCompanyId,
           let direct = BLEParser.extractEmbeddedBdAddressCandidates(
                from: manufacturerData,
                offsetFromCompanyId: offset,
                length: settings.snapshot.bdAddressLength
           ) {
            if direct.normal == expectedCanonical {
                return QRMatchResult(device: device, endianness: .normal, matchedBdAddress: direct.normal)
            }
            if direct.reversed == expectedCanonical {
                return QRMatchResult(device: device, endianness: .reversed, matchedBdAddress: direct.reversed)
            }
        }

        let bytes = Array(manufacturerData)
        guard bytes.count >= 6 else { return nil }
        for start in 0...(bytes.count - 6) {
            let slice = Array(bytes[start..<(start + 6)])
            let normal = BLEParser.formatMac(slice, reversed: false)
            if normal == expectedCanonical {
                return QRMatchResult(device: device, endianness: .normal, matchedBdAddress: normal)
            }
            let reversed = BLEParser.formatMac(slice, reversed: true)
            if reversed == expectedCanonical {
                return QRMatchResult(device: device, endianness: .reversed, matchedBdAddress: reversed)
            }
        }
        return nil
    }

    private func inspectAdvertisement(device: DiscoveredDevice, manufacturerData: Data, normalizedExpected: String) -> (entry: QRDiagnosticEntry, match: QRMatchResult?) {
        var candidates: [QRDiagnosticCandidate] = []
        let expectedCanonical = BLEParser.formatBdAddress(normalized: normalizedExpected)
        var foundMatch: QRMatchResult?

        if let offset = settings.snapshot.bdAddressOffsetFromCompanyId,
           let direct = BLEParser.extractEmbeddedBdAddressCandidates(
                from: manufacturerData,
                offsetFromCompanyId: offset,
                length: settings.snapshot.bdAddressLength
           ) {
            let matched = direct.normal == expectedCanonical || direct.reversed == expectedCanonical
            candidates.append(
                QRDiagnosticCandidate(
                    id: "offset-\(device.uuid)-\(offset)",
                    source: "configured offset \(offset)",
                    normal: direct.normal,
                    reversed: direct.reversed,
                    matched: matched
                )
            )
            if foundMatch == nil {
                if direct.normal == expectedCanonical {
                    foundMatch = QRMatchResult(device: device, endianness: .normal, matchedBdAddress: direct.normal)
                } else if direct.reversed == expectedCanonical {
                    foundMatch = QRMatchResult(device: device, endianness: .reversed, matchedBdAddress: direct.reversed)
                }
            }
        }

        let bytes = Array(manufacturerData)
        if bytes.count >= 6 {
            let maxWindows = min(bytes.count - 5, 24)
            for start in 0..<maxWindows {
                let slice = Array(bytes[start..<(start + 6)])
                let normal = BLEParser.formatMac(slice, reversed: false)
                let reversed = BLEParser.formatMac(slice, reversed: true)
                let matched = normal == expectedCanonical || reversed == expectedCanonical
                candidates.append(
                    QRDiagnosticCandidate(
                        id: "window-\(device.uuid)-\(start)",
                        source: "window \(start)",
                        normal: normal,
                        reversed: reversed,
                        matched: matched
                    )
                )
                if foundMatch == nil {
                    if normal == expectedCanonical {
                        foundMatch = QRMatchResult(device: device, endianness: .normal, matchedBdAddress: normal)
                    } else if reversed == expectedCanonical {
                        foundMatch = QRMatchResult(device: device, endianness: .reversed, matchedBdAddress: reversed)
                    }
                }
            }
            if bytes.count - 5 > maxWindows {
                candidates.append(
                    QRDiagnosticCandidate(
                        id: "window-\(device.uuid)-more",
                        source: "additional windows truncated",
                        normal: "—",
                        reversed: "—",
                        matched: false
                    )
                )
            }
        }

        let prefixHex = Array(manufacturerData.prefix(16)).map { String(format: "%02X", $0) }.joined(separator: " ")
        let entry = QRDiagnosticEntry(
            id: device.uuid,
            peripheralUUID: device.uuid,
            displayName: device.displayName,
            rssi: device.rssi,
            manufacturerLength: manufacturerData.count,
            manufacturerPrefixHex: prefixHex,
            matched: foundMatch != nil,
            matchedBdAddress: foundMatch?.matchedBdAddress,
            candidates: candidates
        )
        return (entry, foundMatch)
    }


    private func addSensor(_ match: QRMatchResult) {
        guard let expectedBd = scannedBd else { return }
        let sensorId = "BD|\(expectedBd.replacingOccurrences(of: ":", with: ""))"

        var profile = profileStore.profile(for: sensorId, localName: match.device.advertisedName ?? expectedBd, mac: nil)
        if profile.localName.isEmpty {
            profile.localName = match.device.advertisedName ?? expectedBd
        }
        profileStore.update(profile)

        let saved = SavedSensor(
            id: sensorId,
            expectedLocalName: match.device.advertisedName ?? expectedBd,
            displayName: profile.customName.isEmpty ? nil : profile.customName,
            configFileName: "QR",
            expectedBdAddress: expectedBd,
            isBDProvisioned: true,
            bdMatchEndianness: match.endianness,
            tempOffset: nil,
            tempLen: nil,
            vccOffset: nil,
            vccLen: nil,
            gpioOffset: nil,
            gpioLen: nil,
            createdAt: Date()
        )
        addedStore.addOrUpdate(saved)
        dismiss()
    }
}


private struct QRScannerView: UIViewControllerRepresentable {
    let onCodeScanned: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let controller = QRScannerViewController()
        controller.onCodeScanned = onCodeScanned
        return controller
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {}
}

private final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeScanned: ((String) -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let focusReticle = UIView()
    private var lastHapticValue: String?
    private var lastForwardedValue: String?
    private var lastForwardedAt: Date = .distantPast

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTapToFocus(_:)))
        view.addGestureRecognizer(tap)
        focusReticle.frame = CGRect(x: 0, y: 0, width: 72, height: 72)
        focusReticle.layer.cornerRadius = 10
        focusReticle.layer.borderWidth = 2
        focusReticle.layer.borderColor = UIColor.systemYellow.cgColor
        focusReticle.alpha = 0
        view.addSubview(focusReticle)
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            guard granted, let self else { return }
            DispatchQueue.main.async { self.configureSession() }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    private func configureSession() {
        guard previewLayer == nil else { return }
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            return
        }
        session.beginConfiguration()
        if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }
        if device.isFocusModeSupported(.continuousAutoFocus) || device.isExposureModeSupported(.continuousAutoExposure) {
            try? device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isAutoFocusRangeRestrictionSupported {
                device.autoFocusRangeRestriction = .near
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
            device.isSubjectAreaChangeMonitoringEnabled = true
            device.unlockForConfiguration()
        }
        session.addInput(input)

        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else { return }
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        output.metadataObjectTypes = [.qr]
        session.commitConfiguration()

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        session.startRunning()
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let value = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
        let now = Date()
        if value == lastForwardedValue, now.timeIntervalSince(lastForwardedAt) < 0.9 {
            return
        }
        lastForwardedValue = value
        lastForwardedAt = now
        if value != lastHapticValue {
            lastHapticValue = value
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        onCodeScanned?(value)
    }

    @objc private func handleTapToFocus(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: view)
        showReticle(at: point)
        guard let previewLayer,
              let deviceInput = session.inputs.first as? AVCaptureDeviceInput else { return }
        let device = deviceInput.device
        let focusPoint = previewLayer.captureDevicePointConverted(fromLayerPoint: point)
        try? device.lockForConfiguration()
        if device.isFocusPointOfInterestSupported {
            device.focusPointOfInterest = focusPoint
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            } else if device.isFocusModeSupported(.autoFocus) {
                device.focusMode = .autoFocus
            }
        }
        if device.isExposurePointOfInterestSupported {
            device.exposurePointOfInterest = focusPoint
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            } else if device.isExposureModeSupported(.autoExpose) {
                device.exposureMode = .autoExpose
            }
        }
        device.unlockForConfiguration()
    }

    private func showReticle(at point: CGPoint) {
        focusReticle.center = point
        focusReticle.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
        focusReticle.alpha = 1
        UIView.animate(withDuration: 0.2, animations: {
            self.focusReticle.transform = .identity
        }) { _ in
            UIView.animate(withDuration: 0.5) {
                self.focusReticle.alpha = 0
            }
        }
    }
}
