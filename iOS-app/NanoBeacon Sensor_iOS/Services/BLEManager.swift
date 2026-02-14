import CoreBluetooth
import Foundation
import Combine
import os

@MainActor
final class BLEObserverManager: NSObject, ObservableObject {
    @Published private(set) var publishedDevicesSnapshot: [DiscoveredDevice] = []
    @Published private(set) var devicesByKey: [String: DiscoveredDevice] = [:]
    @Published private(set) var liveDevicesByKey: [String: LiveDeviceState] = [:]
    @Published private(set) var qrDevicesSnapshot: [DiscoveredDevice] = []
    @Published private(set) var isScanningActive = false
    @Published var isScanningEnabled: Bool {
        didSet { persistScanEnabled() }
    }
    @Published var bluetoothState: CBManagerState = .unknown

    var publishedDevicesSnapshotPublisher: AnyPublisher<[DiscoveredDevice], Never> {
        $publishedDevicesSnapshot.eraseToAnyPublisher()
    }

    private var centralManager: CBCentralManager!
    private var internalDevicesByKey: [String: DiscoveredDevice] = [:]
    private var qrDevicesByPeripheral: [String: DiscoveredDevice] = [:]
    private var orderedKeys: [String] = []
    private var cancellables = Set<AnyCancellable>()
    private var statusTimer: AnyCancellable?
    private var appIsActive = true
    private var publishTask: Task<Void, Never>?
    private let connectionTimeout: TimeInterval = 60
    private let connectedWindow: TimeInterval = 10
    private var uiReady = false
    private var firstDeviceSeen = false

    private let settings: AppSettings
    private let profileStore: DeviceProfileStore
    private let addedStore: AddedSensorsStore
    private let logStore: TemperatureLogStore
    private let notificationManager: NotificationManager
    private let logger = Logger(subsystem: "com.inplaytech.nanobeaconthermostat", category: "BLE")
    private let scanEnabledKey = "NanoBeaconThermostat.ScanEnabled"
    private let defaults: UserDefaults

    init(settings: AppSettings, profileStore: DeviceProfileStore, addedStore: AddedSensorsStore, logStore: TemperatureLogStore, notificationManager: NotificationManager, defaults: UserDefaults = .standard) {
        self.settings = settings
        self.profileStore = profileStore
        self.addedStore = addedStore
        self.logStore = logStore
        self.notificationManager = notificationManager
        self.defaults = defaults
        self.isScanningEnabled = defaults.bool(forKey: scanEnabledKey)
        super.init()
        // UI freeze root cause: high-frequency @Published updates + main-thread parsing.
        // Fix: background parsing and throttled snapshots from a single long-lived manager.
        logger.info("BLEObserverManager init")
        StartupProfiler.mark("BLEObserverManager init complete")
        centralManager = CBCentralManager(delegate: self, queue: .main)

        settings.$snapshot
            .sink { [weak self] _ in
                self?.refreshParsing()
                self?.publishDevicesDebounced()
            }
            .store(in: &cancellables)

        profileStore.$profiles
            .sink { [weak self] _ in
                self?.refreshDisplayNames()
                self?.refreshParsing()
                self?.publishDevicesDebounced()
            }
            .store(in: &cancellables)

        statusTimer = Timer.publish(every: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.refreshConnectionStatus()
            }
    }

    deinit {
        logger.info("BLEObserverManager deinit")
    }

    func toggleScanningEnabled() {
        setScanningEnabled(!isScanningEnabled, reason: .user)
    }

    func enableScanningFromUser() {
        setScanningEnabled(true, reason: .user)
    }

    func disableScanningFromUser() {
        setScanningEnabled(false, reason: .user)
    }

    func setScanningEnabled(_ enabled: Bool, reason: ScanReason) {
        isScanningEnabled = enabled
        logger.info("Set scanning enabled: \(enabled) reason=\(reason.rawValue)")
        updateScanningState(reason: reason)
    }

    func handleScenePhase(active: Bool) {
        appIsActive = active
        updateScanningState(reason: active ? .lifecycleActive : .lifecycleInactive)
    }

    func setUIReady() {
        guard !uiReady else { return }
        uiReady = true
        StartupProfiler.mark("UI ready - allow scanning")
        updateScanningState(reason: .lifecycleActive)
    }

    func device(for key: String) -> DiscoveredDevice? {
        devicesByKey[key]
    }

    private func updateScanningState(reason: ScanReason) {
        let shouldScan = uiReady && isScanningEnabled && appIsActive && bluetoothState == .poweredOn
        if shouldScan {
            startScan(reason: reason)
        } else {
            stopScan(reason: reason)
        }
    }

    private func startScan(reason: ScanReason) {
        guard bluetoothState == .poweredOn else { return }
        guard !isScanningActive else { return }
        isScanningActive = true
        logger.info("Start scan reason=\(reason.rawValue)")
        StartupProfiler.mark("BLE scan started")
        centralManager.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    private func stopScan(reason: ScanReason) {
        guard isScanningActive else { return }
        logger.info("Stop scan reason=\(reason.rawValue)")
        centralManager.stopScan()
        isScanningActive = false
    }

    private func persistScanEnabled() {
        defaults.set(isScanningEnabled, forKey: scanEnabledKey)
    }

    private func handleAdvertisement(peripheral: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let advertisedName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name
        let deviceUuid = peripheral.identifier.uuidString
        guard let manufacturerData else {
            logger.debug("Missing manufacturer data for \(deviceUuid, privacy: .public)")
            return
        }

        let rssiValue = rssi.intValue
        let globalConfig = settings.snapshot
        let macConfig = globalConfig.macExtractionConfig
        let companyId = BLEParser.parseCompanyId(manufacturerData)
        let companyIds: Set<UInt16> = companyId.map { Set([$0]) } ?? []
        let rawAdvHex = sanitizeAdvertisementHex(
            localName: advertisedName,
            manufacturerData: manufacturerData
        )
        let manufacturerSummary = manufacturerSummary(
            companyId: companyId,
            manufacturerLength: manufacturerData.count
        )
        let payload = manufacturerData.count >= 2 ? manufacturerData.subdata(in: 2..<manufacturerData.count) : Data()
        let mac = BLEParser.parseMac(from: payload, config: macConfig)

        let stableBaseKey = DeviceKey.stable(peripheralId: deviceUuid, companyId: companyId)
        let legacyComputedKey = DeviceKey.make(peripheralId: deviceUuid, companyId: companyId, localName: advertisedName, mac: mac)
        var deviceKey = stableBaseKey
        updateQRDeviceSnapshot(
            peripheralId: deviceUuid,
            snapshotDeviceKey: deviceKey,
            advertisedName: advertisedName,
            manufacturerData: manufacturerData,
            mac: mac,
            rssi: rssiValue,
            seenAt: Date()
        )
        var importedProfileMatch = false
        if let companyId,
           let matchedAdvSetKey = resolveAdvSetKey(baseKey: deviceKey, companyId: companyId, payloadAfterCompanyId: payload) {
            deviceKey = matchedAdvSetKey
            importedProfileMatch = true
        }
        var isBDProvisionedMatch = false
        if let provisionedMatch = matchProvisionedBD(in: manufacturerData, settings: globalConfig) {
            deviceKey = provisionedMatch.sensor.id
            isBDProvisionedMatch = true
            if provisionedMatch.sensor.isBDProvisioned,
               provisionedMatch.sensor.bdMatchEndianness != provisionedMatch.endianness {
                var updated = provisionedMatch.sensor
                updated.bdMatchEndianness = provisionedMatch.endianness
                addedStore.addOrUpdate(updated)
            }
        }
        guard isBDProvisionedMatch || importedProfileMatch || companyId == globalConfig.manufacturerCompanyId else {
            return
        }
        let legacyKeys = [mac, advertisedName, deviceUuid, legacyComputedKey].compactMap { $0 }
        for legacyKey in legacyKeys where deviceKey != legacyKey {
            if addedStore.isAdded(legacyKey) {
                addedStore.migrateKey(from: legacyKey, to: deviceKey)
            }
            if let legacyProfile = profileStore.profile(for: legacyKey) {
                profileStore.migrateKey(from: legacyKey, to: deviceKey, localName: advertisedName ?? deviceKey, mac: mac, legacyProfile: legacyProfile)
            }
        }

        logger.debug("Adv key=\(deviceKey, privacy: .public) local=\(advertisedName ?? "", privacy: .public)")

        Task.detached { [weak self] in
            guard let self else { return }
            let profile = await MainActor.run {
                self.profileStore.profile(for: deviceKey, localName: advertisedName ?? deviceKey, mac: mac)
            }
            let parsed = BLEParser.parseManufacturerData(manufacturerData, profile: profile, macConfig: macConfig)
            let companyMatch = isBDProvisionedMatch || importedProfileMatch || parsed.companyId == globalConfig.manufacturerCompanyId

            if profile.filterByLocalNameEnabled {
                let filter = profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                if filter.isEmpty { return }
                let candidateName = parsed.derivedLocalName ?? advertisedName
                guard let candidateName else { return }
                if candidateName.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) == nil { return }
            }

            await MainActor.run {
                self.applyParsedAdvertisement(
                    profile: profile,
                    deviceKey: deviceKey,
                    advertisedName: advertisedName,
                    deviceUuid: deviceUuid,
                    mac: mac,
                    manufacturerData: manufacturerData,
                    parsed: parsed,
                    rssi: rssiValue,
                    companyId: companyId,
                    companyMatch: companyMatch,
                    companyIds: companyIds,
                    rawAdvHex: rawAdvHex,
                    manufacturerSummary: manufacturerSummary
                )
            }
        }
    }

    private func applyParsedAdvertisement(
        profile: DeviceProfile,
        deviceKey: String,
        advertisedName: String?,
        deviceUuid: String,
        mac: String?,
        manufacturerData: Data,
        parsed: ParsedAdvertisement,
        rssi: Int,
        companyId: UInt16?,
        companyMatch: Bool,
        companyIds: Set<UInt16>,
        rawAdvHex: String?,
        manufacturerSummary: String?
    ) {
        let now = Date()
        let derivedName = parsed.derivedLocalName
        let baseName = derivedName ?? advertisedName ?? "Unknown"
        let displayName = profile.customName.isEmpty ? baseName : profile.customName
        let temperatureC = parsed.temperatureC
        let batteryVoltage = parsed.batteryVoltage
        let gpioStateHigh = parsed.gpioStateHigh
        if temperatureC == nil && batteryVoltage == nil && gpioStateHigh == nil {
            logger.debug("Parsed no temperature, battery, or gpio for \(deviceKey, privacy: .public)")
        }

        let isViolation: Bool
        if let temperatureC {
            isViolation = ThresholdEvaluator.isViolation(temperatureC: temperatureC, profile: profile)
        } else {
            isViolation = false
        }

        let liveState = LiveDeviceState(
            deviceKey: deviceKey,
            lastSeen: now,
            temperatureC: temperatureC,
            batteryVoltage: batteryVoltage,
            gpioStateHigh: gpioStateHigh,
            gpioLastUpdated: gpioStateHigh == nil ? nil : now,
            rssi: rssi,
            companyId: companyId,
            companyMatch: companyMatch
        )
        liveDevicesByKey[deviceKey] = liveState
        if !firstDeviceSeen {
            firstDeviceSeen = true
            StartupProfiler.mark("First device update")
        }

        let isNewDevice = internalDevicesByKey[deviceKey] == nil
        var device = internalDevicesByKey[deviceKey] ?? DiscoveredDevice(
            id: deviceKey,
            deviceKey: deviceKey,
            uuid: deviceUuid,
            mac: mac,
            advertisedLocalName: advertisedName,
            advertisedName: baseName,
            customName: profile.customName.isEmpty ? nil : profile.customName,
            displayName: displayName,
            companyIds: companyIds,
            rawAdvHex: rawAdvHex,
            manufacturerSummary: manufacturerSummary,
            temperatureC: temperatureC,
            rssi: rssi,
            firstSeenAt: now,
            lastSeen: now,
            isViolation: isViolation,
            isConnected: false,
            manufacturerDataLength: manufacturerData.count,
            payloadLength: parsed.payload.count,
            companyId: parsed.companyId,
            batteryVoltage: batteryVoltage,
            gpioStateHigh: gpioStateHigh,
            gpioLastUpdated: gpioStateHigh == nil ? nil : now,
            companyMatch: companyMatch,
            manufacturerData: manufacturerData
        )

        device.mac = parsed.mac ?? mac ?? device.mac
        device.advertisedLocalName = advertisedName ?? device.advertisedLocalName
        device.advertisedName = baseName
        device.customName = profile.customName.isEmpty ? device.customName : profile.customName
        device.displayName = displayName
        device.companyIds = companyIds
        device.rawAdvHex = rawAdvHex
        device.manufacturerSummary = manufacturerSummary
        device.temperatureC = temperatureC
        device.rssi = rssi
        device.lastSeen = now
        device.isViolation = isViolation
        device.isConnected = companyMatch
        device.manufacturerDataLength = manufacturerData.count
        device.payloadLength = parsed.payload.count
        device.companyId = parsed.companyId ?? device.companyId
        device.batteryVoltage = batteryVoltage
        device.gpioStateHigh = gpioStateHigh
        device.gpioLastUpdated = gpioStateHigh == nil ? nil : now
        device.companyMatch = companyMatch
        device.manufacturerData = manufacturerData

        internalDevicesByKey[deviceKey] = device
        if isNewDevice {
            orderedKeys.append(deviceKey)
        }
        publishDevicesDebounced()

        if let temperatureC {
            logStore.appendIfNeeded(deviceId: deviceKey, mac: mac, temperatureC: temperatureC, timestamp: now, isViolation: isViolation)
            if profile.enableThresholdAlerts,
               let direction = ThresholdEvaluator.violationDirection(temperatureC: temperatureC, profile: profile) {
                notificationManager.scheduleThresholdNotification(
                    deviceName: displayName,
                    deviceId: deviceKey,
                    direction: direction,
                    temperatureC: temperatureC,
                    cooldownSeconds: profile.alertCooldownSeconds
                )
            }
        }
    }

    private func refreshDisplayNames() {
        for (key, var device) in internalDevicesByKey {
            if let profile = profileStore.profile(for: device.deviceKey) {
                let custom = profile.customName.isEmpty ? nil : profile.customName
                device.customName = custom
                device.displayName = custom ?? device.advertisedName ?? "Unknown"
            }
            internalDevicesByKey[key] = device
        }
    }

    private func publishDevicesDebounced() {
        guard publishTask == nil else { return }
        publishTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            await MainActor.run {
                self?.publishTask = nil
                self?.publishDevices()
            }
        }
    }

    private func publishDevices() {
        let now = Date()
        let currentKeys = Set(internalDevicesByKey.keys)
        if orderedKeys.isEmpty {
            orderedKeys = internalDevicesByKey.values.sorted { $0.firstSeenAt < $1.firstSeenAt }.map { $0.deviceKey }
        } else {
            orderedKeys = orderedKeys.filter { currentKeys.contains($0) }
            for key in internalDevicesByKey.keys where !orderedKeys.contains(key) {
                orderedKeys.append(key)
            }
        }

        let snapshot = orderedKeys.compactMap { key -> DiscoveredDevice? in
            guard var device = internalDevicesByKey[key] else { return nil }
            let isRecent = now.timeIntervalSince(device.lastSeen) <= connectedWindow
            device.isConnected = (device.companyMatch == true) && isRecent
            return device
        }
        let addedKeys = Set(addedStore.sensorKeys)
        let added = snapshot.filter { addedKeys.contains($0.deviceKey) }
        let nearby = snapshot.filter { !addedKeys.contains($0.deviceKey) }
        publishedDevicesSnapshot = added + nearby
        devicesByKey = internalDevicesByKey
        logger.debug("Published devices snapshot: \(self.publishedDevicesSnapshot.count, privacy: .public)")
    }

    private func refreshParsing() {
        let globalConfig = settings.snapshot
        var updated: [String: DiscoveredDevice] = [:]
        for (key, var device) in internalDevicesByKey {
            guard let data = device.manufacturerData else {
                updated[key] = device
                continue
            }
            guard let profile = profileStore.profile(for: device.deviceKey) else {
                updated[key] = device
                continue
            }
            let parsed = BLEParser.parseManufacturerData(data, profile: profile, macConfig: globalConfig.macExtractionConfig)
            let isBDProvisioned = addedStore.sensor(for: key)?.isBDProvisioned == true
            let importedMatch = importedCompanyMatch(profile: profile, parsedCompanyId: parsed.companyId)
            let companyMatch = isBDProvisioned || importedMatch || parsed.companyId == globalConfig.manufacturerCompanyId
            if !companyMatch {
                continue
            }

            if profile.filterByLocalNameEnabled {
                let filter = profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                if filter.isEmpty { continue }
                let candidateName = parsed.derivedLocalName ?? device.advertisedName
                guard let candidateName else { continue }
                if candidateName.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                    continue
                }
            }

            device.companyId = parsed.companyId
            device.payloadLength = parsed.payload.count
            device.mac = parsed.mac ?? device.mac
            device.temperatureC = parsed.temperatureC
            device.batteryVoltage = parsed.batteryVoltage
            device.gpioStateHigh = parsed.gpioStateHigh
            device.gpioLastUpdated = parsed.gpioStateHigh == nil ? nil : Date()
            device.companyMatch = companyMatch
            let customName = profile.customName.isEmpty ? nil : profile.customName
            device.customName = customName
            let baseName = parsed.derivedLocalName ?? device.advertisedName ?? "Unknown"
            device.advertisedName = baseName
            device.displayName = customName ?? baseName
            if let temp = device.temperatureC {
                device.isViolation = ThresholdEvaluator.isViolation(temperatureC: temp, profile: profile)
            }
            updated[key] = device
            liveDevicesByKey[key] = LiveDeviceState(
                deviceKey: key,
                lastSeen: device.lastSeen,
                temperatureC: parsed.temperatureC,
                batteryVoltage: parsed.batteryVoltage,
                gpioStateHigh: parsed.gpioStateHigh,
                gpioLastUpdated: parsed.gpioStateHigh == nil ? nil : Date(),
                rssi: device.rssi,
                companyId: parsed.companyId,
                companyMatch: companyMatch
            )
        }
        internalDevicesByKey = updated
        orderedKeys = orderedKeys.filter { internalDevicesByKey[$0] != nil }
    }

    private func matchProvisionedBD(in manufacturerData: Data, settings: AppSettingsSnapshot) -> (sensor: SavedSensor, endianness: BDEndianness)? {
        let provisioned = addedStore.sensors.filter { $0.isBDProvisioned && $0.expectedBdAddress != nil }
        guard !provisioned.isEmpty else { return nil }
        let bytes = Array(manufacturerData)

        for sensor in provisioned {
            guard let expected = sensor.expectedBdAddress, let normalizedExpected = BLEParser.normalizedMacString(expected) else { continue }
            if let candidates = BLEParser.extractEmbeddedBdAddressCandidates(
                from: manufacturerData,
                offsetFromCompanyId: settings.bdAddressOffsetFromCompanyId,
                length: settings.bdAddressLength
            ) {
                if normalizedExpected == candidates.normal {
                    return (sensor, .normal)
                }
                if normalizedExpected == candidates.reversed {
                    return (sensor, .reversed)
                }
            }

            // Fallback: slide across manufacturer payload after company id and check both endian orders.
            if bytes.count >= 8 {
                for start in 2...(bytes.count - 6) {
                    let window = Array(bytes[start..<(start + 6)])
                    let normal = BLEParser.formatMac(window, reversed: false)
                    if normalizedExpected == normal {
                        return (sensor, .normal)
                    }
                    let reversed = BLEParser.formatMac(window, reversed: true)
                    if normalizedExpected == reversed {
                        return (sensor, .reversed)
                    }
                }
            }
        }
        return nil
    }

    private func resolveAdvSetKey(baseKey: String, companyId: UInt16, payloadAfterCompanyId: Data) -> String? {
        let advProfiles: [AdvProfile] = profileStore.profiles.values.compactMap { profile in
            guard profile.id.hasPrefix(baseKey + "#adv") else { return nil }
            guard let importedCompanyId = profile.importCompanyId else { return nil }
            let prefixBytes = parseHexBytes(profile.importRemainingPrefixHex)
            var fields: [FieldSpec] = []
            if profile.tempDataLength > 0 {
                fields.append(FieldSpec(name: "TEMP", size: profile.tempDataLength, offset: profile.tempDataOffset))
            }
            if profile.vccDataLength > 0 {
                fields.append(FieldSpec(name: "VCC", size: profile.vccDataLength, offset: profile.vccDataOffset))
            }
            if profile.gpioDataLength > 0 {
                fields.append(FieldSpec(name: "GPIO", size: profile.gpioDataLength, offset: profile.gpioDataOffset))
            }
            return AdvProfile(
                advSetId: profile.importAdvSetId ?? 0,
                companyId: importedCompanyId,
                remainingPrefix: prefixBytes,
                fields: fields,
                expectedMinLen: profile.importExpectedMinLen
            )
        }
        guard !advProfiles.isEmpty else { return nil }
        let companyMatched = advProfiles.filter { companyIdsEquivalent($0.companyId, companyId) }
        guard !companyMatched.isEmpty else { return nil }

        // Prefer strict prefix/length match first.
        let prefixMatched = companyMatched.filter { payloadAfterCompanyId.starts(with: $0.remainingPrefix) }
        if let matched = chooseBestAdvProfile(from: prefixMatched, payloadLength: payloadAfterCompanyId.count) {
            return "\(baseKey)#adv\(matched.advSetId)"
        }

        // Fallback for firmware variants where a static prefix byte can drift:
        // if there is only one company-compatible adv-set, route packets to it.
        if companyMatched.count == 1, let only = companyMatched.first {
            return "\(baseKey)#adv\(only.advSetId)"
        }
        return nil
    }

    private func chooseBestAdvProfile(from profiles: [AdvProfile], payloadLength: Int) -> AdvProfile? {
        guard !profiles.isEmpty else { return nil }
        return profiles.sorted { lhs, rhs in
            if lhs.remainingPrefix.count != rhs.remainingPrefix.count {
                return lhs.remainingPrefix.count > rhs.remainingPrefix.count
            }
            let lhsDelta = abs((lhs.expectedMinLen ?? payloadLength) - payloadLength)
            let rhsDelta = abs((rhs.expectedMinLen ?? payloadLength) - payloadLength)
            if lhsDelta != rhsDelta {
                return lhsDelta < rhsDelta
            }
            if lhs.advSetId == 0 && rhs.advSetId != 0 { return false }
            if rhs.advSetId == 0 && lhs.advSetId != 0 { return true }
            return lhs.advSetId < rhs.advSetId
        }.first
    }

    private func companyIdsEquivalent(_ imported: UInt16, _ packet: UInt16) -> Bool {
        if imported == packet { return true }
        let swapped = (imported >> 8) | (imported << 8)
        return swapped == packet
    }

    private func importedCompanyMatch(profile: DeviceProfile, parsedCompanyId: UInt16?) -> Bool {
        guard let imported = profile.importCompanyId, let parsedCompanyId else { return false }
        return companyIdsEquivalent(imported, parsedCompanyId)
    }

    private func parseHexBytes(_ value: String?) -> [UInt8] {
        let normalized = (value ?? "").uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        guard normalized.count >= 2 else { return [] }
        let even = normalized.count - (normalized.count % 2)
        var bytes: [UInt8] = []
        var index = normalized.startIndex
        for _ in stride(from: 0, to: even, by: 2) {
            let next = normalized.index(index, offsetBy: 2)
            guard let byte = UInt8(normalized[index..<next], radix: 16) else { return [] }
            bytes.append(byte)
            index = next
        }
        return bytes
    }

    private func refreshConnectionStatus() {
        let now = Date()
        let expiredKeys = internalDevicesByKey.filter { now.timeIntervalSince($0.value.lastSeen) > connectionTimeout }.map { $0.key }
        if !expiredKeys.isEmpty {
            for key in expiredKeys {
                internalDevicesByKey.removeValue(forKey: key)
                liveDevicesByKey.removeValue(forKey: key)
                orderedKeys.removeAll { $0 == key }
            }
            publishDevicesDebounced()
        }
        let qrExpired = qrDevicesByPeripheral.filter { now.timeIntervalSince($0.value.lastSeen) > connectionTimeout }.map { $0.key }
        if !qrExpired.isEmpty {
            qrExpired.forEach { qrDevicesByPeripheral.removeValue(forKey: $0) }
            qrDevicesSnapshot = qrDevicesByPeripheral.values.sorted { $0.lastSeen > $1.lastSeen }
        }
    }

    private func updateQRDeviceSnapshot(
        peripheralId: String,
        snapshotDeviceKey: String,
        advertisedName: String?,
        manufacturerData: Data,
        mac: String?,
        rssi: Int,
        seenAt: Date
    ) {
        let key = snapshotDeviceKey
        var existing = qrDevicesByPeripheral[peripheralId] ?? DiscoveredDevice(
            id: key,
            deviceKey: key,
            uuid: peripheralId,
            mac: mac,
            advertisedLocalName: advertisedName,
            advertisedName: advertisedName,
            customName: nil,
            displayName: advertisedName ?? key,
            companyIds: BLEParser.parseCompanyId(manufacturerData).map { Set([$0]) } ?? [],
            rawAdvHex: sanitizeAdvertisementHex(localName: advertisedName, manufacturerData: manufacturerData),
            manufacturerSummary: manufacturerSummary(
                companyId: BLEParser.parseCompanyId(manufacturerData),
                manufacturerLength: manufacturerData.count
            ),
            temperatureC: nil,
            rssi: rssi,
            firstSeenAt: seenAt,
            lastSeen: seenAt,
            isViolation: false,
            isConnected: false,
            manufacturerDataLength: manufacturerData.count,
            payloadLength: manufacturerData.count >= 2 ? manufacturerData.count - 2 : 0,
            companyId: BLEParser.parseCompanyId(manufacturerData),
            batteryVoltage: nil,
            gpioStateHigh: nil,
            gpioLastUpdated: nil,
            companyMatch: nil,
            manufacturerData: manufacturerData
        )
        existing.advertisedLocalName = advertisedName ?? existing.advertisedLocalName
        existing = DiscoveredDevice(
            id: key,
            deviceKey: key,
            uuid: existing.uuid,
            mac: existing.mac,
            advertisedLocalName: existing.advertisedLocalName,
            advertisedName: existing.advertisedName,
            customName: existing.customName,
            displayName: existing.displayName,
            companyIds: existing.companyIds,
            rawAdvHex: existing.rawAdvHex,
            manufacturerSummary: existing.manufacturerSummary,
            temperatureC: existing.temperatureC,
            rssi: existing.rssi,
            firstSeenAt: existing.firstSeenAt,
            lastSeen: existing.lastSeen,
            isViolation: existing.isViolation,
            isConnected: existing.isConnected,
            manufacturerDataLength: existing.manufacturerDataLength,
            payloadLength: existing.payloadLength,
            companyId: existing.companyId,
            batteryVoltage: existing.batteryVoltage,
            gpioStateHigh: existing.gpioStateHigh,
            gpioLastUpdated: existing.gpioLastUpdated,
            companyMatch: existing.companyMatch,
            manufacturerData: existing.manufacturerData
        )
        existing.advertisedName = advertisedName ?? existing.advertisedName
        existing.displayName = advertisedName ?? existing.displayName
        existing.mac = mac ?? existing.mac
        existing.companyIds = BLEParser.parseCompanyId(manufacturerData).map { Set([$0]) } ?? []
        existing.rawAdvHex = sanitizeAdvertisementHex(localName: advertisedName, manufacturerData: manufacturerData)
        existing.manufacturerSummary = manufacturerSummary(
            companyId: BLEParser.parseCompanyId(manufacturerData),
            manufacturerLength: manufacturerData.count
        )
        existing.rssi = rssi
        existing.lastSeen = seenAt
        existing.manufacturerDataLength = manufacturerData.count
        existing.payloadLength = manufacturerData.count >= 2 ? manufacturerData.count - 2 : 0
        existing.companyId = BLEParser.parseCompanyId(manufacturerData)
        existing.manufacturerData = manufacturerData
        qrDevicesByPeripheral[peripheralId] = existing
        qrDevicesSnapshot = qrDevicesByPeripheral.values.sorted { $0.lastSeen > $1.lastSeen }
    }

    private func sanitizeAdvertisementHex(localName: String?, manufacturerData: Data?) -> String? {
        var bytes: [UInt8] = []
        if let localName, let localData = localName.data(using: .utf8), !localData.isEmpty {
            let maxLen = min(localData.count, 0xFE)
            bytes.append(UInt8(maxLen + 1))
            bytes.append(0x09)
            bytes.append(contentsOf: localData.prefix(maxLen))
        }
        if let manufacturerData, !manufacturerData.isEmpty {
            let maxLen = min(manufacturerData.count, 0xFE)
            bytes.append(UInt8(maxLen + 1))
            bytes.append(0xFF)
            bytes.append(contentsOf: manufacturerData.prefix(maxLen))
        }
        guard !bytes.isEmpty else { return nil }
        var offset = 0
        var sanitized: [UInt8] = []
        while offset < bytes.count {
            let len = Int(bytes[offset])
            if len == 0 { break }
            let end = offset + 1 + len
            if end > bytes.count { break }
            sanitized.append(contentsOf: bytes[offset..<end])
            offset = end
        }
        guard !sanitized.isEmpty else { return nil }
        return sanitized.map { String(format: "%02X", $0) }.joined()
    }

    private func manufacturerSummary(companyId: UInt16?, manufacturerLength: Int) -> String? {
        guard let companyId else { return nil }
        return String(format: "CID 0x%04X, len %d", companyId, manufacturerLength)
    }
}

extension BLEObserverManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetoothState = central.state
        updateScanningState(reason: .bluetoothState)
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        handleAdvertisement(peripheral: peripheral, advertisementData: advertisementData, rssi: RSSI)
    }
}

enum ScanReason: String {
    case user
    case lifecycleActive
    case lifecycleInactive
    case bluetoothState
}

private enum DeviceKey {
    static func stable(peripheralId: String, companyId: UInt16?) -> String {
        let company = companyId.map { String(format: "%04X", $0) } ?? "0000"
        let peripheral = peripheralId.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return "PERIPH|\(peripheral)|\(company)"
    }

    static func make(peripheralId: String, companyId: UInt16?, localName: String?, mac: String?) -> String {
        let company = companyId.map { String(format: "%04X", $0) } ?? "0000"
        let local = (localName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let macPart = (mac ?? "NOMAC").replacingOccurrences(of: ":", with: "").uppercased()

        if local.isEmpty && macPart == "NOMAC" {
            let peripheral = peripheralId.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !peripheral.isEmpty {
                return "PERIPH|\(peripheral)"
            }
        }

        let normalizedLocal = local.isEmpty ? "UNKNOWN" : local
        return "\(company)|\(normalizedLocal)|\(macPart)"
    }
}
