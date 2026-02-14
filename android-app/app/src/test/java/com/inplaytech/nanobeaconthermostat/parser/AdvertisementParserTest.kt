package com.inplaytech.nanobeaconthermostat.parser

import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvertisementParser
import com.inplaytech.nanobeaconthermostat.domain.parser.CfgImportParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AdvertisementParserTest {
    private fun readCfg(name: String): String {
        val stream = checkNotNull(javaClass.classLoader?.getResourceAsStream("cfg/$name")) { "Missing resource: $name" }
        return stream.bufferedReader().use { it.readText() }
    }

    @Test
    fun parsesTemperatureAndVccWithOffsets() {
        val profile = DeviceProfile(
            deviceKey = "k",
            localName = "IN06T",
            tempDataOffset = 1,
            tempDataLength = 2,
            tempSlope = 0.0078125f,
            tempOffset = 0f,
            vccDataOffset = 0,
        )

        // companyId 0x0505 + payload [88,0x00,0x0A]
        val data = byteArrayOf(0x05, 0x05, 88.toByte(), 0x00, 0x0A)
        val parsed = AdvertisementParser.parse(data, profile)

        assertEquals(0x0505, parsed.companyId)
        assertEquals(2.75f, parsed.vccVoltage ?: 0f, 0.0001f)
        assertEquals(20f, parsed.temperatureC ?: 0f, 0.1f)
    }

    @Test
    fun returnsNullVccWhenOffsetOutOfBounds() {
        val profile = DeviceProfile(deviceKey = "k", localName = "IN06T", vccDataOffset = 10)
        val data = byteArrayOf(0x05, 0x05, 88.toByte(), 0x00, 0x0A)
        val parsed = AdvertisementParser.parse(data, profile)

        assertNull(parsed.vccVoltage)
    }

    @Test
    fun parsesImportedTestCfgData() {
        val spec = CfgImportParser.parse("test.cfg", readCfg("test.cfg"))
        val manufacturerPayload = byteArrayOf(0x40, 0x0A, 0x64.toByte())
        assertTrue(AdvertisementParser.matchesImportedSpec(0x0505, manufacturerPayload, spec))

        val profile = DeviceProfile(
            deviceKey = "k",
            localName = "IN05T",
            tempDataOffset = (spec.tempOffset ?: 0) + spec.payloadDataOffset,
            tempDataLength = spec.tempLength ?: 0,
            tempSlope = spec.tempUnit ?: 1f,
            vccDataOffset = (spec.vccOffset ?: 0) + spec.payloadDataOffset,
            vccDataLength = spec.vccLength ?: 0,
            vccScale = spec.vccUnit,
        )
        val parsed = AdvertisementParser.parse(0x0505, manufacturerPayload, profile)
        assertEquals(26.24f, parsed.temperatureC ?: 0f, 0.1f)
        assertEquals(3.125f, parsed.vccVoltage ?: 0f, 0.001f)
    }

    @Test
    fun parsesImportedJinchunAndWenzhengDataWithExtraPrefixAndLeadingFields() {
        val jinchun = CfgImportParser.parse("Jinchun_beacon_config_v4.0.cfg", readCfg("Jinchun_beacon_config_v4.0.cfg"))
        val wenzheng = CfgImportParser.parse("Wenzheng_IN102A0-0213.cfg", readCfg("Wenzheng_IN102A0-0213.cfg"))

        val jinchunPayload = byteArrayOf(
            0x03, // extra discriminator from prefix remainder
            0x11, 0x22, 0x33, 0x44, // CustID
            0x01, 0x00, 0x00, 0x00, // ADVCNT
            0xE8.toByte(), 0x03, // VCC raw 1000 => 1.0V
            0xCA.toByte(), 0x08, // TEMP raw 2250 => 17.578125C with 0.0078125 unit
        )
        assertTrue(AdvertisementParser.matchesImportedSpec(0x0263, jinchunPayload, jinchun))
        assertFalse(AdvertisementParser.matchesImportedSpec(0x0505, jinchunPayload, jinchun))

        val jinchunProfile = DeviceProfile(
            deviceKey = "j",
            localName = "J",
            tempDataOffset = (jinchun.tempOffset ?: 0) + jinchun.payloadDataOffset,
            tempDataLength = jinchun.tempLength ?: 0,
            tempSlope = jinchun.tempUnit ?: 1f,
            vccDataOffset = (jinchun.vccOffset ?: 0) + jinchun.payloadDataOffset,
            vccDataLength = jinchun.vccLength ?: 0,
            vccScale = jinchun.vccUnit,
        )
        val jinchunParsed = AdvertisementParser.parse(0x0263, jinchunPayload, jinchunProfile)
        assertEquals(17.578125f, jinchunParsed.temperatureC ?: 0f, 0.01f)
        assertEquals(7.8125f, jinchunParsed.vccVoltage ?: 0f, 0.001f)

        val wenzhengPayload = byteArrayOf(
            0x03,
            0x11, 0x22, 0x33, 0x44,
            0x02, 0x00, 0x00, 0x00,
            0xD0.toByte(), 0x07, // 2000 => 2.0V
            0xFC.toByte(), 0x08, // 2300 => 17.96875C with 0.0078125 unit
        )
        assertTrue(AdvertisementParser.matchesImportedSpec(0x0263, wenzhengPayload, wenzheng))
        val wenzhengProfile = DeviceProfile(
            deviceKey = "w",
            localName = "W",
            tempDataOffset = (wenzheng.tempOffset ?: 0) + wenzheng.payloadDataOffset,
            tempDataLength = wenzheng.tempLength ?: 0,
            tempSlope = wenzheng.tempUnit ?: 1f,
            vccDataOffset = (wenzheng.vccOffset ?: 0) + wenzheng.payloadDataOffset,
            vccDataLength = wenzheng.vccLength ?: 0,
            vccScale = wenzheng.vccUnit,
        )
        val wenzhengParsed = AdvertisementParser.parse(0x0263, wenzhengPayload, wenzhengProfile)
        assertEquals(17.96875f, wenzhengParsed.temperatureC ?: 0f, 0.01f)
        assertEquals(15.625f, wenzhengParsed.vccVoltage ?: 0f, 0.001f)
    }
}
