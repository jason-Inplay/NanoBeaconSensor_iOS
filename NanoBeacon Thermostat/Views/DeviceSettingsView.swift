import SwiftUI

struct DeviceSettingsView: View {
    let profileKey: String

    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var bleManager: BLEObserverManager

    @State private var profile: DeviceProfile

    init(profileKey: String) {
        self.profileKey = profileKey
        _profile = State(initialValue: DeviceProfile.default(id: profileKey, localName: profileKey))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionHeader(title: "Device")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Local Name")
                            Spacer()
                            Text(profile.localName)
                                .foregroundColor(AppStyle.secondaryText)
                        }

                        TextField("Custom Name", text: binding(for: \DeviceProfile.customName))
                            .textFieldStyle(.roundedBorder)
                    }
                }

                SectionHeader(title: "Filters")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Filter by Company ID", isOn: binding(for: \DeviceProfile.filterByCompanyIdEnabled))

                        HStack {
                            Text("Company ID")
                            Spacer()
                            TextField("0505", text: binding(for: \DeviceProfile.companyIdHexString))
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.characters)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                        }

                        if let error = companyIdError {
                            Text(error)
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }

                        Toggle("Enable Local Name Filter", isOn: binding(for: \DeviceProfile.filterByLocalNameEnabled))

                        if profile.filterByLocalNameEnabled {
                            TextField("Local Name", text: binding(for: \DeviceProfile.localNameFilter))
                                .textInputAutocapitalization(.never)
                                .textFieldStyle(.roundedBorder)
                            if localNameFilterError != nil {
                                Text("Enter a local name to filter.")
                                    .font(.caption)
                                    .foregroundColor(AppStyle.warning)
                            }
                        }
                    }
                }

                SectionHeader(title: "Parsing")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Stepper("Temp Data Offset: \(profile.tempDataOffset)", value: binding(for: \DeviceProfile.tempDataOffset), in: 0...32)
                        Stepper("Temp Data Length: \(profile.tempDataLength)", value: binding(for: \DeviceProfile.tempDataLength), in: 1...8)
                        Stepper("VCC Data Offset: \(profile.vccDataOffset)", value: binding(for: \DeviceProfile.vccDataOffset), in: 0...32)
                        Text("Byte offset of VCC/battery field in the advertisement payload.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)

                        HStack {
                            Text("Temp Data Slope")
                            Spacer()
                            TextField("", value: binding(for: \DeviceProfile.slope), formatter: numberFormatter)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                        }

                        if slopeError != nil {
                            Text("Slope must be greater than 0.")
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }

                        HStack {
                            Text("Temperature Offset")
                            Spacer()
                            TextField("", value: binding(for: \DeviceProfile.temperatureOffset), formatter: numberFormatter)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.decimalPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                        }

                        Picker("Units", selection: binding(for: \DeviceProfile.unit)) {
                            Text("°C").tag(TemperatureUnit.c)
                            Text("°F").tag(TemperatureUnit.f)
                        }
                        .pickerStyle(.segmented)
                    }
                }

                SectionHeader(title: "Threshold Alerts")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Enable Alerts", isOn: binding(for: \DeviceProfile.enableThresholdAlerts))

                        Toggle("Low Threshold", isOn: binding(for: \DeviceProfile.lowThresholdEnabled))

                        TextField("Low (\(TemperatureConverter.symbol(for: profile.unit)))", value: binding(for: \DeviceProfile.lowThresholdC), formatter: numberFormatter)
                            .keyboardType(.decimalPad)

                        Toggle("High Threshold", isOn: binding(for: \DeviceProfile.highThresholdEnabled))

                        TextField("High (\(TemperatureConverter.symbol(for: profile.unit)))", value: binding(for: \DeviceProfile.highThresholdC), formatter: numberFormatter)
                            .keyboardType(.decimalPad)

                        Stepper("Cooldown: \(profile.alertCooldownSeconds)s", value: binding(for: \DeviceProfile.alertCooldownSeconds), in: 30...3600)
                    }
                }
            }
            .padding(.horizontal)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("Device Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadProfile)
    }

    private func loadProfile() {
        if let device = bleManager.publishedDevicesSnapshot.first(where: { $0.deviceKey == profileKey }) {
            profile = profileStore.profile(for: profileKey, localName: device.advertisedName ?? profileKey, mac: device.mac)
        } else {
            profile = profileStore.profile(for: profileKey, localName: profileKey, mac: nil)
        }
    }

    private func binding<T>(for keyPath: WritableKeyPath<DeviceProfile, T>) -> Binding<T> {
        Binding(
            get: { profile[keyPath: keyPath] },
            set: {
                profile[keyPath: keyPath] = $0
                profileStore.update(profile)
            }
        )
    }

    private var companyIdError: String? {
        guard profile.filterByCompanyIdEnabled else { return nil }
        return UInt16(profile.companyIdHexString, radix: 16) == nil ? "Company ID must be a valid hex value." : nil
    }

    private var localNameFilterError: String? {
        guard profile.filterByLocalNameEnabled else { return nil }
        return profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Required" : nil
    }

    private var slopeError: String? {
        profile.slope <= 0 ? "Required" : nil
    }

    private var numberFormatter: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 4
        return formatter
    }
}
