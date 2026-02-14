package com.inplaytech.nanobeaconthermostat.parser

import com.inplaytech.nanobeaconthermostat.domain.parser.CfgImportParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.assertArrayEquals
import org.junit.Test

class CfgImportParserTest {
    private fun readCfg(name: String): String {
        val stream = checkNotNull(javaClass.classLoader?.getResourceAsStream("cfg/$name")) { "Missing resource: $name" }
        return stream.bufferedReader().use { it.readText() }
    }

    @Test
    fun parsesTestCfgPrefixAndFields() {
        val spec = CfgImportParser.parse("test.cfg", readCfg("test.cfg"))

        assertEquals("0505", spec.prefixHex)
        assertEquals(0x0505, spec.companyId)
        assertEquals(0, spec.payloadDataOffset)
        assertEquals(listOf("TEMP", "VCC"), spec.fields.map { it.name })
        assertEquals(listOf(2, 1), spec.fields.map { it.sizeBytes })
        assertEquals(listOf(0, 2), spec.fields.map { it.offset })
        assertEquals(0, spec.tempOffset)
        assertEquals(2, spec.tempLength)
        assertEquals(2, spec.vccOffset)
        assertEquals(1, spec.vccLength)
        assertEquals(null, spec.gpioOffset)
        assertEquals(null, spec.gpioLength)
    }

    @Test
    fun parsesJinchunCfgPrefixAndFieldLayout() {
        val spec = CfgImportParser.parse("Jinchun_beacon_config_v4.0.cfg", readCfg("Jinchun_beacon_config_v4.0.cfg"))

        assertEquals(2, spec.advProfiles.size)
        assertEquals(listOf(0, 1), spec.advProfiles.map { it.advSetId })
        assertEquals("630203", spec.prefixHex)
        assertEquals(0x0263, spec.companyId)
        assertEquals(listOf(0x0263, 0x0263), spec.advProfiles.map { it.companyId })
        assertTrue(spec.advProfiles.all { it.prefixHex == "630203" })
        assertTrue(spec.advProfiles.all { it.remainingPrefix.contentEquals(byteArrayOf(0x03)) })
        assertEquals(1, spec.payloadDataOffset)
        assertEquals(listOf("CUSTID", "ADVCNT", "VCC", "TEMP"), spec.fields.map { it.name }.take(4))
        assertEquals(listOf(4, 4, 2, 2), spec.fields.map { it.sizeBytes }.take(4))
        assertEquals(8, spec.vccOffset)
        assertEquals(2, spec.vccLength)
        assertEquals(10, spec.tempOffset)
        assertEquals(2, spec.tempLength)
    }

    @Test
    fun parsesWenzhengCfgPrefixAndTwoByteVcc() {
        val spec = CfgImportParser.parse("Wenzheng_IN102A0-0213.cfg", readCfg("Wenzheng_IN102A0-0213.cfg"))

        assertEquals("630203", spec.prefixHex)
        assertEquals(0x0263, spec.companyId)
        assertEquals(1, spec.payloadDataOffset)
        assertEquals(listOf("CUSTID", "ADVCNT", "VCC", "TEMP"), spec.fields.map { it.name }.take(4))
        assertEquals(listOf(4, 4, 2, 2), spec.fields.map { it.sizeBytes }.take(4))
        assertEquals(8, spec.vccOffset)
        assertEquals(2, spec.vccLength)
        assertEquals(10, spec.tempOffset)
        assertEquals(2, spec.tempLength)
        assertArrayEquals(byteArrayOf(0x03), spec.prefixRemainder)
    }
}
