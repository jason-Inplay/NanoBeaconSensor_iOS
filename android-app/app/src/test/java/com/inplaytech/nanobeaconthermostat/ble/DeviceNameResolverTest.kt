package com.inplaytech.nanobeaconthermostat.ble

import org.junit.Assert.assertEquals
import org.junit.Test

class DeviceNameResolverTest {
    @Test
    fun prefersScanRecordName() {
        val value = DeviceNameResolver.safeDeviceName(
            scanRecordName = "FromRecord",
            hasConnectPermission = false,
            deviceNameProvider = { "FromDevice" },
        )
        assertEquals("FromRecord", value)
    }

    @Test
    fun fallsBackToUnknownWhenConnectMissing() {
        val value = DeviceNameResolver.safeDeviceName(
            scanRecordName = null,
            hasConnectPermission = false,
            deviceNameProvider = { "FromDevice" },
        )
        assertEquals("Unknown", value)
    }

    @Test
    fun fallsBackToUnknownOnSecurityException() {
        val value = DeviceNameResolver.safeDeviceName(
            scanRecordName = null,
            hasConnectPermission = true,
            deviceNameProvider = { throw SecurityException("denied") },
        )
        assertEquals("Unknown", value)
    }
}
