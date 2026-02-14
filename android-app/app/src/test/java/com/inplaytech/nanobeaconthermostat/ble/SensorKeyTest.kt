package com.inplaytech.nanobeaconthermostat.ble

import org.junit.Assert.assertEquals
import org.junit.Test

class SensorKeyTest {
    @Test
    fun usesMacAddressWhenAvailable() {
        val key = BLEObserverManager.buildSensorKey(
            address = "aa:bb:cc:dd:ee:ff",
            scanRecordName = "IN120",
            manufacturerDataWithCompanyId = byteArrayOf(0x05, 0x05, 0x01),
        )
        assertEquals("MAC|AA:BB:CC:DD:EE:FF", key)
    }

    @Test
    fun usesAdvertisedIdentityWhenAddressMissing() {
        val key = BLEObserverManager.buildSensorKey(
            address = null,
            scanRecordName = "IN120",
            manufacturerDataWithCompanyId = byteArrayOf(
                0x05, 0x05,
                0xAA.toByte(), 0xBB.toByte(), 0xCC.toByte(), 0xDD.toByte(), 0xEE.toByte(), 0xFF.toByte(),
                0x10, 0x20
            ),
        )
        assertEquals("ADV|0505|AABBCCDDEEFF", key)
    }

    @Test
    fun fallsBackToNameWhenNoAddressOrMfgData() {
        val key = BLEObserverManager.buildSensorKey(
            address = null,
            scanRecordName = "in120 sensor",
            manufacturerDataWithCompanyId = null,
        )
        assertEquals("NAME|IN120 SENSOR", key)
    }
}
