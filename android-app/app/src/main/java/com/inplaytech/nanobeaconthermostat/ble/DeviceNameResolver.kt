package com.inplaytech.nanobeaconthermostat.ble

object DeviceNameResolver {
    fun safeDeviceName(
        scanRecordName: String?,
        hasConnectPermission: Boolean,
        deviceNameProvider: () -> String?,
    ): String {
        if (!scanRecordName.isNullOrBlank()) return scanRecordName
        if (!hasConnectPermission) return "Unknown"
        return try {
            deviceNameProvider() ?: "Unknown"
        } catch (_: SecurityException) {
            "Unknown"
        }
    }
}
