package com.inplaytech.nanobeaconthermostat.domain.parser

import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile

object AdvertisementParser {
    data class ParseResult(
        val companyId: Int?,
        val payload: ByteArray,
        val temperatureC: Float?,
        val vccVoltage: Float?,
        val gpioValue: Int?,
    )

    fun parse(manufacturerData: ByteArray, profile: DeviceProfile): ParseResult {
        val companyId = parseCompanyId(manufacturerData)
        val payload = if (manufacturerData.size >= 2) {
            manufacturerData.copyOfRange(2, manufacturerData.size)
        } else {
            byteArrayOf()
        }
        val temperatureC = parseTemperature(payload, profile)
        val vccVoltage = parseVcc(payload, profile)
        val gpioValue = parseGpio(payload, profile)
        return ParseResult(
            companyId = companyId,
            payload = payload,
            temperatureC = temperatureC,
            vccVoltage = vccVoltage,
            gpioValue = gpioValue,
        )
    }

    fun parse(companyId: Int, manufacturerPayload: ByteArray, profile: DeviceProfile): ParseResult {
        val temperatureC = parseTemperature(manufacturerPayload, profile)
        val vccVoltage = parseVcc(manufacturerPayload, profile)
        val gpioValue = parseGpio(manufacturerPayload, profile)
        return ParseResult(
            companyId = companyId,
            payload = manufacturerPayload,
            temperatureC = temperatureC,
            vccVoltage = vccVoltage,
            gpioValue = gpioValue,
        )
    }

    fun matchesImportedSpec(companyId: Int, manufacturerPayload: ByteArray, spec: ImportedCfgSpec): Boolean {
        val expectedCompanyId = spec.companyId ?: return false
        if (companyId != expectedCompanyId) return false
        val remainder = spec.prefixRemainder
        return startsWith(manufacturerPayload, remainder)
    }

    fun matchesAdvProfile(companyId: Int, manufacturerPayload: ByteArray, profile: AdvProfile): Boolean {
        if (companyId != profile.companyId) return false
        return startsWith(manufacturerPayload, profile.remainingPrefix)
    }

    fun matchesPrefix(manufacturerPayload: ByteArray, prefix: ByteArray): Boolean {
        return startsWith(manufacturerPayload, prefix)
    }

    private fun startsWith(payload: ByteArray, prefix: ByteArray): Boolean {
        if (payload.size < prefix.size) return false
        for (index in prefix.indices) {
            if (payload[index] != prefix[index]) return false
        }
        return true
    }

    fun parseCompanyId(data: ByteArray): Int? {
        if (data.size < 2) return null
        val low = data[0].toInt() and 0xFF
        val high = data[1].toInt() and 0xFF
        return low or (high shl 8)
    }

    fun parseTemperature(payload: ByteArray, profile: DeviceProfile): Float? {
        val start = profile.tempDataOffset
        val end = start + profile.tempDataLength
        if (start < 0 || end > payload.size || profile.tempDataLength <= 0) return null

        val raw = parseUnsigned(payload, start, profile.tempDataLength, profile.temperatureLittleEndian) ?: return null
        return raw * profile.tempSlope + profile.tempOffset
    }

    fun parseVcc(payload: ByteArray, profile: DeviceProfile): Float? {
        val start = profile.vccDataOffset
        val length = profile.vccDataLength
        val end = start + length
        if (length <= 0 || start < 0 || end > payload.size) return null
        val scale = profile.vccScale ?: return null
        val raw = parseUnsigned(payload, start, length, littleEndian = true) ?: return null
        return raw * scale
    }

    fun parseGpio(payload: ByteArray, profile: DeviceProfile): Int? {
        val start = profile.gpioDataOffset
        val length = profile.gpioDataLength
        val end = start + length
        if (length <= 0 || start < 0 || end > payload.size) return null
        return parseUnsigned(payload, start, length, littleEndian = true)
    }

    private fun parseUnsigned(payload: ByteArray, start: Int, length: Int, littleEndian: Boolean): Int? {
        if (length <= 0 || length > 4) return null
        var raw = 0
        for (index in 0 until length) {
            val byte = payload[start + index].toInt() and 0xFF
            val shiftIndex = if (littleEndian) index else (length - 1 - index)
            raw = raw or (byte shl (shiftIndex * 8))
        }
        return raw
    }
}
