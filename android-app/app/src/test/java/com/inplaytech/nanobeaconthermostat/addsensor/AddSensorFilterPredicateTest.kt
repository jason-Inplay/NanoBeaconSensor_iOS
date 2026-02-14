package com.inplaytech.nanobeaconthermostat.addsensor

import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import com.inplaytech.nanobeaconthermostat.ui.addsensor.matchesAddSensorFilters
import java.time.Instant
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AddSensorFilterPredicateTest {
    private val sample = ObservedSensor(
        deviceKey = "MAC|AA:BB:CC:DD:EE:FF",
        localName = "IN120 Sensor",
        advertisedLocalName = "IN05T",
        companyIds = setOf(0x0505, 0x0263),
        bluetoothAddress = "AA:BB:CC:DD:EE:FF",
        companyId = 0x0505,
        rssi = -55,
        lastSeen = Instant.now(),
        temperatureC = 22.5f,
        vccVoltage = 3.0f,
        gpioValue = 1,
        rawAdvHex = null,
        manufacturerDataSummary = null,
        manufacturerData = byteArrayOf(0x05, 0x05, 0x01),
    )

    @Test
    fun companyFilterMatchesHexAndDecimalNormalizedValue() {
        val prefs = AppPreferences(filterByCompanyId = true, companyIdValue = 0x0505)
        assertTrue(matchesAddSensorFilters(sample, "", prefs, companyIdInvalidInput = false))
        val decimalPrefs = prefs.copy(companyIdValue = 1285)
        assertTrue(matchesAddSensorFilters(sample, "", decimalPrefs, companyIdInvalidInput = false))
    }

    @Test
    fun localNameFilterUsesAdvertisedLocalName() {
        val prefs = AppPreferences(
            filterByCompanyId = false,
            filterByLocalName = true,
            localNameValue = "in05",
        )
        assertTrue(matchesAddSensorFilters(sample, "", prefs, companyIdInvalidInput = false))
        assertFalse(matchesAddSensorFilters(sample, "", prefs.copy(localNameValue = "other"), companyIdInvalidInput = false))
    }

    @Test
    fun invalidCompanyInputTreatsAsNoMatches() {
        val prefs = AppPreferences(filterByCompanyId = true, companyIdValue = 0x0505)
        assertFalse(matchesAddSensorFilters(sample, "", prefs, companyIdInvalidInput = true))
    }

    @Test
    fun searchStillWorksAlongsideOtherFilters() {
        val prefs = AppPreferences(filterByCompanyId = false, filterByLocalName = false)
        assertTrue(matchesAddSensorFilters(sample, "sensor", prefs, companyIdInvalidInput = false))
        assertFalse(matchesAddSensorFilters(sample, "zzz", prefs, companyIdInvalidInput = false))
    }
}
