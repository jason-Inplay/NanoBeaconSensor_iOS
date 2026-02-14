package com.inplaytech.nanobeaconthermostat.parser

import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressMatcher
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test

class BdAddressMatcherTest {
    @Test
    fun matchesNormalOrReversed() {
        val prefs = AppPreferences(bdAddressOffsetFromCompanyId = 0, bdAddressLength = 6)
        val data = byteArrayOf(
            0x05, 0x05,
            0xAA.toByte(), 0xBB.toByte(), 0xCC.toByte(), 0xDD.toByte(), 0xEE.toByte(), 0xFF.toByte(),
        )
        val normal = BdAddressMatcher.findMatchForExpected(data, "AA:BB:CC:DD:EE:FF", prefs)
        val reversed = BdAddressMatcher.findMatchForExpected(data, "FF:EE:DD:CC:BB:AA", prefs)
        assertNotNull(normal)
        assertEquals("normal", normal?.endianness)
        assertNotNull(reversed)
        assertEquals("reversed", reversed?.endianness)
    }
}
