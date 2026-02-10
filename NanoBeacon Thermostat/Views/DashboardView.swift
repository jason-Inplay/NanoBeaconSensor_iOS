import SwiftUI
import UIKit

struct DashboardView: View {
    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var addedStore: AddedSensorsStore
    @EnvironmentObject var profileStore: DeviceProfileStore

    @State private var showAddSensor = false
    @AppStorage("NanoBeaconThermostat.DidShowAddSensor") private var didShowAddSensor = false
    @State private var showNearby = false
    @State private var selectedForRename: DiscoveredDevice?
    @State private var renameText: String = ""
    @State private var pendingRemovalKey: String?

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
                        let alertsEnabled = profileStore.profile(for: device.deviceKey)?.enableThresholdAlerts ?? false
                        NavigationLink {
                            DeviceDetailView(deviceId: device.id, mac: device.mac)
                        } label: {
                            SensorCard(device: device, unit: profileUnit(for: device), alertsEnabled: alertsEnabled)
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
        .sheet(isPresented: $showAddSensor) {
            AddSensorFlowView()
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
        .onAppear {
            if !didShowAddSensor && addedStore.sensorKeys.isEmpty {
                didShowAddSensor = true
                showAddSensor = true
            }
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
        DashboardHeaderView {
            showAddSensor = true
        }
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
        return addedStore.sensorKeys.compactMap { key in
            guard let profile = profileStore.profile(for: key) else {
                return placeholderDevice(for: key, localName: key, customName: nil)
            }
            let custom = profile.customName.isEmpty ? nil : profile.customName
            let display = custom ?? profile.localName

            if let live = bleManager.liveDevicesByKey[key] {
                return DiscoveredDevice(
                    id: key,
                    deviceKey: key,
                    uuid: key,
                    mac: profile.mac,
                    advertisedName: profile.localName,
                    customName: custom,
                    displayName: display,
                    temperatureC: live.temperatureC,
                    rssi: live.rssi,
                    firstSeenAt: live.lastSeen,
                    lastSeen: live.lastSeen,
                    isViolation: false,
                    isConnected: live.companyMatch && live.batteryVoltage != nil && Date().timeIntervalSince(live.lastSeen) <= 10,
                    manufacturerDataLength: nil,
                    payloadLength: nil,
                    companyId: live.companyId,
                    batteryVoltage: live.batteryVoltage,
                    companyMatch: live.companyMatch,
                    manufacturerData: nil
                )
            }

            return placeholderDevice(for: key, localName: profile.localName, customName: custom, displayName: display)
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
                advertisedName: advertised,
                customName: custom,
                displayName: display,
                temperatureC: live.temperatureC,
                rssi: live.rssi,
                firstSeenAt: live.lastSeen,
                lastSeen: live.lastSeen,
                isViolation: false,
                isConnected: live.companyMatch && live.batteryVoltage != nil && Date().timeIntervalSince(live.lastSeen) <= 10,
                manufacturerDataLength: nil,
                payloadLength: nil,
                companyId: live.companyId,
                batteryVoltage: live.batteryVoltage,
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
            advertisedName: localName,
            customName: customName,
            displayName: displayName ?? (customName ?? localName),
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
            companyMatch: nil,
            manufacturerData: nil
        )
    }
}

private struct DashboardHeaderView: View {
    let onAddSensor: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("My Sensors")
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
                Button(action: onAddSensor) {
                    Text("Add Sensor")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(AppStyle.accent)
                        .clipShape(Capsule())
                }

                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.headline)
                        .foregroundColor(AppStyle.primaryText)
                        .frame(width: 40, height: 40)
                        .background(AppStyle.cardBackground)
                        .clipShape(Circle())
                        .shadow(color: AppStyle.shadow, radius: 6, x: 0, y: 3)
                }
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

                Text(lastSeenText)
                    .font(.caption)
                    .foregroundColor(AppStyle.secondaryText)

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
