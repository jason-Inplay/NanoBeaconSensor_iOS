package com.inplaytech.nanobeaconthermostat.ble

import com.inplaytech.nanobeaconthermostat.domain.parser.DeviceKeyFactory
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test

class DeviceKeyFactoryTest {
    @Test
    fun sameInputProducesSameKey() {
        val payload = byteArrayOf(0x05, 0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66)
        val key1 = DeviceKeyFactory.fromAdvertisement(0x0505, "IN17T", payload, "AA:BB:CC")
        val key2 = DeviceKeyFactory.fromAdvertisement(0x0505, "IN17T", payload, "AA:BB:CC")
        assertEquals(key1, key2)
    }

    @Test
    fun differentPayloadProducesDifferentKey() {
        val payload1 = byteArrayOf(0x05, 0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66)
        val payload2 = byteArrayOf(0x05, 0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x67)
        val key1 = DeviceKeyFactory.fromAdvertisement(0x0505, "IN17T", payload1, "AA:BB:CC")
        val key2 = DeviceKeyFactory.fromAdvertisement(0x0505, "IN17T", payload2, "AA:BB:CC")
        assertNotEquals(key1, key2)
    }
}
