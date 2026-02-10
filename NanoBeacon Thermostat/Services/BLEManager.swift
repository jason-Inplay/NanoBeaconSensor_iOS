import CoreBluetooth
import Foundation
import Combine
import os

@MainActor
final class BLEObserverManager: NSObject, ObservableObject {
    @Published private(set) var publishedDevicesSnapshot: [DiscoveredDevice] = []
    @Published private(set) var devicesByKey: [String: DiscoveredDevice] = [:]
    @Published private(set) var liveDevicesByKey: [String: LiveDeviceState] = [:]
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
    private var orderedKeys: [String] = []
    private var cancellables = Set<AnyCancellable>()
    private var statusTimer: AnyCancellable?
    private var appIsActive = true
    private var publishTask: Task<Void, Never>?
    private let connectionTimeout: TimeInterval = 60
    private let connectedWindow: TimeInterval = 10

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

    func device(for key: String) -> DiscoveredDevice? {
        devicesByKey[key]
    }

    private func updateScanningState(reason: ScanReason) {
        let shouldScan = isScanningEnabled && appIsActive && bluetoothState == .poweredOn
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
        let payload = manufacturerData.count >= 2 ? manufacturerData.subdata(in: 2..<manufacturerData.count) : Data()
        let mac = BLEParser.parseMac(from: payload, config: macConfig)

        let deviceKey = DeviceKey.make(peripheralId: deviceUuid, companyId: companyId, localName: advertisedName, mac: mac)
        let legacyKey = mac ?? advertisedName ?? deviceUuid
        if deviceKey != legacyKey {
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

            if profile.filterByCompanyIdEnabled {
                guard let expected = UInt16(profile.companyIdHexString, radix: 16),
                      let parsedCompanyId = parsed.companyId,
                      parsedCompanyId == expected else {
                    return
                }
            }

            if profile.filterByLocalNameEnabled {
                let filter = profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                if filter.isEmpty { return }
                guard let advertisedName else { return }
                if advertisedName.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) == nil { return }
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
                    globalConfig: globalConfig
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
        globalConfig: AppSettingsSnapshot
    ) {
        let now = Date()
        let displayName = profile.customName.isEmpty ? (advertisedName ?? "Unknown") : profile.customName
        let temperatureC = parsed.temperatureC
        let batteryVoltage = parsed.batteryVoltage
        if temperatureC == nil && batteryVoltage == nil {
            logger.debug("Parsed no temperature or battery data for \(deviceKey, privacy: .public)")
        }
        let companyMatch: Bool
        if profile.filterByCompanyIdEnabled {
            if let expected = UInt16(profile.companyIdHexString, radix: 16), let parsedCompanyId = parsed.companyId {
                companyMatch = parsedCompanyId == expected
            } else {
                companyMatch = false
            }
        } else {
            companyMatch = true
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
            rssi: rssi,
            companyId: companyId,
            companyMatch: companyMatch
        )
        liveDevicesByKey[deviceKey] = liveState

        let isNewDevice = internalDevicesByKey[deviceKey] == nil
        var device = internalDevicesByKey[deviceKey] ?? DiscoveredDevice(
            id: deviceKey,
            deviceKey: deviceKey,
            uuid: deviceUuid,
            mac: mac,
            advertisedName: advertisedName,
            customName: profile.customName.isEmpty ? nil : profile.customName,
            displayName: displayName,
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
            companyMatch: companyMatch,
            manufacturerData: manufacturerData
        )

        device.mac = mac ?? device.mac
        device.advertisedName = advertisedName ?? device.advertisedName
        device.customName = profile.customName.isEmpty ? device.customName : profile.customName
        device.displayName = displayName
        device.temperatureC = temperatureC ?? device.temperatureC
        device.rssi = rssi
        device.lastSeen = now
        device.isViolation = isViolation
        device.isConnected = companyMatch && batteryVoltage != nil
        device.manufacturerDataLength = manufacturerData.count
        device.payloadLength = parsed.payload.count
        device.companyId = parsed.companyId ?? device.companyId
        device.batteryVoltage = batteryVoltage ?? device.batteryVoltage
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
            device.isConnected = (device.companyMatch == true) && device.batteryVoltage != nil && isRecent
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
            let companyMatch: Bool
            if profile.filterByCompanyIdEnabled {
                if let expected = UInt16(profile.companyIdHexString, radix: 16), let parsedCompanyId = parsed.companyId {
                    companyMatch = parsedCompanyId == expected
                } else {
                    companyMatch = false
                }
            } else {
                companyMatch = true
            }

            if profile.filterByCompanyIdEnabled && !companyMatch {
                continue
            }

            if profile.filterByLocalNameEnabled {
                let filter = profile.localNameFilter.trimmingCharacters(in: .whitespacesAndNewlines)
                if filter.isEmpty { continue }
                guard let advertisedName = device.advertisedName else { continue }
                if advertisedName.range(of: filter, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                    continue
                }
            }

            device.companyId = parsed.companyId
            device.payloadLength = parsed.payload.count
            device.mac = parsed.mac ?? device.mac
            device.temperatureC = parsed.temperatureC ?? device.temperatureC
            device.batteryVoltage = parsed.batteryVoltage ?? device.batteryVoltage
            device.companyMatch = companyMatch
            let customName = profile.customName.isEmpty ? nil : profile.customName
            device.customName = customName
            device.displayName = customName ?? device.advertisedName ?? "Unknown"
            if let temp = device.temperatureC {
                device.isViolation = ThresholdEvaluator.isViolation(temperatureC: temp, profile: profile)
            }
            updated[key] = device
        }
        internalDevicesByKey = updated
        orderedKeys = orderedKeys.filter { internalDevicesByKey[$0] != nil }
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
