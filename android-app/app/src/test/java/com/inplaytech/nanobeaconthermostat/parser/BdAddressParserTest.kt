package com.inplaytech.nanobeaconthermostat.parser

import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BdAddressParserTest {
    @Test
    fun normalizesFormats() {
        assertEquals("AA:BB:CC:DD:EE:FF", BdAddressParser.normalize("AABBCCDDEEFF"))
        assertEquals("AA:BB:CC:DD:EE:FF", BdAddressParser.normalize("aa-bb-cc-dd-ee-ff"))
        assertEquals("AA:BB:CC:DD:EE:FF", BdAddressParser.normalize("BDADDR:AABBCCDDEEFF"))
    }

    @Test
    fun rejectsInvalid() {
        assertNull(BdAddressParser.normalize("XYZ"))
    }
}
