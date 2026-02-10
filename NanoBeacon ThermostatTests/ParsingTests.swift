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
        let voltage = BLEParser.parseBatteryVoltage(from: payload)
        XCTAssertEqual(voltage, 0x58 * 0.03125, accuracy: 0.0001)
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
        XCTAssertEqual(profile.companyIdHexString, "0505")
        XCTAssertEqual(profile.tempDataOffset, 1)
        XCTAssertEqual(profile.tempDataLength, 2)
        XCTAssertEqual(profile.slope, 0.0078125, accuracy: 0.0001)
        XCTAssertEqual(profile.unit, .c)
        XCTAssertEqual(profile.customName, "Living Room")
    }
}
