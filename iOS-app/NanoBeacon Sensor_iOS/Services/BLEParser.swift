import Foundation

/// Configuration for parsing temperature values from manufacturer payload data.
struct TemperatureParsingConfig: Equatable {
    var offset: Int
    var length: Int
    var slope: Double
    var offsetC: Double
    var endianness: MacEndianness
}

struct FieldParseSpec: Equatable {
    var offset: Int
    var length: Int
}

struct FieldSpec: Equatable {
    var name: String
    var size: Int
    var offset: Int
}

struct AdvProfile: Equatable {
    var advSetId: Int
    var companyId: UInt16
    var remainingPrefix: [UInt8]
    var fields: [FieldSpec]
    var expectedMinLen: Int?
}

struct ImportedCfgSpec: Equatable {
    var localNameSource: LocalNameSource
    var localNameFieldLength: Int
    var localNameTemplate: String
    var expectedLocalNameValue: String?
    var tempUnitScale: Double?
    var vccUnitScale: Double?
    var userDataFieldLength: Int
    var temperatureSpec: FieldParseSpec?
    var vccSpec: FieldParseSpec?
    var gpioSpec: FieldParseSpec?
    var advProfiles: [AdvProfile]
}

enum IN120CfgParseError: Error, Equatable {
    case payloadSectionMissing
    case payloadEntriesMissing
}

typealias IN120CfgParseResult = ImportedCfgSpec

enum BDEndianness: String, Codable {
    case normal
    case reversed
}

/// Parsed manufacturer data values for a BLE advertisement.
struct ParsedAdvertisement: Equatable {
    var companyId: UInt16?
    var payload: Data
    var mac: String?
    var derivedLocalName: String?
    var temperatureC: Double?
    var batteryVoltage: Double?
    var gpioStateHigh: Bool?
}

/// Pure parsing utilities for BLE manufacturer data.
enum BLEParser {
    static func parseManufacturerData(_ data: Data, profile: DeviceProfile, macConfig: MacExtractionConfig) -> ParsedAdvertisement {
        // Manufacturer data format: first 2 bytes are company ID (configured globally in settings),
        // and user payload parsing starts immediately after those two bytes.
        let companyId = parseCompanyId(data)
        let payload = data.count >= 2 ? data.subdata(in: 2..<data.count) : Data()
        let importPrefix = parseHexBytes(profile.importRemainingPrefixHex ?? "")
        let parsePayload: Data
        if !importPrefix.isEmpty {
            if payload.starts(with: importPrefix) {
                parsePayload = Data(payload.dropFirst(importPrefix.count))
            } else {
                // Imported profile expects a specific adv-set payload prefix. If the prefix does not match,
                // treat this packet as non-matching for field parsing rather than guessing offsets.
                parsePayload = Data()
            }
        } else {
            parsePayload = payload
        }
        let tempConfig = TemperatureParsingConfig(
            offset: profile.tempDataOffset,
            length: profile.tempDataLength,
            slope: profile.slope,
            offsetC: profile.temperatureOffset,
            endianness: profile.tempEndianness
        )
        let mac = parseMac(from: parsePayload, config: macConfig)
        let derivedLocalName = parseDerivedLocalName(from: parsePayload, profile: profile)
        let temperatureC: Double?
        if profile.tempDataLength > 0,
           profile.tempDataOffset >= 0,
           parsePayload.count >= profile.tempDataOffset + profile.tempDataLength {
            temperatureC = parseTemperature(from: parsePayload, config: tempConfig)
        } else {
            temperatureC = nil
        }
        let batteryVoltage = parseBatteryVoltage(
            from: parsePayload,
            offset: profile.vccDataOffset,
            length: profile.vccDataLength,
            endianness: profile.tempEndianness,
            scale: profile.vccScale ?? 0.03125
        )
        let gpioStateHigh = parseGPIOState(from: parsePayload, offset: profile.gpioDataOffset, length: profile.gpioDataLength, endianness: profile.tempEndianness)
        return ParsedAdvertisement(
            companyId: companyId,
            payload: payload,
            mac: mac,
            derivedLocalName: derivedLocalName,
            temperatureC: temperatureC,
            batteryVoltage: batteryVoltage,
            gpioStateHigh: gpioStateHigh
        )
    }

    static func parseCompanyId(_ data: Data) -> UInt16? {
        guard data.count >= 2 else { return nil }
        return UInt16(data[0]) | (UInt16(data[1]) << 8)
    }

    static func formatMac(_ bytes: [UInt8], reversed: Bool) -> String {
        let ordered = reversed ? Array(bytes.reversed()) : bytes
        return ordered.map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    static func normalizedMacString(_ raw: String) -> String? {
        let normalized = raw.uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        guard normalized.count == 12 else { return nil }
        var bytes: [UInt8] = []
        var index = normalized.startIndex
        for _ in 0..<6 {
            let next = normalized.index(index, offsetBy: 2)
            guard let value = UInt8(normalized[index..<next], radix: 16) else { return nil }
            bytes.append(value)
            index = next
        }
        return formatMac(bytes, reversed: false)
    }

    static func extractEmbeddedBdAddressCandidates(from manufacturerData: Data, offsetFromCompanyId: Int?, length: Int) -> (normal: String, reversed: String)? {
        guard let offsetFromCompanyId, offsetFromCompanyId >= 0 else { return nil }
        guard length > 0 else { return nil }
        let start = 2 + offsetFromCompanyId
        let end = start + length
        guard start >= 0, end <= manufacturerData.count else { return nil }
        let bytes = Array(manufacturerData[start..<end])
        return (formatMac(bytes, reversed: false), formatMac(bytes, reversed: true))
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

    static func parseBatteryVoltage(from payload: Data, offset: Int, length: Int = 1, endianness: MacEndianness = .little, scale: Double = 0.03125) -> Double? {
        guard let raw = parseUnsignedField(from: payload, offset: offset, length: length, endianness: endianness) else { return nil }
        return Double(raw) * scale
    }

    static func parseGPIOState(from payload: Data, offset: Int, length: Int, endianness: MacEndianness = .little) -> Bool? {
        guard let raw = parseUnsignedField(from: payload, offset: offset, length: length, endianness: endianness) else { return nil }
        return (raw & 0x01) == 0x01
    }

    static func parseDerivedLocalName(from payload: Data, profile: DeviceProfile) -> String? {
        let length = profile.localNameDataLength
        guard length > 0, payload.count >= length else { return nil }
        let localData = payload.subdata(in: 0..<length)

        switch profile.localNameSource {
        case .utf8:
            guard let decoded = String(data: localData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)),
                !decoded.isEmpty else { return nil }
            return decoded
        case .bdaddr:
            let bytes = [UInt8](localData)
            return bytes.map { String(format: "%02X", $0) }.joined()
        case .custID:
            let bytes = [UInt8](localData.prefix(4))
            guard !bytes.isEmpty else { return nil }
            var value: UInt32 = 0
            for byte in bytes {
                value = (value << 8) | UInt32(byte)
            }
            return String(format: "CUST-%08X", value)
        }
    }

    static func parseIN120Config(_ text: String) throws -> IN120CfgParseResult {
        if let data = text.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let root = object as? [String: Any] {
            if let parsed = parseAdvSetJSON(root: root) {
                return parsed
            }
        }
        return try parseLegacyPayloadFormat(text)
    }

    static func matchAdvProfile(payloadAfterCompanyId: Data, companyId: UInt16, profiles: [AdvProfile]) -> AdvProfile? {
        // Ambiguity note:
        // Different adv-set definitions can overlap. We resolve ties deterministically:
        // 1) longer prefix, 2) closest expected payload length, 3) lowest non-zero advSetId,
        // with advSetId 0 treated as fallback.
        let matches = profiles.filter { profile in
            profile.companyId == companyId && payloadAfterCompanyId.starts(with: profile.remainingPrefix)
        }
        guard !matches.isEmpty else { return nil }
        return matches.sorted { lhs, rhs in
            if lhs.remainingPrefix.count != rhs.remainingPrefix.count {
                return lhs.remainingPrefix.count > rhs.remainingPrefix.count
            }
            let lhsDelta = expectedLengthDelta(profile: lhs, payloadLength: payloadAfterCompanyId.count)
            let rhsDelta = expectedLengthDelta(profile: rhs, payloadLength: payloadAfterCompanyId.count)
            if lhsDelta != rhsDelta {
                return lhsDelta < rhsDelta
            }
            if lhs.advSetId == 0 && rhs.advSetId != 0 {
                return false
            }
            if rhs.advSetId == 0 && lhs.advSetId != 0 {
                return true
            }
            return lhs.advSetId < rhs.advSetId
        }.first
    }

    private static func expectedLengthDelta(profile: AdvProfile, payloadLength: Int) -> Int {
        guard let expected = profile.expectedMinLen else { return Int.max / 2 }
        return abs(payloadLength - expected)
    }

    private static func parseAdvSetJSON(root: [String: Any]) -> IN120CfgParseResult? {
        guard let advSets = root["advSet"] as? [[String: Any]], !advSets.isEmpty else {
            return nil
        }

        let tempUnitScale = parsePositiveNumber(root["tempUnit"])
        let vccUnitScale = parsePositiveNumber(root["vccUnit"])
        var localNameSource: LocalNameSource = .utf8
        var localNameFieldLength = 0
        var localNameTemplate = ""
        var expectedLocalNameValue: String?

        var advProfiles: [AdvProfile] = []

        for advSet in advSets {
            let advSetId = advSet["id"] as? Int ?? 0
            guard let payloads = advSet["payload"] as? [[String: Any]] else { continue }

            if localNameFieldLength == 0,
               let localNameEntry = payloads.first(where: { ($0["type"] as? Int) == 9 || ($0["type"] as? Int) == 8 }),
               let dataString = localNameEntry["data"] as? String {
                localNameFieldLength = localNameEntry["len"] as? Int ?? 0
                localNameTemplate = dataString
                let normalized = dataString.uppercased()
                if normalized.contains("<STRADDR") {
                    localNameSource = .bdaddr
                } else if normalized.contains("<CUSTID") {
                    localNameSource = .custID
                } else {
                    localNameSource = .utf8
                    expectedLocalNameValue = extractUtf8LocalNameTemplate(dataString)
                }
            }

            for manufacturer in payloads where (manufacturer["type"] as? Int) == 255 {
                guard let dataString = manufacturer["data"] as? String else { continue }
                let payloadLen = manufacturer["len"] as? Int
                guard let (prefix, fields) = parseAdvManufacturerDefinition(dataString), prefix.count >= 2 else {
                    continue
                }
                let companyId = UInt16(prefix[0]) | (UInt16(prefix[1]) << 8)
                let remainingPrefix = Array(prefix.dropFirst(2))
                let profile = AdvProfile(
                    advSetId: advSetId,
                    companyId: companyId,
                    remainingPrefix: remainingPrefix,
                    fields: fields,
                    expectedMinLen: payloadLen
                )
                advProfiles.append(profile)
            }
        }

        if localNameFieldLength == 0, let fallback = advProfiles.first {
            if fallback.fields.contains(where: { $0.name.caseInsensitiveCompare("STRADDR") == .orderedSame }) {
                localNameSource = .bdaddr
                localNameFieldLength = 2
                localNameTemplate = "<STRADDR 2byte 0 0>"
            } else if fallback.fields.contains(where: { $0.name.caseInsensitiveCompare("CUSTID") == .orderedSame }) {
                localNameSource = .custID
                localNameFieldLength = 4
                localNameTemplate = "<CustID 4byte 0 0>"
            }
        }

        guard !advProfiles.isEmpty else { return nil }
        let primary = advProfiles.sorted { lhs, rhs in
            if lhs.advSetId == 0 && rhs.advSetId != 0 { return true }
            if rhs.advSetId == 0 && lhs.advSetId != 0 { return false }
            return lhs.advSetId < rhs.advSetId
        }.first!

        let temperatureField = primary.fields.first(where: { $0.name.caseInsensitiveCompare("TEMP") == .orderedSame })
        let vccField = primary.fields.first(where: { $0.name.caseInsensitiveCompare("VCC") == .orderedSame })
        let gpioField = primary.fields.first(where: { $0.name.caseInsensitiveCompare("GPIO") == .orderedSame })

        return IN120CfgParseResult(
            localNameSource: localNameSource,
            localNameFieldLength: localNameFieldLength,
            localNameTemplate: localNameTemplate,
            expectedLocalNameValue: expectedLocalNameValue,
            tempUnitScale: tempUnitScale,
            vccUnitScale: vccUnitScale,
            userDataFieldLength: primary.expectedMinLen ?? 0,
            temperatureSpec: temperatureField.map { FieldParseSpec(offset: $0.offset, length: $0.size) },
            vccSpec: vccField.map { FieldParseSpec(offset: $0.offset, length: $0.size) },
            gpioSpec: gpioField.map { FieldParseSpec(offset: $0.offset, length: $0.size) },
            advProfiles: advProfiles
        )
    }

    private static func parseLegacyPayloadFormat(_ text: String) throws -> IN120CfgParseResult {
        guard let payloadSection = firstMatch(in: text, pattern: "\"payload\"\\s*:\\s*\\[(.*?)\\]", dotMatchesLineSeparators: true, captureGroup: 1) else {
            throw IN120CfgParseError.payloadSectionMissing
        }
        let entryPattern = "\\{[^{}]*\\}"
        let entryBlocks = matches(in: payloadSection, pattern: entryPattern)
        let parsedEntries: [(len: Int, data: String)] = entryBlocks.compactMap { block in
            guard let lenText = firstMatch(in: block, pattern: "\"len\"\\s*:\\s*(\\d+)", captureGroup: 1),
                  let len = Int(lenText),
                  let dataText = firstMatch(in: block, pattern: "\"data\"\\s*:\\s*\"([^\"]*)\"", captureGroup: 1) else {
                return nil
            }
            return (len, dataText)
        }

        guard parsedEntries.count >= 2 else {
            throw IN120CfgParseError.payloadEntriesMissing
        }

        let localNameData = parsedEntries[0].data.uppercased()
        let localNameTemplate = parsedEntries[0].data
        let localNameSource: LocalNameSource
        if localNameData.contains("<STRADDR") {
            localNameSource = .bdaddr
        } else if localNameData.contains("<CUSTID") {
            localNameSource = .custID
        } else {
            localNameSource = .utf8
        }
        let expectedLocalNameValue: String?
        if localNameSource == .utf8 {
            expectedLocalNameValue = extractUtf8LocalNameTemplate(localNameTemplate)
        } else {
            expectedLocalNameValue = nil
        }
        let tempUnitScale = firstFloatValue(
            in: text,
            patterns: [
                "\"tempUnit\"\\s*:\\s*\"?([0-9]*\\.?[0-9]+)\"?",
                "\"temp_unit\"\\s*:\\s*\"?([0-9]*\\.?[0-9]+)\"?"
            ]
        )
        let vccUnitScale = firstFloatValue(
            in: text,
            patterns: [
                "\"vccUnit\"\\s*:\\s*\"?([0-9]*\\.?[0-9]+)\"?",
                "\"vcc_unit\"\\s*:\\s*\"?([0-9]*\\.?[0-9]+)\"?"
            ]
        )

        let tokenPattern = "<\\s*([A-Za-z0-9_]+)([^>]*)>"
        let userData = parsedEntries[1].data
        let tokens = tokenCaptures(in: userData, pattern: tokenPattern)

        var offset = 0
        var tempSpec: FieldParseSpec?
        var vccSpec: FieldParseSpec?
        var gpioSpec: FieldParseSpec?

        for token in tokens {
            let name = token.name.uppercased()
            let tokenLength = byteLength(from: token.rest)

            if let tokenLength {
                if name == "TEMP", tempSpec == nil {
                    tempSpec = FieldParseSpec(offset: offset, length: tokenLength)
                } else if name == "VCC", vccSpec == nil {
                    vccSpec = FieldParseSpec(offset: offset, length: tokenLength)
                } else if name == "GPIO", gpioSpec == nil {
                    gpioSpec = FieldParseSpec(offset: offset, length: tokenLength)
                }
                offset += tokenLength
            }
        }

        var advProfiles: [AdvProfile] = []
        if let (prefix, fields) = parseAdvManufacturerDefinition(userData), prefix.count >= 2 {
            let companyId = UInt16(prefix[0]) | (UInt16(prefix[1]) << 8)
            advProfiles = [
                AdvProfile(
                    advSetId: 0,
                    companyId: companyId,
                    remainingPrefix: Array(prefix.dropFirst(2)),
                    fields: fields,
                    expectedMinLen: parsedEntries[1].len
                )
            ]
        }

        return IN120CfgParseResult(
            localNameSource: localNameSource,
            localNameFieldLength: parsedEntries[0].len,
            localNameTemplate: localNameTemplate,
            expectedLocalNameValue: expectedLocalNameValue,
            tempUnitScale: tempUnitScale,
            vccUnitScale: vccUnitScale,
            userDataFieldLength: parsedEntries[1].len,
            temperatureSpec: tempSpec,
            vccSpec: vccSpec,
            gpioSpec: gpioSpec,
            advProfiles: advProfiles
        )
    }

    private static func parseAdvManufacturerDefinition(_ value: String) -> (prefix: [UInt8], fields: [FieldSpec])? {
        let tokenRegex = try? NSRegularExpression(pattern: "<\\s*([A-Za-z0-9_]+)\\s+(\\d+)\\s*byte[^>]*>", options: [])
        guard let tokenRegex else { return nil }
        let nsRange = NSRange(value.startIndex..<value.endIndex, in: value)
        let matches = tokenRegex.matches(in: value, options: [], range: nsRange)

        let prefixRange = matches.first?.range.location ?? (value as NSString).length
        let prefixString = (value as NSString).substring(with: NSRange(location: 0, length: prefixRange))
        let prefixBytes = parseHexBytes(prefixString)

        var offset = 0
        var fields: [FieldSpec] = []
        for match in matches {
            guard match.numberOfRanges >= 3,
                  let nameRange = Range(match.range(at: 1), in: value),
                  let sizeRange = Range(match.range(at: 2), in: value),
                  let size = Int(value[sizeRange]) else { continue }
            fields.append(FieldSpec(name: String(value[nameRange]), size: size, offset: offset))
            offset += size
        }
        return (prefixBytes, fields)
    }

    private static func parseUnsignedField(from payload: Data, offset: Int, length: Int, endianness: MacEndianness) -> UInt32? {
        guard length > 0 else { return nil }
        let start = offset
        let end = start + length
        guard start >= 0, end <= payload.count else { return nil }
        let slice = payload.subdata(in: start..<end)
        return parseUInt(from: slice, endianness: endianness)
    }

    private static func byteLength(from tokenRest: String) -> Int? {
        guard let value = firstMatch(in: tokenRest, pattern: "(\\d+)\\s*byte", captureGroup: 1),
              let length = Int(value) else {
            return nil
        }
        return length
    }

    private static func matches(in value: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return regex.matches(in: value, options: [], range: range).compactMap {
            guard let matchRange = Range($0.range, in: value) else { return nil }
            return String(value[matchRange])
        }
    }

    private static func firstMatch(in value: String, pattern: String, dotMatchesLineSeparators: Bool = false, captureGroup: Int) -> String? {
        var options: NSRegularExpression.Options = []
        if dotMatchesLineSeparators {
            options.insert(.dotMatchesLineSeparators)
        }
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        guard let match = regex.firstMatch(in: value, options: [], range: range),
              match.numberOfRanges > captureGroup,
              let valueRange = Range(match.range(at: captureGroup), in: value) else {
            return nil
        }
        return String(value[valueRange])
    }

    private static func tokenCaptures(in value: String, pattern: String) -> [(name: String, rest: String)] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return regex.matches(in: value, options: [], range: range).compactMap { match in
            guard match.numberOfRanges > 2,
                  let nameRange = Range(match.range(at: 1), in: value),
                  let restRange = Range(match.range(at: 2), in: value) else {
                return nil
            }
            return (String(value[nameRange]), String(value[restRange]))
        }
    }

    private static func extractUtf8LocalNameTemplate(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard !trimmed.contains("<"), !trimmed.contains(">") else { return nil }
        if let decoded = decodeNumericUtf8String(trimmed) {
            return decoded
        }
        return trimmed
    }

    private static func decodeNumericUtf8String(_ value: String) -> String? {
        if let bytes = parseHexByteString(value),
           let decoded = String(data: Data(bytes), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)),
           !decoded.isEmpty {
            return decoded
        }

        if let bytes = parseDecimalByteString(value),
           let decoded = String(data: Data(bytes), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)),
           !decoded.isEmpty {
            return decoded
        }
        return nil
    }

    private static func parseHexByteString(_ value: String) -> [UInt8]? {
        let normalized = value.uppercased().replacingOccurrences(of: "0X", with: "")
        let compact = normalized.filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        if compact.count >= 2, compact.count % 2 == 0 {
            var bytes: [UInt8] = []
            var index = compact.startIndex
            while index < compact.endIndex {
                let next = compact.index(index, offsetBy: 2)
                let pair = String(compact[index..<next])
                guard let byte = UInt8(pair, radix: 16) else { return nil }
                bytes.append(byte)
                index = next
            }
            return bytes
        }
        return nil
    }

    private static func parseDecimalByteString(_ value: String) -> [UInt8]? {
        let chunks = value.split(whereSeparator: { !$0.isNumber }).map(String.init)
        guard !chunks.isEmpty else { return nil }
        var bytes: [UInt8] = []
        for chunk in chunks {
            guard let byte = UInt8(chunk) else { return nil }
            bytes.append(byte)
        }
        return bytes
    }

    private static func parsePositiveNumber(_ raw: Any?) -> Double? {
        if let value = raw as? NSNumber {
            let parsed = value.doubleValue
            return parsed > 0 ? parsed : nil
        }
        if let value = raw as? String, let parsed = Double(value), parsed > 0 {
            return parsed
        }
        return nil
    }

    private static func parseHexBytes(_ raw: String) -> [UInt8] {
        let normalized = raw.uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
        guard normalized.count >= 2 else { return [] }
        let evenCount = normalized.count - (normalized.count % 2)
        if evenCount < 2 { return [] }
        let compact = String(normalized.prefix(evenCount))
        var result: [UInt8] = []
        var index = compact.startIndex
        while index < compact.endIndex {
            let next = compact.index(index, offsetBy: 2)
            guard let byte = UInt8(compact[index..<next], radix: 16) else {
                return []
            }
            result.append(byte)
            index = next
        }
        return result
    }

    private static func firstFloatValue(in value: String, patterns: [String]) -> Double? {
        for pattern in patterns {
            if let raw = firstMatch(in: value, pattern: pattern, captureGroup: 1),
               let parsed = Double(raw),
               parsed > 0 {
                return parsed
            }
        }
        return nil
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
