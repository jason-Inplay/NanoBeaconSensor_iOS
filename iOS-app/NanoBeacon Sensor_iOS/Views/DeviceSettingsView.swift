import SwiftUI

struct DeviceSettingsView: View {
    let profileKey: String
    let suggestedLocalName: String?

    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var addedStore: AddedSensorsStore

    @State private var profile: DeviceProfile
    @State private var slopeText: String = ""
    @State private var temperatureOffsetText: String = ""
    @State private var vccSlopeText: String = ""
    @State private var vccValueOffsetText: String = ""
    @State private var lowThresholdText: String = ""
    @State private var highThresholdText: String = ""
    @State private var lastFocusedField: Field?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case slope
        case temperatureOffset
        case vccSlope
        case vccValueOffset
        case lowThreshold
        case highThreshold
    }

    init(profileKey: String, suggestedLocalName: String? = nil) {
        self.profileKey = profileKey
        self.suggestedLocalName = suggestedLocalName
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
                        Stepper("Temp Data Offset: \(profile.tempDataOffset)", value: binding(for: \DeviceProfile.tempDataOffset), in: 0...64)
                        Stepper("Temp Data Length: \(profile.tempDataLength)", value: binding(for: \DeviceProfile.tempDataLength), in: 0...8)
                        Stepper("VCC Data Offset: \(profile.vccDataOffset)", value: binding(for: \DeviceProfile.vccDataOffset), in: 0...32)
                        Stepper("VCC Data Length: \(profile.vccDataLength)", value: binding(for: \DeviceProfile.vccDataLength), in: 0...8)
                        Stepper("GPIO Data Offset: \(profile.gpioDataOffset)", value: binding(for: \DeviceProfile.gpioDataOffset), in: 0...64)
                        Stepper("GPIO Data Length: \(profile.gpioDataLength)", value: binding(for: \DeviceProfile.gpioDataLength), in: 0...8)
                        Stepper("Local Name Field Length: \(profile.localNameDataLength)", value: binding(for: \DeviceProfile.localNameDataLength), in: 0...32)

                        Picker("Local Name Source", selection: binding(for: \DeviceProfile.localNameSource)) {
                            Text("UTF-8").tag(LocalNameSource.utf8)
                            Text("BD Address").tag(LocalNameSource.bdaddr)
                            Text("CustID").tag(LocalNameSource.custID)
                        }
                        Text("Byte offset of VCC/battery field in the advertisement payload.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)

                        HStack {
                            Text("Temp Data Slope")
                            Spacer()
                            TextField("", text: $slopeText)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numbersAndPunctuation)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                                .focused($focusedField, equals: .slope)
                        }

                        if slopeError != nil {
                            Text("Slope must be greater than 0.")
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }

                        HStack {
                            Text("Temperature Offset")
                            Spacer()
                            TextField("", text: $temperatureOffsetText)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numbersAndPunctuation)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                                .focused($focusedField, equals: .temperatureOffset)
                        }

                        HStack {
                            Text("VCC Data Slope")
                            Spacer()
                            TextField("", text: $vccSlopeText)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numbersAndPunctuation)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                                .focused($focusedField, equals: .vccSlope)
                        }

                        if vccSlopeError != nil {
                            Text("VCC data slope must be greater than 0.")
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }

                        HStack {
                            Text("VCC Value Offset")
                            Spacer()
                            TextField("", text: $vccValueOffsetText)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numbersAndPunctuation)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                                .focused($focusedField, equals: .vccValueOffset)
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

                        TextField("Low (\(TemperatureConverter.symbol(for: profile.unit)))", text: $lowThresholdText)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .lowThreshold)

                        Toggle("High Threshold", isOn: binding(for: \DeviceProfile.highThresholdEnabled))

                        TextField("High (\(TemperatureConverter.symbol(for: profile.unit)))", text: $highThresholdText)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .highThreshold)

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
        .onSubmit {
            commitField(focusedField)
        }
        .onChange(of: focusedField) { current in
            if let previous = lastFocusedField, previous != current {
                commitField(previous)
            }
            if current == nil {
                // Catch decimal-pad dismiss paths where focus clears without submit.
                commitAllTextFields()
            }
            lastFocusedField = current
        }
        .onDisappear {
            commitAllTextFields()
        }
    }

    private func loadProfile() {
        let savedName = addedStore.sensor(for: profileKey)?.expectedLocalName.trimmingCharacters(in: .whitespacesAndNewlines)
        let suggested = suggestedLocalName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackName: String
        if let suggested, !suggested.isEmpty, !isTechnicalIdentity(suggested) {
            fallbackName = suggested
        } else if let savedName, !savedName.isEmpty, !isTechnicalIdentity(savedName) {
            fallbackName = savedName
        } else {
            fallbackName = profileKey
        }
        profile = profileStore.profile(for: profileKey, localName: fallbackName, mac: nil)
        if isTechnicalIdentity(profile.localName), !isTechnicalIdentity(fallbackName), !fallbackName.isEmpty {
            profile.localName = fallbackName
            profileStore.update(profile)
        }
        syncDraftFieldsFromProfile()
    }

    private func isTechnicalIdentity(_ value: String) -> Bool {
        let upper = value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return upper.contains("|") || upper.contains("#ADV") || upper.hasPrefix("PERIPH|")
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

    private var localNameFilterError: String? {
        guard profile.filterByLocalNameEnabled else { return nil }
        return profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Required" : nil
    }

    private var slopeError: String? {
        profile.slope <= 0 ? "Required" : nil
    }

    private var vccSlopeError: String? {
        let effective = profile.vccScale ?? BLEParser.defaultVccScale
        return effective <= 0 ? "Required" : nil
    }

    private func syncDraftFieldsFromProfile() {
        slopeText = decimalString(profile.slope)
        temperatureOffsetText = decimalString(profile.temperatureOffset)
        vccSlopeText = decimalString(profile.vccScale ?? BLEParser.defaultVccScale)
        vccValueOffsetText = decimalString(profile.vccValueOffset)
        lowThresholdText = decimalString(profile.lowThresholdC)
        highThresholdText = decimalString(profile.highThresholdC)
    }

    private func commitAllTextFields() {
        commitSlope()
        commitTemperatureOffset()
        commitVccSlope()
        commitVccValueOffset()
        commitLowThreshold()
        commitHighThreshold()
    }

    private func commitField(_ field: Field?) {
        switch field {
        case .slope:
            commitSlope()
        case .temperatureOffset:
            commitTemperatureOffset()
        case .vccSlope:
            commitVccSlope()
        case .vccValueOffset:
            commitVccValueOffset()
        case .lowThreshold:
            commitLowThreshold()
        case .highThreshold:
            commitHighThreshold()
        case .none:
            break
        }
    }

    private func commitSlope() {
        commitDecimal(text: slopeText, current: profile.slope) { value in
            profile.slope = value
        } fallback: {
            slopeText = decimalString(profile.slope)
        }
    }

    private func commitTemperatureOffset() {
        commitDecimal(text: temperatureOffsetText, current: profile.temperatureOffset) { value in
            profile.temperatureOffset = value
        } fallback: {
            temperatureOffsetText = decimalString(profile.temperatureOffset)
        }
    }

    private func commitVccSlope() {
        commitDecimal(text: vccSlopeText, current: profile.vccScale ?? BLEParser.defaultVccScale) { value in
            profile.vccScale = value
        } fallback: {
            vccSlopeText = decimalString(profile.vccScale ?? BLEParser.defaultVccScale)
        }
    }

    private func commitVccValueOffset() {
        commitDecimal(text: vccValueOffsetText, current: profile.vccValueOffset) { value in
            profile.vccValueOffset = value
        } fallback: {
            vccValueOffsetText = decimalString(profile.vccValueOffset)
        }
    }

    private func commitLowThreshold() {
        commitDecimal(text: lowThresholdText, current: profile.lowThresholdC) { value in
            profile.lowThresholdC = value
        } fallback: {
            lowThresholdText = decimalString(profile.lowThresholdC)
        }
    }

    private func commitHighThreshold() {
        commitDecimal(text: highThresholdText, current: profile.highThresholdC) { value in
            profile.highThresholdC = value
        } fallback: {
            highThresholdText = decimalString(profile.highThresholdC)
        }
    }

    private func commitDecimal(text: String, current: Double, update: (Double) -> Void, fallback: () -> Void) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            fallback()
            return
        }
        guard let parsed = Double(trimmed) else {
            fallback()
            return
        }
        if parsed != current {
            update(parsed)
            profileStore.update(profile)
        }
        fallback()
    }

    private func decimalString(_ value: Double) -> String {
        let number = NSNumber(value: value)
        return numberFormatter.string(from: number) ?? String(value)
    }

    private var numberFormatter: NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 4
        return formatter
    }
}
