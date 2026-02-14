package com.inplaytech.nanobeaconthermostat.settings

import com.inplaytech.nanobeaconthermostat.ui.settings.CompanyIdInputParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class CompanyIdInputParserTest {
    @Test
    fun parsesHexWithoutPrefix() {
        assertEquals(0x0505, CompanyIdInputParser.parse("0505"))
    }

    @Test
    fun parsesHexWithPrefix() {
        assertEquals(0x0505, CompanyIdInputParser.parse("0x0505"))
    }

    @Test
    fun parsesHexWithUppercasePrefix() {
        assertEquals(0x0505, CompanyIdInputParser.parse("0X0505"))
    }

    @Test
    fun parsesDecimal() {
        assertEquals(1285, CompanyIdInputParser.parse("1285"))
    }

    @Test
    fun rejectsInvalid() {
        assertNull(CompanyIdInputParser.parse("0xZZZZ"))
    }
}
