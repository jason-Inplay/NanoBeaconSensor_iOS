import SwiftUI
import UIKit
import Combine

struct AddSensorFlowView: View {
    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var addedStore: AddedSensorsStore
    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.dismiss) private var dismiss

    @State private var now = Date()
    @State private var scanStartDate: Date?
    @State private var selectedForRename: DiscoveredDevice?
    @State private var renameText: String = ""
    @State private var showTroubleshooting = false
    @State private var showSuccess = false
    @State private var searchText: String = ""
    @State private var frozenOrder: [String] = []
    @State private var hasFrozenOrder = false

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                mainContent
            } else {
                // Minimal fallback for earlier versions to avoid complex builders
                VStack(spacing: 12) {
                    Text("Requires iOS 16 or later")
                    Button("Close") { dismiss() }
                        .buttonStyle(.bordered)
                }
                .padding()
                .background(AppStyle.background.ignoresSafeArea())
            }
        }
    }

    @available(iOS 16.0, *)
    private var mainContent: some View {
        NavigationStack {
          VStack(spacing: 16) {
            VStack(spacing: 8) {
              Text("Scanning for IN120 devices…")
                .font(.title2)
                .fontWeight(.semibold)
              Text("Make sure your sensor is powered on and nearby.")
                .font(.subheadline)
                .foregroundColor(AppStyle.secondaryText)
            }
            
            ProgressView()
              .progressViewStyle(.circular)
            
            if let status = bluetoothStatusMessage {
              Card {
                VStack(alignment: .leading, spacing: 8) {
                  Text(status)
                    .foregroundColor(AppStyle.warning)
                  if bleManager.bluetoothState == .unauthorized || bleManager.bluetoothState == .poweredOff {
                    Button("Open Settings") {
                      if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                      }
                    }
                    .buttonStyle(.bordered)
                  }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
            }
            
            if showEmptyState {
              Card {
                VStack(alignment: .leading, spacing: 12) {
                  Text("No IN120 device found")
                    .font(.headline)
                    .foregroundColor(AppStyle.primaryText)
                  Text("Make sure your sensor is powered on and nearby. IN120 is broadcast-only; the app scans for advertisements and does not pair.")
                    .font(.subheadline)
                    .foregroundColor(AppStyle.secondaryText)
                  
                  HStack {
                    Button("Try Again") {
                      restartScan()
                    }
                    .buttonStyle(.borderedProminent)
                    
                    Button("Troubleshooting") {
                      showTroubleshooting = true
                    }
                    .buttonStyle(.bordered)
                  }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
            }
            
            ScrollView {
              LazyVStack(spacing: 12) {
                ForEach(orderedDevices) { device in
                    AddSensorRow(device: device, unit: profileUnit(for: device), isAdded: addedStore.isAdded(device.deviceKey)) {
                        addSensor(device)
                    }
                }
              }
              .padding(.bottom, 20)
            }
          }
          .padding(.horizontal)
          .padding(.top)
          .background(AppStyle.background.ignoresSafeArea())
          .navigationBarTitleDisplayMode(.inline)
          .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search by name")
          .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
              Button("Done") { dismiss() }
            }
          }
        }
        .onAppear {
            print("AddSensorFlowView colorScheme: \(colorScheme)")
            scanStartDate = bleManager.isScanningActive ? Date() : nil
            updateFrozenOrder(with: compatibleDevices)
        }
        .onChange(of: bleManager.isScanningActive) { isScanning in
            scanStartDate = isScanning ? Date() : nil
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { value in
          now = value
        }
        .onReceive(bleManager.$publishedDevicesSnapshot.receive(on: RunLoop.main)) { newValue in
            let compatible = newValue.filter { isCompatible($0) }
            updateFrozenOrder(with: compatible)
        }
        .sheet(item: $selectedForRename) { device in
          RenameSensorSheet(device: device, renameText: $renameText) {
            saveRename(for: device)
          }
        }
        .sheet(isPresented: $showTroubleshooting) {
          TroubleshootingSheet()
        }
        .overlay(alignment: .center) {
          if showSuccess {
            AddedOverlay()
              .transition(.scale.combined(with: .opacity))
          }
        }
    }

    private func restartScan() {
        bleManager.enableScanningFromUser()
        scanStartDate = Date()
    }

    private var showEmptyState: Bool {
        guard let scanStartDate else { return false }
        return now.timeIntervalSince(scanStartDate) >= 12 && compatibleDevices.isEmpty
    }

    private var compatibleDevices: [DiscoveredDevice] {
        bleManager.publishedDevicesSnapshot.filter { isCompatible($0) }
    }

    private func isCompatible(_ device: DiscoveredDevice) -> Bool {
        if let profile = profileStore.profile(for: device.deviceKey) {
            if device.companyMatch != true {
                return false
            }
            if profile.filterByLocalNameEnabled {
                let filter = profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !filter.isEmpty else { return false }
                guard let localName = device.advertisedName else { return false }
                return localName.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
        return true
    }

    private var orderedDevices: [DiscoveredDevice] {
        let compatibleByKey = Dictionary(uniqueKeysWithValues: compatibleDevices.map { ($0.deviceKey, $0) })
        let ordered = frozenOrder.compactMap { compatibleByKey[$0] }
        let filtered = ordered.filter { matchesSearch($0) }
        return filtered
    }

    private func updateFrozenOrder(with devices: [DiscoveredDevice]) {
        let keys = devices.map { $0.deviceKey }
        let keySet = Set(keys)
        if !hasFrozenOrder {
            frozenOrder = keys
            hasFrozenOrder = true
            return
        }
        var frozenSet = Set(frozenOrder)
        for key in keys where frozenSet.insert(key).inserted {
            frozenOrder.append(key)
        }
        frozenOrder.removeAll { !keySet.contains($0) }
    }

    private func matchesSearch(_ device: DiscoveredDevice) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let name = device.advertisedName ?? device.displayName
        return name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            || device.displayName.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    private func addSensor(_ device: DiscoveredDevice) {
        addedStore.add(device.deviceKey)
        let feedback = UINotificationFeedbackGenerator()
        feedback.notificationOccurred(.success)
        selectedForRename = device
        renameText = ""
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            showSuccess = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.easeOut(duration: 0.2)) {
                showSuccess = false
            }
        }
    }

    private func saveRename(for device: DiscoveredDevice) {
        guard var profile = profileStore.profile(for: device.deviceKey) else { return }
        profile.customName = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        profileStore.update(profile)
        selectedForRename = nil
    }

    private func profileUnit(for device: DiscoveredDevice) -> TemperatureUnit {
        profileStore.profile(for: device.deviceKey)?.unit ?? .c
    }

    private var bluetoothStatusMessage: String? {
        switch bleManager.bluetoothState {
        case .poweredOn:
            return nil
        case .poweredOff:
            return "Bluetooth is Off. Turn on Bluetooth to scan sensors."
        case .unauthorized:
            return "Bluetooth permission denied. Allow Bluetooth in Settings."
        case .unsupported:
            return "Bluetooth is not supported on this device."
        case .resetting:
            return "Bluetooth is resetting. Try again shortly."
        case .unknown:
            return "Bluetooth status unknown."
        @unknown default:
            return "Bluetooth status unavailable."
        }
    }
}

private struct AddSensorRow: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit
    let isAdded: Bool
    let onAdd: () -> Void

    var body: some View {
        Card {
            HStack(alignment: .top, spacing: 12) {
                NanoBeaconSensorIconView(visual: iconVisual, size: 46)
                VStack(alignment: .leading, spacing: 6) {
                    Text(device.displayName)
                        .font(.headline)
                        .lineLimit(2)
                    Text(signalText)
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
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                } else {
                    Text("--")
                        .foregroundColor(AppStyle.secondaryText)
                }
                Button(isAdded ? "Added" : "Add") {
                    onAdd()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isAdded)
            }
        }
    }

    private var iconVisual: NanoBeaconSensorVisual {
        NanoBeaconSensorVisualResolver.resolve(
            profile: nil,
            savedSensor: nil,
            hasTemperature: device.temperatureC != nil,
            hasVcc: device.batteryVoltage != nil,
            hasGpio: device.gpioStateHigh != nil,
            gpioHigh: device.gpioStateHigh == true,
            hasLogging: false,
            isRecentlySeen: Date().timeIntervalSince(device.lastSeen) < NanoBeaconFreshness.recentlySeenInterval,
            isConfigured: device.temperatureC != nil || device.batteryVoltage != nil || device.gpioStateHigh != nil
        )
    }

    private var signalText: String {
        let rssi = device.rssi
        if rssi <= -127 { return "Signal: Unavailable" }
        if rssi >= -60 { return "Signal: Strong" }
        if rssi >= -80 { return "Signal: OK" }
        return "Signal: Weak"
    }

    private var lastSeenText: String {
        let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
        return "Last seen: \(seconds)s ago"
    }

    private var statusText: String {
        if isAdded && device.isConnected {
            return "Connected"
        }
        if Date().timeIntervalSince(device.lastSeen) >= 8 {
            return "Not seen recently"
        }
        return "Scanning"
    }

    private var statusColor: Color {
        (isAdded && device.isConnected) ? AppStyle.accent : AppStyle.secondaryText
    }
}

private struct RenameSensorSheet: View {
    let device: DiscoveredDevice
    @Binding var renameText: String
    let onSave: () -> Void

    var body: some View {
      if #available(iOS 16.0, *) {
        NavigationStack {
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
          .navigationTitle(device.advertisedName ?? "Sensor")
          .navigationBarTitleDisplayMode(.inline)
        }
      } else {
        // Fallback on earlier versions
      }
    }
}

@available(iOS 16.0, *)
private struct TroubleshootingSheet: View {
    var body: some View {
        NavigationStack {
            List {
                Text("Move closer to the sensor")
                Text("Ensure the sensor is powered")
                Text("Turn Bluetooth on")
                Text("Check iOS Bluetooth permission")
                Text("Restart scan")
            }
            .navigationTitle("Troubleshooting")
        }
    }
}

private struct AddedOverlay: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 44))
                .foregroundColor(AppStyle.accent)
            Text("Added!")
                .font(.headline)
        }
        .padding(20)
        .background(AppStyle.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: AppStyle.shadow, radius: 12, x: 0, y: 6)
    }
}

struct AddSensorFlowView_Previews: PreviewProvider {
    static var previews: some View {
        let settings = AppSettings()
        let profileStore = DeviceProfileStore(legacyDefaults: nil)
        let addedStore = AddedSensorsStore()
        let logStore = TemperatureLogStore(settings: settings)
        let notificationManager = NotificationManager()
        let bleManager = BLEObserverManager(settings: settings, profileStore: profileStore, addedStore: addedStore, logStore: logStore, notificationManager: notificationManager)

        return Group {
            AddSensorFlowView()
                .environmentObject(bleManager)
                .environmentObject(profileStore)
                .environmentObject(addedStore)
                .preferredColorScheme(.light)

            AddSensorFlowView()
                .environmentObject(bleManager)
                .environmentObject(profileStore)
                .environmentObject(addedStore)
                .preferredColorScheme(.dark)
        }
    }
}
