import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var notificationManager: NotificationManager
    @EnvironmentObject var profileStore: DeviceProfileStore
    @EnvironmentObject var addedStore: AddedSensorsStore

    @State private var showCfgImporter = false
    @State private var importDraft: CfgImportDraft?
    @State private var importErrorMessage: String?
    @State private var importStatusMessage: String?
    @State private var companyIdInput: String = ""
    @State private var companyIdError: String?
    @State private var bdOffsetInput: String = ""
    @State private var bdLengthInput: String = "6"
    @State private var bdConfigError: String?
    @State private var showAddByQR = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("IN120 sensors broadcast temperature via BLE advertisements (Tx-only). The app does not connect but listens for broadcasts.")
                        Text("Device-specific parsing settings are available in each device screen.")
                    }
                    .font(.subheadline)
                    .foregroundColor(AppStyle.secondaryText)
                }

                SectionHeader(title: "Config Import")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Button("Import IN120 Config (.cfg)") {
                                showCfgImporter = true
                            }
                            .buttonStyle(.borderedProminent)

                            Button("Add by QR") {
                                showAddByQR = true
                            }
                            .buttonStyle(.bordered)
                        }

                        Text("Import a .cfg file to auto-detect local name type and user-data offsets for Temperature, VCC, and GPIO.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)

                        if let importStatusMessage {
                            Text(importStatusMessage)
                                .font(.caption)
                                .foregroundColor(AppStyle.accent)
                        }
                    }
                }

                SectionHeader(title: "Bluetooth Filter")
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Company ID")
                            Spacer()
                            TextField("0x0505", text: $companyIdInput)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.never)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 140)
                                .onSubmit {
                                    applyCompanyId()
                                }
                                .onChange(of: companyIdInput) { newValue in
                                    guard let parsed = AppSettings.parseCompanyIdInput(newValue) else { return }
                                    if settings.snapshot.manufacturerCompanyId != parsed {
                                        settings.snapshot.manufacturerCompanyId = parsed
                                        companyIdError = nil
                                    }
                                }
                        }
                        Button("Apply Company ID") {
                            applyCompanyId()
                        }
                        .buttonStyle(.bordered)
                        Text("Only sensors whose manufacturer data begins with this Company ID will be shown.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        Text("Example: 0x0505 (InPlay)")
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)

                        Toggle("Bypass all filters (Debug)", isOn: Binding(
                            get: { settings.snapshot.debugBypassAllFilters },
                            set: { settings.snapshot.debugBypassAllFilters = $0 }
                        ))
                        Text("Debug only: include all discovered advertisements and mark filtered reasons.")
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)
                        if let companyIdError {
                            Text(companyIdError)
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }

                        Divider().padding(.vertical, 4)

                        HStack {
                            Text("BD Addr Offset")
                            Spacer()
                            TextField("Not set", text: $bdOffsetInput)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                        }
                        HStack {
                            Text("BD Addr Length")
                            Spacer()
                            TextField("6", text: $bdLengthInput)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 120)
                        }
                        Button("Apply BD Address Settings") {
                            applyBdAddressSettings()
                        }
                        .buttonStyle(.bordered)
                        Text("Used for QR provisioning: BD is extracted from manufacturer payload at (CompanyID+offset).")
                            .font(.caption2)
                            .foregroundColor(AppStyle.secondaryText)
                        if let bdConfigError {
                            Text(bdConfigError)
                                .font(.caption)
                                .foregroundColor(AppStyle.warning)
                        }
                    }
                }

                SectionHeader(title: "Notifications")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Notifications")
                            Spacer()
                            Text(notificationStatusText)
                                .foregroundColor(AppStyle.secondaryText)
                        }

                        Button("Request Permission") {
                            notificationManager.requestAuthorization()
                        }
                    }
                }

                SectionHeader(title: "Logging")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Enable Logging", isOn: Binding(
                            get: { settings.snapshot.loggingEnabled },
                            set: { settings.snapshot.loggingEnabled = $0 }
                        ))

                        Stepper("Interval: \(settings.snapshot.loggingIntervalSeconds)s", value: Binding(
                            get: { settings.snapshot.loggingIntervalSeconds },
                            set: { settings.snapshot.loggingIntervalSeconds = $0 }
                        ), in: 5...300)

                        Stepper("Retention: \(settings.snapshot.maxLogDays)d", value: Binding(
                            get: { settings.snapshot.maxLogDays },
                            set: { settings.snapshot.maxLogDays = $0 }
                        ), in: 1...90)
                    }
                }

                SectionHeader(title: "Onboarding")
                Card {
                    Button("Replay Onboarding") {
                        UserDefaults.standard.set(false, forKey: "NanoBeaconThermostat.OnboardingComplete")
                    }
                    .buttonStyle(.bordered)
                }

                SectionHeader(title: "About")
                Card {
                    NavigationLink {
                        AboutView()
                    } label: {
                        HStack {
                            Text("About")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundColor(AppStyle.secondaryText)
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
        .background(AppStyle.background.ignoresSafeArea())
        .navigationTitle("App Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
#if DEBUG
            print("AppSettings instance (SettingsView):", ObjectIdentifier(settings))
#endif
            notificationManager.refreshAuthorizationStatus()
            companyIdInput = AppSettings.companyIdHexString(settings.snapshot.manufacturerCompanyId)
            bdOffsetInput = settings.snapshot.bdAddressOffsetFromCompanyId.map(String.init) ?? ""
            bdLengthInput = String(settings.snapshot.bdAddressLength)
        }
        .fileImporter(
            isPresented: $showCfgImporter,
            allowedContentTypes: supportedCfgTypes,
            allowsMultipleSelection: false
        ) { result in
            handleCfgSelection(result)
        }
        .sheet(item: $importDraft) { draft in
            if #available(iOS 16.0, *) {
                NavigationStack {
                    ConfigImportPreviewView(draft: draft, expectedCompanyId: settings.snapshot.manufacturerCompanyId) { candidate in
                        saveImportedConfig(draft: draft, candidate: candidate)
                    }
                }
            } else {
                NavigationView {
                    ConfigImportPreviewView(draft: draft, expectedCompanyId: settings.snapshot.manufacturerCompanyId) { candidate in
                        saveImportedConfig(draft: draft, candidate: candidate)
                    }
                }
                .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .sheet(isPresented: $showAddByQR) {
            if #available(iOS 16.0, *) {
                NavigationStack { AddByQRView() }
            } else {
                NavigationView { AddByQRView() }
                    .navigationViewStyle(StackNavigationViewStyle())
            }
        }
        .alert("Could not parse config", isPresented: Binding(
            get: { importErrorMessage != nil },
            set: { if !$0 { importErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { importErrorMessage = nil }
        } message: {
            Text(importErrorMessage ?? "Could not parse config")
        }
    }

    private var supportedCfgTypes: [UTType] {
        var types: [UTType] = []
        if let cfg = UTType(filenameExtension: "cfg") {
            types.append(cfg)
        }
        types.append(.plainText)
        return types
    }

    private func handleCfgSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .failure:
            importErrorMessage = "Could not parse config"
        case .success(let urls):
            guard let url = urls.first else {
                importErrorMessage = "Could not parse config"
                return
            }
            let granted = url.startAccessingSecurityScopedResource()
            defer {
                if granted {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                let parsed = try BLEParser.parseIN120Config(text)
                importDraft = CfgImportDraft(fileName: url.lastPathComponent, parsed: parsed)
            } catch {
                importErrorMessage = "Could not parse config"
            }
        }
    }

    private func saveImportedConfig(draft: CfgImportDraft, candidate: AssignDeviceCandidate) {
        let baseKey = candidate.id
        let fallbackName = candidate.identity.isEmpty ? candidate.displayName : candidate.identity
        let advProfiles = draft.parsed.advProfiles.isEmpty ? [
            AdvProfile(
                advSetId: 0,
                companyId: settings.snapshot.manufacturerCompanyId,
                remainingPrefix: [],
                fields: [],
                expectedMinLen: draft.parsed.userDataFieldLength > 0 ? draft.parsed.userDataFieldLength : nil
            )
        ] : draft.parsed.advProfiles

        for advProfile in advProfiles {
            let targetKey = "\(baseKey)#adv\(advProfile.advSetId)"
            let existing = profileStore.profile(for: targetKey)
            let localName = existing?.localName ?? "\(fallbackName) (AdvSet \(advProfile.advSetId))"
            let mac = existing?.mac
            var profile = profileStore.profile(for: targetKey, localName: localName, mac: mac)

            profile.localNameSource = draft.parsed.localNameSource
            profile.localNameDataLength = draft.parsed.localNameFieldLength
            profile.importAdvSetId = advProfile.advSetId
            profile.importCompanyId = advProfile.companyId
            profile.importRemainingPrefixHex = advProfile.remainingPrefix.map { String(format: "%02X", $0) }.joined()
            profile.importExpectedMinLen = advProfile.expectedMinLen

            let tempField = advProfile.fields.first(where: { $0.name.caseInsensitiveCompare("TEMP") == .orderedSame })
            let vccField = advProfile.fields.first(where: { $0.name.caseInsensitiveCompare("VCC") == .orderedSame })
            let gpioField = advProfile.fields.first(where: { $0.name.caseInsensitiveCompare("GPIO") == .orderedSame })

            profile.tempDataOffset = tempField?.offset ?? 0
            profile.tempDataLength = tempField?.size ?? 0
            profile.vccDataOffset = vccField?.offset ?? 0
            profile.vccDataLength = vccField?.size ?? 0
            profile.vccScale = draft.parsed.vccUnitScale
            profile.gpioDataOffset = gpioField?.offset ?? 0
            profile.gpioDataLength = gpioField?.size ?? 0
            if let tempUnitScale = draft.parsed.tempUnitScale {
                profile.slope = tempUnitScale
            }

            profileStore.update(profile)
            let savedSensor = SavedSensor(
                id: targetKey,
                expectedLocalName: candidate.identity,
                displayName: profile.customName.isEmpty ? nil : profile.customName,
                configFileName: draft.fileName,
                expectedBdAddress: nil,
                isBDProvisioned: false,
                tempOffset: tempField?.offset,
                tempLen: tempField?.size,
                vccOffset: vccField?.offset,
                vccLen: vccField?.size,
                gpioOffset: gpioField?.offset,
                gpioLen: gpioField?.size,
                createdAt: Date()
            )
            addedStore.addOrUpdate(savedSensor)
        }
        importDraft = nil
        importStatusMessage = "Added \(advProfiles.count) sensor profile(s) to dashboard."
    }

    private func applyCompanyId() {
        guard let parsed = AppSettings.parseCompanyIdInput(companyIdInput) else {
            companyIdError = "Invalid Company ID. Use 0x0505, 0505, or 1285."
            companyIdInput = AppSettings.companyIdHexString(settings.snapshot.manufacturerCompanyId)
            return
        }
        companyIdError = nil
        settings.snapshot.manufacturerCompanyId = parsed
        companyIdInput = AppSettings.companyIdHexString(parsed)
    }

    private func applyBdAddressSettings() {
        let trimmedOffset = bdOffsetInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedOffset: Int?
        if trimmedOffset.isEmpty {
            parsedOffset = nil
        } else if let value = Int(trimmedOffset), value >= 0 {
            parsedOffset = value
        } else {
            bdConfigError = "BD offset must be empty or a non-negative integer."
            bdOffsetInput = settings.snapshot.bdAddressOffsetFromCompanyId.map(String.init) ?? ""
            return
        }

        guard let parsedLen = Int(bdLengthInput.trimmingCharacters(in: .whitespacesAndNewlines)), parsedLen > 0 else {
            bdConfigError = "BD length must be a positive integer."
            bdLengthInput = String(settings.snapshot.bdAddressLength)
            return
        }

        bdConfigError = nil
        settings.snapshot.bdAddressOffsetFromCompanyId = parsedOffset
        settings.snapshot.bdAddressLength = parsedLen
        bdOffsetInput = parsedOffset.map(String.init) ?? ""
        bdLengthInput = String(parsedLen)
    }

    private var notificationStatusText: String {
        switch notificationManager.authorizationStatus {
        case .authorized: return "Authorized"
        case .denied: return "Denied"
        case .provisional: return "Provisional"
        case .ephemeral: return "Ephemeral"
        case .notDetermined: return "Not Determined"
        @unknown default: return "Unknown"
        }
    }
}

struct AssignDeviceCandidate: Equatable, Identifiable {
    let id: String
    let identity: String
    let displayName: String
    let rssi: Int
    let lastSeenSeconds: Int
    let temperatureC: Double?
    let batteryVoltage: Double?
    let gpioStateHigh: Bool?
    let sourceOrder: Int
}

@MainActor
final class ConfigAssignViewModel: ObservableObject {
    @Published private(set) var candidates: [AssignDeviceCandidate] = []
    @Published private(set) var selectedDeviceKey: String?
    @Published private(set) var inferredIdentity: String = ""
    @Published private(set) var searchText: String = ""
    @Published private(set) var sortBySignalStrength = false

    private let parsed: IN120CfgParseResult
    private let expectedCompanyId: UInt16
    private let expectedCompanyIdsFromCfg: Set<UInt16>
    private let initialIdentityHint: String
    private let recentWindowSeconds: TimeInterval
    private var allDevices: [DiscoveredDevice] = []
    private var hasUserEditedSearch = false
    private var stableOrder: [String] = []
    private var lastSignalSortUpdate: Date = .distantPast
    private var lastNow: Date = Date()

    init(parsed: IN120CfgParseResult, expectedCompanyId: UInt16, recentWindowSeconds: TimeInterval = NanoBeaconFreshness.recentlySeenInterval) {
        self.parsed = parsed
        self.expectedCompanyId = expectedCompanyId
        let cfgIds = Set(parsed.advProfiles.map(\.companyId))
        let endianFallbackIds = Set(cfgIds.map { ($0 >> 8) | ($0 << 8) })
        self.expectedCompanyIdsFromCfg = cfgIds.union(endianFallbackIds)
        self.initialIdentityHint = parsed.expectedLocalNameValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.recentWindowSeconds = recentWindowSeconds
        self.searchText = self.initialIdentityHint
    }

    func updateDevices(_ devices: [DiscoveredDevice], now: Date = Date()) {
        allDevices = devices
        recompute(now: now, forceSignalSort: false)
    }

    func setSearchText(_ text: String) {
        hasUserEditedSearch = true
        searchText = text
        recompute(now: lastNow, forceSignalSort: false)
    }

    func setSortBySignal(_ enabled: Bool, now: Date = Date()) {
        guard sortBySignalStrength != enabled else { return }
        sortBySignalStrength = enabled
        recompute(now: now, forceSignalSort: true)
    }

    func selectDevice(_ key: String) {
        selectedDeviceKey = key
    }

    private func recompute(now: Date, forceSignalSort: Bool) {
        lastNow = now
        let raw = allDevices.enumerated().compactMap { (index, device) in
            makeCandidate(from: device, sourceOrder: index, now: now)
        }
        let deduped = dedupe(raw)
        let inferred = inferIdentity(from: deduped)
        inferredIdentity = inferred
        if !hasUserEditedSearch {
            if !initialIdentityHint.isEmpty {
                searchText = initialIdentityHint
            } else {
                searchText = inferred
            }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetIdentity = query.isEmpty ? inferred : query
        let filtered = deduped.filter { candidate in
            matchesIdentity(candidate.identity, target: targetIdentity)
        }

        candidates = order(filtered, now: now, forceSignalSort: forceSignalSort)
        let keys = Set(candidates.map { $0.id })
        if let selectedDeviceKey, !keys.contains(selectedDeviceKey) {
            self.selectedDeviceKey = nil
        }
        if candidates.count == 1 {
            selectedDeviceKey = candidates[0].id
        }
    }

    private func makeCandidate(from device: DiscoveredDevice, sourceOrder: Int, now: Date) -> AssignDeviceCandidate? {
        let age = now.timeIntervalSince(device.lastSeen)
        guard age <= recentWindowSeconds else { return nil }

        var identity: String?
        var previewTemp: Double?
        var previewVcc: Double?
        var previewGPIO: Bool?

        if let manufacturerData = device.manufacturerData {
            let packetCompanyId = BLEParser.parseCompanyId(manufacturerData)
            if expectedCompanyIdsFromCfg.isEmpty {
                guard packetCompanyId == expectedCompanyId else { return nil }
            } else {
                guard let packetCompanyId, expectedCompanyIdsFromCfg.contains(packetCompanyId) else { return nil }
            }
            var parsedAd = BLEParser.parseManufacturerData(manufacturerData, profile: previewProfile, macConfig: .default)
            if parsedAd.derivedLocalName == nil {
                // Imported prefix can differ slightly at runtime across firmware variants.
                // Fall back to parsing without strict imported-prefix gating to keep assign discovery usable.
                let relaxed = BLEParser.parseManufacturerData(manufacturerData, profile: relaxedPreviewProfile, macConfig: .default)
                if relaxed.derivedLocalName != nil {
                    parsedAd = relaxed
                }
            }
            switch parsed.localNameSource {
            case .utf8:
                identity = device.advertisedName ?? parsedAd.derivedLocalName ?? device.displayName
            case .bdaddr, .custID:
                identity = parsedAd.derivedLocalName
            }
            previewTemp = parsedAd.temperatureC
            previewVcc = parsedAd.batteryVoltage
            previewGPIO = parsedAd.gpioStateHigh
        } else if parsed.localNameSource == .utf8 {
            identity = device.advertisedName ?? device.displayName
        }

        guard let normalizedIdentity = normalizeIdentity(identity), !normalizedIdentity.isEmpty else {
            return nil
        }

        return AssignDeviceCandidate(
            id: device.deviceKey,
            identity: normalizedIdentity,
            displayName: device.displayName,
            rssi: device.rssi,
            lastSeenSeconds: max(0, Int(age)),
            temperatureC: previewTemp,
            batteryVoltage: previewVcc,
            gpioStateHigh: previewGPIO,
            sourceOrder: sourceOrder
        )
    }

    private func inferIdentity(from candidates: [AssignDeviceCandidate]) -> String {
        if !initialIdentityHint.isEmpty {
            return initialIdentityHint
        }
        let sorted = candidates.sorted { lhs, rhs in
            if lhs.rssi != rhs.rssi { return lhs.rssi > rhs.rssi }
            if lhs.lastSeenSeconds != rhs.lastSeenSeconds { return lhs.lastSeenSeconds < rhs.lastSeenSeconds }
            return lhs.sourceOrder < rhs.sourceOrder
        }
        return sorted.first?.identity ?? ""
    }

    private func dedupe(_ input: [AssignDeviceCandidate]) -> [AssignDeviceCandidate] {
        var latestByKey: [String: AssignDeviceCandidate] = [:]
        for candidate in input {
            if let existing = latestByKey[candidate.id] {
                if candidate.lastSeenSeconds < existing.lastSeenSeconds {
                    latestByKey[candidate.id] = candidate
                } else if candidate.lastSeenSeconds == existing.lastSeenSeconds && candidate.rssi > existing.rssi {
                    latestByKey[candidate.id] = candidate
                }
            } else {
                latestByKey[candidate.id] = candidate
            }
        }
        return Array(latestByKey.values).sorted { $0.sourceOrder < $1.sourceOrder }
    }

    private func order(_ input: [AssignDeviceCandidate], now: Date, forceSignalSort: Bool) -> [AssignDeviceCandidate] {
        var updatedOrder = stableOrder.filter { key in input.contains(where: { $0.id == key }) }
        for candidate in input where !updatedOrder.contains(candidate.id) {
            updatedOrder.append(candidate.id)
        }

        if sortBySignalStrength {
            let canResort = forceSignalSort || now.timeIntervalSince(lastSignalSortUpdate) >= 1
            if canResort {
                let stableIndex = Dictionary(uniqueKeysWithValues: updatedOrder.enumerated().map { ($1, $0) })
                let sorted = input.sorted { lhs, rhs in
                    if lhs.rssi != rhs.rssi { return lhs.rssi > rhs.rssi }
                    return (stableIndex[lhs.id] ?? lhs.sourceOrder) < (stableIndex[rhs.id] ?? rhs.sourceOrder)
                }
                stableOrder = sorted.map { $0.id }
                lastSignalSortUpdate = now
                return sorted
            }
        }

        stableOrder = updatedOrder
        let stableIndex = Dictionary(uniqueKeysWithValues: stableOrder.enumerated().map { ($1, $0) })
        return input.sorted { lhs, rhs in
            (stableIndex[lhs.id] ?? lhs.sourceOrder) < (stableIndex[rhs.id] ?? rhs.sourceOrder)
        }
    }

    private func normalizeIdentity(_ value: String?) -> String? {
        value?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func matchesIdentity(_ identity: String, target: String) -> Bool {
        let lhs = identity.trimmingCharacters(in: .whitespacesAndNewlines)
        let rhs = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lhs.isEmpty, !rhs.isEmpty else { return false }
        switch parsed.localNameSource {
        case .utf8:
            return lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        case .bdaddr, .custID:
            return lhs.compare(rhs, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    private var previewProfile: DeviceProfile {
        var profile = DeviceProfile.default(id: "__cfg_assign_preview__", localName: "")
        profile.localNameSource = parsed.localNameSource
        profile.localNameDataLength = parsed.localNameFieldLength
        if let firstAdvProfile = parsed.advProfiles.first {
            profile.importAdvSetId = firstAdvProfile.advSetId
            profile.importCompanyId = firstAdvProfile.companyId
            profile.importRemainingPrefixHex = firstAdvProfile.remainingPrefix.map { String(format: "%02X", $0) }.joined()
            profile.importExpectedMinLen = firstAdvProfile.expectedMinLen
            let tempField = firstAdvProfile.fields.first(where: { $0.name.caseInsensitiveCompare("TEMP") == .orderedSame })
            let vccField = firstAdvProfile.fields.first(where: { $0.name.caseInsensitiveCompare("VCC") == .orderedSame })
            let gpioField = firstAdvProfile.fields.first(where: { $0.name.caseInsensitiveCompare("GPIO") == .orderedSame })
            profile.tempDataOffset = tempField?.offset ?? 0
            profile.tempDataLength = tempField?.size ?? 0
            profile.vccDataOffset = vccField?.offset ?? 0
            profile.vccDataLength = vccField?.size ?? 0
            profile.gpioDataOffset = gpioField?.offset ?? 0
            profile.gpioDataLength = gpioField?.size ?? 0
        } else {
            profile.tempDataOffset = parsed.temperatureSpec?.offset ?? 0
            profile.tempDataLength = parsed.temperatureSpec?.length ?? 0
            profile.vccDataOffset = parsed.vccSpec?.offset ?? 0
            profile.vccDataLength = parsed.vccSpec?.length ?? 0
            profile.gpioDataOffset = parsed.gpioSpec?.offset ?? 0
            profile.gpioDataLength = parsed.gpioSpec?.length ?? 0
        }
        if let tempScale = parsed.tempUnitScale {
            profile.slope = tempScale
        }
        profile.vccScale = parsed.vccUnitScale
        return profile
    }

    private var relaxedPreviewProfile: DeviceProfile {
        var profile = previewProfile
        profile.importRemainingPrefixHex = nil
        return profile
    }
}

private struct CfgImportDraft: Identifiable {
    let id = UUID()
    let fileName: String
    let parsed: IN120CfgParseResult
}

private struct ConfigImportPreviewView: View {
    let draft: CfgImportDraft
    let expectedCompanyId: UInt16
    let onAssign: (AssignDeviceCandidate) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var bleManager: BLEObserverManager
    @StateObject private var viewModel: ConfigAssignViewModel

    init(draft: CfgImportDraft, expectedCompanyId: UInt16, onAssign: @escaping (AssignDeviceCandidate) -> Void) {
        self.draft = draft
        self.expectedCompanyId = expectedCompanyId
        self.onAssign = onAssign
        _viewModel = StateObject(wrappedValue: ConfigAssignViewModel(parsed: draft.parsed, expectedCompanyId: expectedCompanyId))
    }

    var body: some View {
        List {
            Section("Config") {
                row("File", draft.fileName)
                row("Local Name Type", localNameTypeDescription)
                row("Expected Local Name", expectedLocalNameDescription)
                if let localNameFormatDescription {
                    row("Format", localNameFormatDescription)
                }
                row("Temperature", specText(draft.parsed.temperatureSpec))
                row("VCC", specText(draft.parsed.vccSpec))
                row("GPIO", specText(draft.parsed.gpioSpec))
            }

            Section("Assign to Device") {
                TextField("Search identity", text: Binding(
                    get: { viewModel.searchText },
                    set: { viewModel.setSearchText($0) }
                ))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Toggle("Sort by signal strength", isOn: Binding(
                    get: { viewModel.sortBySignalStrength },
                    set: { viewModel.setSortBySignal($0) }
                ))

                if viewModel.candidates.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No matching IN120 device found nearby.")
                            .font(.headline)
                        Text("Turn on the sensor and bring it closer. Ensure Bluetooth is on.")
                            .font(.caption)
                            .foregroundColor(AppStyle.secondaryText)
                        Button("Rescan") {
                            bleManager.enableScanningFromUser()
                            viewModel.updateDevices(bleManager.qrDevicesSnapshot)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 6)
                } else {
                    ForEach(viewModel.candidates) { candidate in
                        HStack(alignment: .top, spacing: 12) {
                            NanoBeaconSensorIconView(visual: candidateVisual(candidate), size: 44)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(candidate.identity)
                                    .font(.headline)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    Text(candidate.displayName)
                                        .font(.caption)
                                        .foregroundColor(AppStyle.secondaryText)
                                        .lineLimit(1)
                                    Text(NanoBeaconRecognitionLabel.profileApplied.text)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(NanoBeaconRecognitionLabel.profileApplied.tint)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(NanoBeaconRecognitionLabel.profileApplied.tint.opacity(0.10))
                                        .clipShape(Capsule())
                                }
                                HStack(spacing: 10) {
                                    Text(candidate.rssi <= -127 ? "RSSI —" : "RSSI \(candidate.rssi)")
                                    Text("Seen \(candidate.lastSeenSeconds)s")
                                    if draft.parsed.temperatureSpec != nil {
                                        Text("T \(tempText(candidate.temperatureC))")
                                    }
                                    if draft.parsed.vccSpec != nil {
                                        Text("V \(vccText(candidate.batteryVoltage))")
                                    }
                                    if draft.parsed.gpioSpec != nil {
                                        Text("GPIO \(gpioText(candidate.gpioStateHigh))")
                                    }
                                }
                                .font(.caption2)
                                .foregroundColor(AppStyle.secondaryText)
                            }
                            Spacer(minLength: 0)
                            Button("Add") {
                                onAssign(candidate)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
            }
        }
        .navigationTitle("Config Preview")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
        .onAppear {
            bleManager.beginQRDiscoverySession()
            viewModel.updateDevices(bleManager.qrDevicesSnapshot)
        }
        .onDisappear {
            bleManager.endQRDiscoverySession()
        }
        .onReceive(bleManager.$qrDevicesSnapshot) { snapshot in
            viewModel.updateDevices(snapshot)
        }
    }

    private var localNameTypeDescription: String {
        switch draft.parsed.localNameSource {
        case .utf8: return "UTF-8"
        case .bdaddr: return "BD Address (Hex)"
        case .custID: return "Customer Product ID"
        }
    }

    private var expectedLocalNameDescription: String {
        if let expected = draft.parsed.expectedLocalNameValue, !expected.isEmpty {
            return expected
        }
        switch draft.parsed.localNameSource {
        case .utf8:
            return "From advertisement (UTF-8)"
        case .bdaddr:
            return "Derived from BD Address bytes at runtime"
        case .custID:
            return "Derived from customer ID bytes at runtime"
        }
    }

    private var localNameFormatDescription: String? {
        switch draft.parsed.localNameSource {
        case .utf8:
            return nil
        case .bdaddr:
            let chars = max(1, draft.parsed.localNameFieldLength * 2)
            return String(repeating: "X", count: chars) + " (\(draft.parsed.localNameFieldLength) bytes hex)"
        case .custID:
            return "CUST-XXXXXXXX (4 bytes hex)"
        }
    }

    private func specText(_ spec: FieldParseSpec?) -> String {
        guard let spec else { return "Not available" }
        return "offset \(spec.offset), len \(spec.length)"
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundColor(AppStyle.secondaryText)
        }
    }

    private func tempText(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.1f°C", value)
    }

    private func vccText(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.2fV", value)
    }

    private func gpioText(_ value: Bool?) -> String {
        guard let value else { return "—" }
        return value ? "HIGH" : "LOW"
    }

    private func candidateVisual(_ candidate: AssignDeviceCandidate) -> NanoBeaconSensorVisual {
        NanoBeaconSensorVisualResolver.resolve(
            profile: nil,
            savedSensor: SavedSensor(
                id: candidate.id,
                expectedLocalName: candidate.identity,
                displayName: nil,
                configFileName: draft.fileName,
                expectedBdAddress: nil,
                isBDProvisioned: false,
                bdMatchEndianness: nil,
                tempOffset: draft.parsed.temperatureSpec?.offset,
                tempLen: draft.parsed.temperatureSpec?.length,
                vccOffset: draft.parsed.vccSpec?.offset,
                vccLen: draft.parsed.vccSpec?.length,
                gpioOffset: draft.parsed.gpioSpec?.offset,
                gpioLen: draft.parsed.gpioSpec?.length,
                createdAt: Date()
            ),
            hasTemperature: draft.parsed.temperatureSpec != nil,
            hasVcc: draft.parsed.vccSpec != nil,
            hasGpio: draft.parsed.gpioSpec != nil,
            gpioHigh: candidate.gpioStateHigh == true,
            hasLogging: false,
            isRecentlySeen: candidate.lastSeenSeconds <= Int(NanoBeaconFreshness.recentlySeenInterval),
            isConfigured: true
        )
    }
}
