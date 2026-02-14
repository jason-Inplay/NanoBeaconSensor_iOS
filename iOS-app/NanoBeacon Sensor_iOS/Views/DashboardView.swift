import SwiftUI
import UIKit
import AVFoundation

struct DashboardView: View {
    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var addedStore: AddedSensorsStore
    @EnvironmentObject var profileStore: DeviceProfileStore

    @State private var showAddSensor = false
    @State private var showNearby = false
    @State private var selectedForRename: DiscoveredDevice?
    @State private var renameText: String = ""
    @State private var pendingRemovalKey: String?
    @State private var showSettings = false
    @State private var showAddByQR = false
    @State private var showAddOptions = false

    var body: some View {
        List {
            Section {
                header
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
                        let alertsEnabled = profile?.enableThresholdAlerts ?? false
                        let temperatureSupported = (profile?.tempDataLength ?? 0) > 0
                        let vccSupported = (profile?.vccDataLength ?? 0) > 0
                        let gpioSupported = (profile?.gpioDataLength ?? 0) > 0
                        NavigationLink {
                            DeviceDetailView(deviceId: device.id, mac: device.mac)
                        } label: {
                            SensorCard(
                                device: device,
                                unit: profileUnit(for: device),
                                alertsEnabled: alertsEnabled,
                                temperatureSupported: temperatureSupported,
                                vccSupported: vccSupported,
                                gpioSupported: gpioSupported
                            )
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                    }
                    .onDelete(perform: removeSensors)
                }
            }

            if !nearbyDevices.isEmpty {
                Section {
                    DisclosureGroup(isExpanded: $showNearby) {
                        VStack(spacing: 10) {
                            ForEach(nearbyDevices) { device in
                                NearbyRow(device: device, unit: profileUnit(for: device)) {
                                    addSensor(device)
                                }
                            }
                        }
                        .padding(.top, 8)
                    } label: {
                        HStack {
                            Text("Nearby Devices")
                                .font(.headline)
                            Spacer()
                            Text("Not added")
                                .font(.caption)
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                    .padding()
                    .background(AppStyle.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: AppStyle.shadow, radius: 8, x: 0, y: 4)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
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
        case .poweredOff, .unauthorized:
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
        DashboardHeaderView(
            onOpenAddOptions: {
                showAddOptions = true
            },
            onOpenSettings: {
                // Ensure settings navigation has no side effect on Add Sensor scanning flow.
                showAddSensor = false
                showSettings = true
            }
        )
    }

    private var emptyState: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: "sensor.tag.radiowaves.forward")
                        .font(.system(size: 32))
                        .foregroundColor(AppStyle.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No sensors added yet")
                            .font(.headline)
                        Text("Tap Add Sensor to scan for nearby IN120 devices")
                            .font(.subheadline)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var addedSensors: [DiscoveredDevice] {
        return addedStore.sensors.compactMap { saved in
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
                    isViolation: false,
                    isConnected: live.companyMatch && Date().timeIntervalSince(live.lastSeen) <= 10,
                    manufacturerDataLength: nil,
                    payloadLength: nil,
                    companyId: live.companyId,
                    batteryVoltage: live.batteryVoltage,
                    gpioStateHigh: live.gpioStateHigh,
                    gpioLastUpdated: live.gpioLastUpdated,
                    companyMatch: live.companyMatch,
                    manufacturerData: nil
                )
            }

            return placeholderDevice(for: key, localName: baseName, customName: custom, displayName: display)
        }
    }

    private var nearbyDevices: [DiscoveredDevice] {
        // Build a snapshot of nearby devices from BLE manager without using @Published dynamic member access.
        // Start from any available live devices and convert them into DiscoveredDevice entries, then filter out added ones.
        let liveDevices: [DiscoveredDevice] = bleManager.liveDevicesByKey.values.map { live in
            let key = live.deviceKey
            let profile = profileStore.profile(for: key)
            let custom = profile?.customName.isEmpty == false ? profile?.customName : nil
            // Derive advertised and display names from profile when available; otherwise fall back to key.
            let advertised = profile?.localName ?? key
            let display = custom ?? advertised
            return DiscoveredDevice(
                id: key,
                deviceKey: key,
                uuid: key,
                mac: profile?.mac,
                advertisedLocalName: advertised,
                advertisedName: advertised,
                customName: custom,
                displayName: display,
                companyIds: live.companyId.map { Set([$0]) } ?? [],
                rawAdvHex: nil,
                manufacturerSummary: live.companyId.map { String(format: "CID 0x%04X", $0) },
                temperatureC: live.temperatureC,
                rssi: live.rssi,
                firstSeenAt: live.lastSeen,
                lastSeen: live.lastSeen,
                isViolation: false,
                isConnected: live.companyMatch && Date().timeIntervalSince(live.lastSeen) <= 10,
                manufacturerDataLength: nil,
                payloadLength: nil,
                companyId: live.companyId,
                batteryVoltage: live.batteryVoltage,
                gpioStateHigh: live.gpioStateHigh,
                gpioLastUpdated: live.gpioLastUpdated,
                companyMatch: live.companyMatch,
                manufacturerData: nil
            )
        }
        return liveDevices.filter { !addedStore.isAdded($0.deviceKey) }
    }

    private func profileUnit(for device: DiscoveredDevice) -> TemperatureUnit {
        profileStore.profile(for: device.deviceKey)?.unit ?? .c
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
            manufacturerData: nil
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
}

private struct DashboardHeaderView: View {
    let onOpenAddOptions: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("My NanoBeacon Sensors")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(AppStyle.primaryText)
                Text("Connected means detected + receiving broadcasts.")
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)
                    .lineLimit(2)
            }

            Spacer()

            HStack(spacing: 10) {
                Button(action: onOpenAddOptions) {
                    Text("Add Sensor")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(AppStyle.accent)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(AppStyle.primaryText)
                        .frame(width: 40, height: 40)
                        .background(AppStyle.cardBackground)
                        .clipShape(Circle())
                        .shadow(color: AppStyle.shadow, radius: 6, x: 0, y: 3)
                }
                .buttonStyle(.plain)
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }
}

private struct SensorCard: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit
    let alertsEnabled: Bool
    let temperatureSupported: Bool
    let vccSupported: Bool
    let gpioSupported: Bool

    private var lastSeenText: String {
        if device.lastSeen == Date.distantPast {
            return "Last update: —"
        } else {
            let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
            return "Last update: \(seconds)s ago"
        }
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(device.displayName)
                            .font(.headline)
                        Text(device.advertisedName ?? device.id)
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                    Spacer()
                    StatusPill(text: device.isConnected ? "Connected" : "Not in range", color: device.isConnected ? AppStyle.accent : AppStyle.secondaryText)
                }

                if temperatureSupported {
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        if let temperature = device.temperatureC {
                            let display = TemperatureConverter.toDisplay(temperature, unit: unit)
                            Text(String(format: "%.1f", display))
                                .font(.system(size: 34, weight: .semibold, design: .rounded))
                            Text(TemperatureConverter.symbol(for: unit))
                                .font(.headline)
                                .foregroundColor(AppStyle.secondaryText)
                        } else {
                            Text("--")
                                .font(.system(size: 34, weight: .semibold, design: .rounded))
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                } else {
                    Text("Temperature: N/A")
                        .font(.subheadline)
                        .foregroundColor(AppStyle.secondaryText)
                }

                HStack(spacing: 12) {
                    if vccSupported, let voltage = device.batteryVoltage {
                        Label {
                            Text(String(format: "%.2f V", voltage))
                        } icon: {
                            Image(systemName: "battery.100")
                        }
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                    }

                    if gpioSupported, let gpio = device.gpioStateHigh {
                        Label {
                            Text(gpio ? "GPIO HIGH" : "GPIO LOW")
                        } icon: {
                            Image(systemName: "switch.2")
                        }
                        .font(.caption)
                        .foregroundColor(gpio ? AppStyle.accent : AppStyle.secondaryText)
                    }
                }

                Text(lastSeenText)
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)

                if device.companyMatch == false {
                    Text("Company ID unverified")
                        .font(.caption)
                        .foregroundColor(AppStyle.warning)
                }

                if alertsEnabled {
                    Text("Alerts enabled")
                        .font(.caption)
                        .foregroundColor(AppStyle.accent)
                }
            }
        }
    }
}

private struct NearbyRow: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit
    let onAdd: () -> Void

    var body: some View {
        Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(device.displayName)
                        .font(.headline)
                    Text(device.advertisedName ?? device.id)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                    Text(statusText)
                        .font(.caption2)
                        .foregroundColor(statusColor)
                    Text(lastSeenText)
                        .font(.caption2)
                        .foregroundColor(AppStyle.secondaryText)
                }
                Spacer()
                if let temperature = device.temperatureC {
                    let display = TemperatureConverter.toDisplay(temperature, unit: unit)
                    Text(String(format: "%.1f", display))
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                } else {
                    Text("--")
                        .foregroundColor(AppStyle.secondaryText)
                }
                Button("Add") {
                    onAdd()
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var statusText: String {
        if device.isConnected {
            return "Connected"
        }
        if Date().timeIntervalSince(device.lastSeen) >= 8 {
            return "Not seen recently"
        }
        return "Scanning"
    }

    private var statusColor: Color {
        device.isConnected ? AppStyle.accent : AppStyle.secondaryText
    }

    private var lastSeenText: String {
        if device.lastSeen == Date.distantPast {
            return "Last seen: —"
        }
        let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
        return "Last seen: \(seconds)s ago"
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
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = value.range(of: "bd=", options: .caseInsensitive) {
            value = String(value[range.upperBound...])
        }
        if value.uppercased().hasPrefix("BDADDR:") {
            value = String(value.dropFirst("BDADDR:".count))
        }
        return BLEParser.normalizedMacString(value)
    }
}

private struct QRMatchResult {
    let device: DiscoveredDevice
    let endianness: BDEndianness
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
    @State private var showDiagnostics = false
    @State private var lastScanValue: String?
    @State private var lastScanAt: Date = .distantPast
    @State private var lastRefreshAt: Date = .distantPast

    var body: some View {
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

            Button("Use This BD Address") {
                handleScan(manualInput)
            }
            .buttonStyle(.bordered)

            Card {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Expected BD Address")
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                    Text(scannedBd ?? "—")
                        .font(.headline)

                    if let matchCandidate {
                        Divider()
                        Text("Found sensor")
                            .font(.headline)
                        Text(matchCandidate.device.displayName)
                        Text("RSSI \(matchCandidate.device.rssi)  •  Seen \(max(0, Int(Date().timeIntervalSince(matchCandidate.device.lastSeen))))s ago")
                            .font(.caption)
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
                        Text(helpText)
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }
            }

            if scannedBd != nil {
                Button("Scan Another QR") {
                    scannedBd = nil
                    matchCandidate = nil
                    diagnostics = []
                    searchingStart = Date()
                }
                .buttonStyle(.bordered)
            }

            if scannedBd != nil {
                Button(showDiagnostics ? "Hide diagnostics" : "Show diagnostics") {
                    showDiagnostics.toggle()
                }
                .buttonStyle(.bordered)
            }

            if showDiagnostics {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Diagnostics")
                            .font(.headline)
                        if diagnostics.isEmpty {
                            Text("No diagnostics yet.")
                                .font(.caption)
                                .foregroundColor(AppStyle.secondaryText)
                        } else {
                            ForEach(diagnostics, id: \.self) { line in
                                Text(line)
                                    .font(.caption2)
                                    .foregroundColor(AppStyle.secondaryText)
                            }
                        }
                    }
                }
            }

            if let validationError {
                Text(validationError)
                    .font(.caption)
                    .foregroundColor(AppStyle.warning)
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Add by QR")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            searchingStart = Date()
            refreshMatch()
        }
        .onReceive(bleManager.$qrDevicesSnapshot) { _ in
            guard scannedBd != nil else { return }
            let now = Date()
            guard now.timeIntervalSince(lastRefreshAt) >= 0.35 else { return }
            lastRefreshAt = now
            refreshMatch()
        }
    }

    private var helpText: String {
        let elapsed = Int(Date().timeIntervalSince(searchingStart))
        if elapsed < 12 {
            return "Make sure your sensor is powered and broadcasting."
        }
        return "Sensor found by QR but not detected in BLE scan. Verify Company ID setting, check BD address offset setting, and try again (normal/reversed byte order is auto-checked)."
    }

    private func handleScan(_ raw: String) {
        guard let normalized = BDAddressNormalizer.normalize(raw) else {
            validationError = "Invalid BD address QR. Expected 12 hex characters."
            return
        }
        let now = Date()
        if normalized == lastScanValue, now.timeIntervalSince(lastScanAt) < 1.0 {
            return
        }
        lastScanValue = normalized
        lastScanAt = now
        validationError = nil
        scannedBd = normalized
        searchingStart = Date()
        refreshMatch()
    }

    private func refreshMatch() {
        guard let expected = scannedBd else { return }
        var debugLines: [String] = []

        let candidates = bleManager.qrDevicesSnapshot.compactMap { device -> QRMatchResult? in
            guard let data = device.manufacturerData else { return nil }
            if showDiagnostics {
                debugLines.append("Device \(device.deviceKey): len=\(data.count) company=\(String(format: "%04X", BLEParser.parseCompanyId(data) ?? 0))")
            }

            if let direct = BLEParser.extractEmbeddedBdAddressCandidates(
                from: data,
                offsetFromCompanyId: settings.snapshot.bdAddressOffsetFromCompanyId,
                length: settings.snapshot.bdAddressLength
            ) {
                if showDiagnostics {
                    debugLines.append("Offset match candidates bd1=\(direct.normal) bd2=\(direct.reversed)")
                }
                if expected == direct.normal {
                    if showDiagnostics {
                        debugLines.append("Match \(device.deviceKey): normal")
                    }
                    return QRMatchResult(device: device, endianness: .normal)
                }
                if expected == direct.reversed {
                    if showDiagnostics {
                        debugLines.append("Match \(device.deviceKey): reversed")
                    }
                    return QRMatchResult(device: device, endianness: .reversed)
                }
            }

            if let fallback = fallbackMatchBySlidingWindow(data: data, expected: expected) {
                if showDiagnostics {
                    debugLines.append("Fallback match \(device.deviceKey): \(fallback.rawValue)")
                }
                return QRMatchResult(device: device, endianness: fallback)
            }
            return nil
        }

        matchCandidate = candidates.sorted {
            if $0.device.rssi != $1.device.rssi { return $0.device.rssi > $1.device.rssi }
            return $0.device.lastSeen > $1.device.lastSeen
        }.first
        if showDiagnostics {
            diagnostics = Array(debugLines.prefix(80))
        } else if !diagnostics.isEmpty {
            diagnostics = []
        }
    }

    private func fallbackMatchBySlidingWindow(data: Data, expected: String) -> BDEndianness? {
        let bytes = Array(data)
        guard bytes.count >= 8 else { return nil }
        for start in 2...(bytes.count - 6) {
            let slice = Array(bytes[start..<(start + 6)])
            let normal = BLEParser.formatMac(slice, reversed: false)
            if normal == expected {
                return .normal
            }
            let reversed = BLEParser.formatMac(slice, reversed: true)
            if reversed == expected {
                return .reversed
            }
        }
        return nil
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
