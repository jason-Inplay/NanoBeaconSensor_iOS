import SwiftUI

struct DeviceListView: View {
    @ObservedObject var viewModel: DeviceListViewModel
    @EnvironmentObject var bleManager: BLEObserverManager
    @EnvironmentObject var profileStore: DeviceProfileStore
    @State private var scanStartDate: Date?
    @State private var now = Date()

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack { content }
            } else {
                NavigationView { content }
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerBar
                    .padding(.horizontal)

                VStack(alignment: .leading, spacing: 12) {
                    if let status = bluetoothStatusMessage {
                        Card {
                            Text(status)
                                .foregroundColor(AppStyle.warning)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    SectionHeader(title: "Devices")

                    if showNoDeviceState {
                        Card {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("No IN120 device found")
                                    .font(.headline)
                                    .foregroundColor(AppStyle.primaryText)
                                Text("This app is designed for use with InPlay IN120 BLE temperature sensor hardware. IN120 is a BLE advertising-only (Tx-only) device. The app scans BLE advertisements and does not pair or connect. If no IN120 device is nearby, the app will display “No device detected.”")
                                    .font(.subheadline)
                                    .foregroundColor(AppStyle.secondaryText)
                                Button("Restart Scan") {
                                    viewModel.restartScan()
                                    scanStartDate = Date()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else if viewModel.devices.isEmpty {
                        Card {
                            Text("No devices found")
                                .foregroundColor(AppStyle.secondaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        ForEach(viewModel.devices) { device in
                            NavigationLink {
                                DeviceDetailView(deviceId: device.id, mac: device.mac)
                            } label: {
                                DeviceRowView(device: device, unit: profileUnit(for: device))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("NanoBeacon")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: bleManager.isScanningActive) { isScanning in
            scanStartDate = isScanning ? Date() : nil
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { value in
            now = value
        }
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            Image("AppIconImage")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: AppStyle.shadow, radius: 4, x: 0, y: 2)

            Button(action: viewModel.toggleScan) {
                Text(viewModel.isScanningEnabled ? "Stop Scan" : "Scan")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppStyle.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            NavigationLink {
                SettingsView()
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

    private func profileUnit(for device: DiscoveredDevice) -> TemperatureUnit {
        profileStore.profile(for: device.deviceKey)?.unit ?? .c
    }

    private var bluetoothStatusMessage: String? {
        switch bleManager.bluetoothState {
        case .poweredOn:
            return nil
        case .poweredOff:
            return "Bluetooth is off. Turn it on in Settings to scan devices."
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

    private var showNoDeviceState: Bool {
        guard bleManager.isScanningActive, viewModel.devices.isEmpty else { return false }
        guard let scanStartDate else { return false }
        return now.timeIntervalSince(scanStartDate) >= 12
    }
}

struct DeviceRowView: View {
    let device: DiscoveredDevice
    let unit: TemperatureUnit

    var body: some View {
        Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(device.displayName)
                        .font(.headline)
                        .foregroundColor(AppStyle.primaryText)
                    Text(subtitleText)
                        .font(.caption)
                        .foregroundColor(AppStyle.secondaryText)
                    Text(lastSeenText)
                        .font(.caption2)
                        .foregroundColor(AppStyle.secondaryText)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 6) {
                    if let temperature = device.temperatureC {
                        let display = TemperatureConverter.toDisplay(temperature, unit: unit)
                        Text(String(format: "%.1f", display))
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(AppStyle.primaryText)
                        Text(TemperatureConverter.symbol(for: unit))
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                    } else {
                        Text("--")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(AppStyle.secondaryText)
                    }
                }

                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
            }
        }
    }

    private var statusColor: Color {
        if device.isViolation { return AppStyle.warning }
        if device.isConnected { return AppStyle.accent }
        return AppStyle.secondaryText.opacity(0.6)
    }

    private var subtitleText: String {
        let identifier = device.mac ?? device.id
        let shortId = identifier.count > 6 ? String(identifier.suffix(6)) : identifier
        if let localName = device.advertisedName, device.customName != nil {
            return "\(localName) • \(shortId)"
        }
        return device.advertisedName ?? shortId
    }

    private var lastSeenText: String {
        let seconds = max(0, Int(Date().timeIntervalSince(device.lastSeen)))
        return "Last seen \(seconds)s ago"
    }
}
