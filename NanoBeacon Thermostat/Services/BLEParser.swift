import Foundation

/// Configuration for parsing temperature values from manufacturer payload data.
struct TemperatureParsingConfig: Equatable {
    var offset: Int
    var length: Int
    var slope: Double
    var offsetC: Double
    var endianness: MacEndianness
}

/// Parsed manufacturer data values for a BLE advertisement.
struct ParsedAdvertisement: Equatable {
    var companyId: UInt16?
    var payload: Data
    var mac: String?
    var temperatureC: Double?
    var batteryVoltage: Double?
}

/// Pure parsing utilities for BLE manufacturer data.
enum BLEParser {
    static func parseManufacturerData(_ data: Data, profile: DeviceProfile, macConfig: MacExtractionConfig) -> ParsedAdvertisement {
        let companyId = parseCompanyId(data)
        let payload = data.count >= 2 ? data.subdata(in: 2..<data.count) : Data()
        let tempConfig = TemperatureParsingConfig(
            offset: profile.tempDataOffset,
            length: profile.tempDataLength,
            slope: profile.slope,
            offsetC: profile.temperatureOffset,
            endianness: profile.tempEndianness
        )
        let mac = parseMac(from: payload, config: macConfig)
        let temperatureC = parseTemperature(from: payload, config: tempConfig)
        let batteryVoltage = parseBatteryVoltage(from: payload, offset: profile.vccDataOffset)
        return ParsedAdvertisement(companyId: companyId, payload: payload, mac: mac, temperatureC: temperatureC, batteryVoltage: batteryVoltage)
    }

    static func parseCompanyId(_ data: Data) -> UInt16? {
        guard data.count >= 2 else { return nil }
        return UInt16(data[0]) | (UInt16(data[1]) << 8)
    }

    static func parseTemperature(from payload: Data, config: TemperatureParsingConfig) -> Double? {
        guard config.length > 0 else { return nil }
        let start = config.offset
        let end = start + config.length
        guard start >= 0, end <= payload.count else { return nil }
        let slice = payload.subdata(in: start..<end)
        let raw = parseUInt(from: slice, endianness: config.endianness)
        return raw.map { Double($0) * config.slope + config.offsetC }
    }

    static func parseMac(from payload: Data, config: MacExtractionConfig) -> String? {
        let start = config.macOffset
        let end = start + config.macLen
        guard start >= 0, end <= payload.count else { return nil }
        var bytes = [UInt8](payload[start..<end])
        if config.macEndianness == .little {
            bytes.reverse()
        }
        guard bytes.count == 6 else { return nil }
        let hex = bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
        return MacAddress.normalize(hex)
    }

    static func parseBatteryVoltage(from payload: Data, offset: Int) -> Double? {
        guard offset >= 0, offset < payload.count else { return nil }
        let raw = payload[offset]
        return Double(raw) * 0.03125
    }

    private static func parseUInt(from data: Data, endianness: MacEndianness) -> UInt32? {
        guard !data.isEmpty else { return nil }
        var result: UInt32 = 0
        let bytes = [UInt8](data)
        if endianness == .little {
            for (index, byte) in bytes.enumerated() {
                result |= UInt32(byte) << (8 * index)
            }
        } else {
            for byte in bytes {
                result = (result << 8) | UInt32(byte)
            }
        }
        return result
    }
}
