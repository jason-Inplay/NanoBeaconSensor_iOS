import XCTest
@testable import NanoBeacon_Thermostat

final class ParsingTests: XCTestCase {
    func testTemperatureParsingDefault() {
        let payload = Data([0x00, 0x10, 0x00, 0x00])
        let config = TemperatureParsingConfig(offset: 1, length: 3, slope: 0.0078125, offsetC: 2.0, endianness: .little)
        let temp = BLEParser.parseTemperature(from: payload, config: config)
        // raw = 0x000010 = 16 -> 16 * 0.0078125 + 2.0 = 2.125
        XCTAssertEqual(temp, 2.125, accuracy: 0.0001)
    }

    func testBatteryParsing() {
        let payload = Data([0x58])
        let voltage = BLEParser.parseBatteryVoltage(from: payload, scale: 0.03125)
        XCTAssertEqual(voltage, 0x58 * 0.03125, accuracy: 0.0001)
    }

    func testCompanyIdInputParsingSupportsHexAndDecimal() {
        XCTAssertEqual(AppSettings.parseCompanyIdInput("0x0505"), 0x0505)
        XCTAssertEqual(AppSettings.parseCompanyIdInput("0505"), 0x0505)
        XCTAssertEqual(AppSettings.parseCompanyIdInput("1285"), 1285)
        XCTAssertNil(AppSettings.parseCompanyIdInput("GARBAGE"))
    }

    func testMacParsingBigEndian() {
        let payload = Data([0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF])
        let config = MacExtractionConfig(macOffset: 0, macLen: 6, macEndianness: .big)
        let mac = BLEParser.parseMac(from: payload, config: config)
        XCTAssertEqual(mac, "AA:BB:CC:DD:EE:FF")
    }

    func testMacParsingLittleEndian() {
        let payload = Data([0x01, 0x02, 0x03, 0x04, 0x05, 0x06])
        let config = MacExtractionConfig(macOffset: 0, macLen: 6, macEndianness: .little)
        let mac = BLEParser.parseMac(from: payload, config: config)
        XCTAssertEqual(mac, "06:05:04:03:02:01")
    }

    func testMacNormalizationAcceptsCommonFormats() {
        XCTAssertEqual(MacAddress.normalize("A1B2C3D4E5F6"), "A1:B2:C3:D4:E5:F6")
        XCTAssertEqual(MacAddress.normalize("a1:b2:c3:d4:e5:f6"), "A1:B2:C3:D4:E5:F6")
        XCTAssertEqual(MacAddress.normalize("a1-b2-c3-d4-e5-f6"), "A1:B2:C3:D4:E5:F6")
    }

    func testMacValidationRejectsInvalid() {
        XCTAssertFalse(MacAddress.isValid("A1:B2:C3:D4:E5"))
        XCTAssertFalse(MacAddress.isValid("ZZ:ZZ:ZZ:ZZ:ZZ:ZZ"))
        XCTAssertFalse(MacAddress.isValid(""))
        XCTAssertEqual(MacAddress.validationError(for: "A1:B2:C3:D4:E5"), "Invalid MAC. Use format AA:BB:CC:DD:EE:FF")
    }

    func testCfgParserComputesOffsetsFromTokenOrder() throws {
        let cfg = """
        {
          "tempUnit": 0.01,
          "vccUnit": 0.03125,
          "payload": [
            { "len": 8, "type": 9, "data": "<STRADDR 2byte 0 0>" },
            { "len": 10, "type": 255, "data": "<PAD 1byte 0 0><TEMP 2byte 0 0><UNK 3byte 0 0><VCC 1byte 0 0><GPIO 1byte 0 0>" }
          ]
        }
        """

        let parsed = try BLEParser.parseIN120Config(cfg)
        XCTAssertEqual(parsed.localNameSource, .bdaddr)
        XCTAssertEqual(parsed.temperatureSpec, FieldParseSpec(offset: 1, length: 2))
        XCTAssertEqual(parsed.vccSpec, FieldParseSpec(offset: 6, length: 1))
        XCTAssertEqual(parsed.gpioSpec, FieldParseSpec(offset: 7, length: 1))
        XCTAssertEqual(parsed.tempUnitScale, 0.01, accuracy: 0.00001)
        XCTAssertEqual(parsed.vccUnitScale, 0.03125, accuracy: 0.00001)
    }

    func testCfgParserHandlesMissingTempAndGPIO() throws {
        let cfg = """
        {
          "payload": [
            { "len": 6, "type": 9, "data": "NAME" },
            { "len": 4, "type": 255, "data": "<VCC 1byte 0 0><UNKNOWN>" }
          ]
        }
        """

        let parsed = try BLEParser.parseIN120Config(cfg)
        XCTAssertNil(parsed.temperatureSpec)
        XCTAssertNotNil(parsed.vccSpec)
        XCTAssertNil(parsed.gpioSpec)
    }

    func testManufacturerParsingWithoutTempDefinitionReturnsNilTemperature() {
        var profile = DeviceProfile.default(id: "X", localName: "X")
        profile.tempDataOffset = 0
        profile.tempDataLength = 0

        let manufacturerData = Data([0x05, 0x05, 0x10, 0x27, 0x58, 0x01])
        let parsed = BLEParser.parseManufacturerData(manufacturerData, profile: profile, macConfig: .default)
        XCTAssertNil(parsed.temperatureC)
    }

    func testVccScalingUsesProfileUnitWhenProvided() {
        var profile = DeviceProfile.default(id: "X", localName: "X")
        profile.vccDataOffset = 0
        profile.vccDataLength = 1
        profile.vccScale = 0.1

        let manufacturerData = Data([0x05, 0x05, 0x2A])
        let parsed = BLEParser.parseManufacturerData(manufacturerData, profile: profile, macConfig: .default)
        XCTAssertEqual(parsed.batteryVoltage, 4.2, accuracy: 0.0001)
    }

    func testOffsetsAreRelativeToManufacturerCompanyIdPrefix() {
        var profile = DeviceProfile.default(id: "X", localName: "X")
        profile.tempDataOffset = 0
        profile.tempDataLength = 2
        profile.slope = 1.0
        profile.temperatureOffset = 0.0
        profile.tempEndianness = .little

        // First 2 bytes are Company ID, then user payload bytes 0x34 0x12 => raw temp 0x1234
        let manufacturerData = Data([0x05, 0x05, 0x34, 0x12])
        let parsed = BLEParser.parseManufacturerData(manufacturerData, profile: profile, macConfig: .default)
        XCTAssertEqual(parsed.temperatureC, 4660, accuracy: 0.0001)
    }

    @MainActor
    func testSavedSensorPersistsAcrossStoreReload() {
        let suite = "SavedSensorStoreTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)

        let sensor = SavedSensor(
            id: "0505|ADS024|A1B2",
            expectedLocalName: "ADS024",
            displayName: "Warehouse ADS024",
            configFileName: "ads024.cfg",
            expectedBdAddress: "BD:E7:BA:52:00:B1",
            isBDProvisioned: true,
            bdMatchEndianness: .reversed,
            tempOffset: nil,
            tempLen: nil,
            vccOffset: 0,
            vccLen: 1,
            gpioOffset: 1,
            gpioLen: 1,
            createdAt: Date()
        )

        let first = AddedSensorsStore(defaults: defaults)
        first.addOrUpdate(sensor)

        let second = AddedSensorsStore(defaults: defaults)
        XCTAssertEqual(second.sensors.count, 1)
        XCTAssertEqual(second.sensors.first?.id, sensor.id)
        XCTAssertEqual(second.sensors.first?.expectedLocalName, "ADS024")
        XCTAssertEqual(second.sensors.first?.configFileName, "ads024.cfg")
        XCTAssertEqual(second.sensors.first?.expectedBdAddress, "BD:E7:BA:52:00:B1")
        XCTAssertEqual(second.sensors.first?.bdMatchEndianness, .reversed)
    }

    func testBdQrNormalizationFormats() {
        XCTAssertEqual(BDAddressNormalizer.normalize("BDE7BA5200B1"), "BD:E7:BA:52:00:B1")
        XCTAssertEqual(BDAddressNormalizer.normalize("BD:E7:BA:52:00:B1"), "BD:E7:BA:52:00:B1")
        XCTAssertEqual(BDAddressNormalizer.normalize("aa-bb-cc-dd-ee-ff"), "AA:BB:CC:DD:EE:FF")
        XCTAssertEqual(BDAddressNormalizer.normalize("bd=BDE7BA5200B1"), "BD:E7:BA:52:00:B1")
        XCTAssertEqual(BDAddressNormalizer.normalize("BDADDR:BDE7BA5200B1"), "BD:E7:BA:52:00:B1")
        XCTAssertNil(BDAddressNormalizer.normalize("INVALID"))
    }

    func testEmbeddedBdExtractionFromManufacturerDataAndEndianCandidates() {
        let data = Data([0x05, 0x05, 0xBD, 0xE7, 0xBA, 0x52, 0x00, 0xB1, 0x99])
        let extracted = BLEParser.extractEmbeddedBdAddressCandidates(from: data, offsetFromCompanyId: 0, length: 6)
        XCTAssertEqual(extracted?.normal, "BD:E7:BA:52:00:B1")
        XCTAssertEqual(extracted?.reversed, "B1:00:52:BA:E7:BD")
        XCTAssertNil(BLEParser.extractEmbeddedBdAddressCandidates(from: data, offsetFromCompanyId: 10, length: 6))
    }

    func testBdEndianMatchingLogic() {
        let qr = "B1:00:52:BA:E7:BD"
        let data = Data([0x05, 0x05, 0xBD, 0xE7, 0xBA, 0x52, 0x00, 0xB1])
        let extracted = BLEParser.extractEmbeddedBdAddressCandidates(from: data, offsetFromCompanyId: 0, length: 6)
        XCTAssertTrue(qr == extracted?.normal || qr == extracted?.reversed)
    }

    func testCfgParserDetectsLocalNameTypes() throws {
        let strAddrCfg = """
        { "payload": [ { "len": 6, "data": "<STRADDR 2byte 0 0>" }, { "len": 1, "data": "<VCC 1byte 0 0>" } ] }
        """
        let custCfg = """
        { "payload": [ { "len": 4, "data": "<CustID 4byte 0 0>" }, { "len": 1, "data": "<VCC 1byte 0 0>" } ] }
        """
        let utfCfg = """
        { "payload": [ { "len": 4, "data": "NODE" }, { "len": 1, "data": "<VCC 1byte 0 0>" } ] }
        """

        XCTAssertEqual(try BLEParser.parseIN120Config(strAddrCfg).localNameSource, .bdaddr)
        XCTAssertEqual(try BLEParser.parseIN120Config(custCfg).localNameSource, .custID)
        let utfParsed = try BLEParser.parseIN120Config(utfCfg)
        XCTAssertEqual(utfParsed.localNameSource, .utf8)
        XCTAssertEqual(utfParsed.expectedLocalNameValue, "NODE")
    }

    func testCfgParserDecodesUtf8NumericTemplateToCharacters() throws {
        let utfNumericCfg = """
        { "payload": [ { "len": 4, "data": "4E4F4445" }, { "len": 1, "data": "<VCC 1byte 0 0>" } ] }
        """

        let parsed = try BLEParser.parseIN120Config(utfNumericCfg)
        XCTAssertEqual(parsed.localNameSource, .utf8)
        XCTAssertEqual(parsed.expectedLocalNameValue, "NODE")
    }

    @MainActor
    func testAssignViewModelZeroMatchesWhenIdentityOrCompanyDoNotMatch() {
        let parsed = IN120CfgParseResult(
            localNameSource: .utf8,
            localNameFieldLength: 4,
            localNameTemplate: "NODE",
            expectedLocalNameValue: "NODE",
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 6,
            temperatureSpec: FieldParseSpec(offset: 4, length: 2),
            vccSpec: nil,
            gpioSpec: nil,
            advProfiles: []
        )
        let now = Date()
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)

        let wrongCompanyData = Data([0x34, 0x12, 0x4E, 0x4F, 0x44, 0x45, 0x10, 0x00])
        let staleData = Data([0x05, 0x05, 0x4E, 0x4F, 0x44, 0x45, 0x10, 0x00])
        let devices = [
            makeDevice(key: "A", localName: "NODE", manufacturerData: wrongCompanyData, rssi: -50, now: now),
            makeDevice(key: "B", localName: "NODE", manufacturerData: staleData, rssi: -45, now: now.addingTimeInterval(-30))
        ]

        vm.updateDevices(devices, now: now)
        XCTAssertTrue(vm.candidates.isEmpty)
        XCTAssertNil(vm.selectedDeviceKey)
    }

    @MainActor
    func testAssignViewModelAutoSelectsWhenExactlyOneMatch() {
        let parsed = IN120CfgParseResult(
            localNameSource: .utf8,
            localNameFieldLength: 4,
            localNameTemplate: "NODE",
            expectedLocalNameValue: "NODE",
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 6,
            temperatureSpec: FieldParseSpec(offset: 4, length: 2),
            vccSpec: nil,
            gpioSpec: nil,
            advProfiles: []
        )
        let now = Date()
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)

        let goodData = Data([0x05, 0x05, 0x4E, 0x4F, 0x44, 0x45, 0x10, 0x00])
        let devices = [makeDevice(key: "A", localName: "NODE", manufacturerData: goodData, rssi: -40, now: now)]
        vm.updateDevices(devices, now: now)

        XCTAssertEqual(vm.candidates.count, 1)
        XCTAssertEqual(vm.selectedDeviceKey, "A")
        XCTAssertEqual(vm.searchText, "NODE")
    }

    @MainActor
    func testAssignViewModelUsesImportedCfgCompanyIdInsteadOfGlobalFallback() {
        let parsed = IN120CfgParseResult(
            localNameSource: .custID,
            localNameFieldLength: 4,
            localNameTemplate: "<CustID 4byte 0 0>",
            expectedLocalNameValue: nil,
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 8,
            temperatureSpec: FieldParseSpec(offset: 6, length: 2),
            vccSpec: FieldParseSpec(offset: 4, length: 2),
            gpioSpec: nil,
            advProfiles: [
                AdvProfile(
                    advSetId: 0,
                    companyId: 0x0263, // from "6302" prefix in cfg
                    remainingPrefix: [0x03],
                    fields: [
                        FieldSpec(name: "CustID", size: 4, offset: 0),
                        FieldSpec(name: "VCC", size: 2, offset: 4),
                        FieldSpec(name: "TEMP", size: 2, offset: 6)
                    ],
                    expectedMinLen: 8
                )
            ]
        )
        let now = Date()
        // Global expected company id is intentionally mismatched (0x0505).
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)

        // Packet company id = 0x0263, payload starts with 0x03, then CustID bytes 01 02 03 04.
        let manufacturerData = Data([0x63, 0x02, 0x03, 0x01, 0x02, 0x03, 0x04, 0x10, 0x00, 0x20, 0x00])
        vm.setSearchText("CUST-01020304")
        vm.updateDevices([makeDevice(key: "A", localName: "X", manufacturerData: manufacturerData, rssi: -40, now: now)], now: now)

        XCTAssertEqual(vm.candidates.map(\.id), ["A"])
        XCTAssertEqual(vm.selectedDeviceKey, "A")
    }

    @MainActor
    func testAssignViewModelMultipleMatchesNoAutoSelectAndInplayOnly() {
        let parsed = IN120CfgParseResult(
            localNameSource: .utf8,
            localNameFieldLength: 4,
            localNameTemplate: "NODE",
            expectedLocalNameValue: "NODE",
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 6,
            temperatureSpec: FieldParseSpec(offset: 4, length: 2),
            vccSpec: nil,
            gpioSpec: nil,
            advProfiles: []
        )
        let now = Date()
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)

        let goodA = Data([0x05, 0x05, 0x4E, 0x4F, 0x44, 0x45, 0x11, 0x00])
        let goodB = Data([0x05, 0x05, 0x4E, 0x4F, 0x44, 0x45, 0x12, 0x00])
        let wrongCompany = Data([0x34, 0x12, 0x4E, 0x4F, 0x44, 0x45, 0x13, 0x00])
        let devices = [
            makeDevice(key: "A", localName: "NODE", manufacturerData: goodA, rssi: -48, now: now),
            makeDevice(key: "B", localName: "NODE", manufacturerData: goodB, rssi: -52, now: now.addingTimeInterval(-2)),
            makeDevice(key: "C", localName: "NODE", manufacturerData: wrongCompany, rssi: -30, now: now)
        ]

        vm.updateDevices(devices, now: now)
        XCTAssertEqual(vm.candidates.map { $0.id }, ["A", "B"])
        XCTAssertNil(vm.selectedDeviceKey)
    }

    @MainActor
    func testAssignViewModelBdAddressCaseFiltersByDerivedIdentity() {
        let parsed = IN120CfgParseResult(
            localNameSource: .bdaddr,
            localNameFieldLength: 2,
            localNameTemplate: "<STRADDR 2byte 0 0>",
            expectedLocalNameValue: nil,
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 4,
            temperatureSpec: nil,
            vccSpec: nil,
            gpioSpec: nil,
            advProfiles: []
        )
        let now = Date()
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)
        vm.setSearchText("A1B2")

        let good = Data([0x05, 0x05, 0xA1, 0xB2, 0x00, 0x00])
        let bad = Data([0x05, 0x05, 0xAA, 0xBB, 0x00, 0x00])
        vm.updateDevices([
            makeDevice(key: "A", localName: "X", manufacturerData: good, rssi: -40, now: now),
            makeDevice(key: "B", localName: "Y", manufacturerData: bad, rssi: -42, now: now)
        ], now: now)

        XCTAssertEqual(vm.candidates.map(\.id), ["A"])
        XCTAssertEqual(vm.selectedDeviceKey, "A")
    }

    @MainActor
    func testAssignViewModelCustIDCaseFiltersByDerivedIdentity() {
        let parsed = IN120CfgParseResult(
            localNameSource: .custID,
            localNameFieldLength: 4,
            localNameTemplate: "<CustID 4byte 0 0>",
            expectedLocalNameValue: nil,
            tempUnitScale: nil,
            vccUnitScale: nil,
            userDataFieldLength: 4,
            temperatureSpec: nil,
            vccSpec: nil,
            gpioSpec: nil,
            advProfiles: []
        )
        let now = Date()
        let vm = ConfigAssignViewModel(parsed: parsed, expectedCompanyId: 0x0505, recentWindowSeconds: 10)
        vm.setSearchText("CUST-01020304")

        let good = Data([0x05, 0x05, 0x01, 0x02, 0x03, 0x04])
        let bad = Data([0x05, 0x05, 0x11, 0x22, 0x33, 0x44])
        vm.updateDevices([
            makeDevice(key: "A", localName: "X", manufacturerData: good, rssi: -40, now: now),
            makeDevice(key: "B", localName: "Y", manufacturerData: bad, rssi: -42, now: now)
        ], now: now)

        XCTAssertEqual(vm.candidates.map(\.id), ["A"])
        XCTAssertEqual(vm.selectedDeviceKey, "A")
    }

    private func makeDevice(key: String, localName: String, manufacturerData: Data?, rssi: Int, now: Date) -> DiscoveredDevice {
        DiscoveredDevice(
            id: key,
            deviceKey: key,
            uuid: key,
            mac: nil,
            advertisedLocalName: localName,
            advertisedName: localName,
            customName: nil,
            displayName: localName,
            companyIds: [],
            rawAdvHex: nil,
            manufacturerSummary: nil,
            temperatureC: nil,
            rssi: rssi,
            firstSeenAt: now,
            lastSeen: now,
            isViolation: false,
            isConnected: true,
            manufacturerDataLength: manufacturerData?.count,
            payloadLength: nil,
            companyId: nil,
            batteryVoltage: nil,
            gpioStateHigh: nil,
            gpioLastUpdated: nil,
            companyMatch: true,
            manufacturerData: manufacturerData
        )
    }

    func testCfgParserParsesDesktopFixturesWhenAvailable() throws {
        let paths = [
            "/Users/jasonwu/Desktop/test.cfg",
            "/Users/jasonwu/Desktop/Jinchun_beacon_config_v4.0.cfg",
            "/Users/jasonwu/Desktop/Wenzheng_IN102A0-0213.cfg"
        ]
        var parsedCount = 0
        for path in paths {
            guard FileManager.default.fileExists(atPath: path) else { continue }
            let text = try String(contentsOfFile: path, encoding: .utf8)
            let parsed = try BLEParser.parseIN120Config(text)
            XCTAssertFalse(parsed.advProfiles.isEmpty, "Expected adv profiles for \(path)")
            XCTAssertTrue(parsed.advProfiles.allSatisfy { !$0.fields.isEmpty }, "Expected fields in all adv profiles for \(path)")
            XCTAssertTrue(parsed.advProfiles.allSatisfy { $0.companyId != 0 }, "Expected company id from payload prefix in \(path)")
            parsedCount += 1
        }
        if parsedCount == 0 {
            throw XCTSkip("Desktop cfg fixtures are not present in this test environment.")
        }
    }

    func testAdvProfileMatchTieBreakPrefersLongerPrefixThenClosestLength() {
        let profiles = [
            AdvProfile(advSetId: 0, companyId: 0x0505, remainingPrefix: [0x01], fields: [], expectedMinLen: 10),
            AdvProfile(advSetId: 1, companyId: 0x0505, remainingPrefix: [0x01, 0x02], fields: [], expectedMinLen: 8),
            AdvProfile(advSetId: 2, companyId: 0x0505, remainingPrefix: [0x01, 0x02], fields: [], expectedMinLen: 7)
        ]
        let payload = Data([0x01, 0x02, 0xAA, 0xBB, 0xCC, 0xDD, 0xEE])
        let matched = BLEParser.matchAdvProfile(payloadAfterCompanyId: payload, companyId: 0x0505, profiles: profiles)
        XCTAssertEqual(matched?.advSetId, 2)
    }

    func testCompanyFilterParserInputs() {
        XCTAssertEqual(DeviceListViewModel.parseCompanyFilterInput("0505"), 0x0505)
        XCTAssertEqual(DeviceListViewModel.parseCompanyFilterInput("0x0505"), 0x0505)
        XCTAssertEqual(DeviceListViewModel.parseCompanyFilterInput("0X0505"), 0x0505)
        XCTAssertEqual(DeviceListViewModel.parseCompanyFilterInput("1285"), 1285)
        XCTAssertNil(DeviceListViewModel.parseCompanyFilterInput("XYZ"))
    }

    func testFilterPredicateSearchLocalCompanyAndInvalidCompany() {
        let sensor = DiscoveredDevice(
            id: "K",
            deviceKey: "K",
            uuid: "K",
            mac: nil,
            advertisedLocalName: "ADS024-ROOM",
            advertisedName: "ADS024-ROOM",
            customName: nil,
            displayName: "Warehouse ADS024",
            companyIds: [0x0505],
            rawAdvHex: nil,
            manufacturerSummary: nil,
            temperatureC: nil,
            rssi: -60,
            firstSeenAt: Date(),
            lastSeen: Date(),
            isViolation: false,
            isConnected: true,
            manufacturerDataLength: nil,
            payloadLength: nil,
            companyId: 0x0505,
            batteryVoltage: nil,
            gpioStateHigh: nil,
            gpioLastUpdated: nil,
            companyMatch: true,
            manufacturerData: nil
        )

        XCTAssertTrue(DeviceListViewModel.matchesFilters(sensor, SensorFilterState()))
        XCTAssertTrue(DeviceListViewModel.matchesFilters(sensor, SensorFilterState(searchText: "warehouse", localNameFilterEnabled: false, localNameContains: "", companyFilterEnabled: false, companyInput: "")))
        XCTAssertTrue(DeviceListViewModel.matchesFilters(sensor, SensorFilterState(searchText: "", localNameFilterEnabled: true, localNameContains: "ROOM", companyFilterEnabled: false, companyInput: "")))
        XCTAssertTrue(DeviceListViewModel.matchesFilters(sensor, SensorFilterState(searchText: "", localNameFilterEnabled: false, localNameContains: "", companyFilterEnabled: true, companyInput: "0x0505")))
        XCTAssertFalse(DeviceListViewModel.matchesFilters(sensor, SensorFilterState(searchText: "", localNameFilterEnabled: false, localNameContains: "", companyFilterEnabled: true, companyInput: "bad")))
    }

    @MainActor
    func testDeviceProfileStoreMigrationUsesLegacyDefaults() {
        let defaults = UserDefaults(suiteName: "ProfileStoreTests")!
        defaults.removePersistentDomain(forName: "ProfileStoreTests")
        let legacy = LegacyAppSettingsSnapshot(
            companyIdHexString: "0505",
            enableCompanyIdFilter: true,
            enableLocalNameFilter: false,
            localNameFilterText: "",
            tempDataOffset: 1,
            tempDataLen: 2,
            tempSlope: 0.0078125,
            tempOffset: 0.0,
            tempEndianness: .little,
            tempUnit: .c,
            customNamesByLocalName: ["IN06T": "Living Room"]
        )
        let store = DeviceProfileStore(defaults: defaults, legacyDefaults: legacy)
        let profile = store.profile(for: "IN06T", localName: "IN06T", mac: nil)
        XCTAssertEqual(profile.tempDataOffset, 1)
        XCTAssertEqual(profile.tempDataLength, 2)
        XCTAssertEqual(profile.slope, 0.0078125, accuracy: 0.0001)
        XCTAssertEqual(profile.unit, .c)
        XCTAssertEqual(profile.customName, "Living Room")
    }
}
