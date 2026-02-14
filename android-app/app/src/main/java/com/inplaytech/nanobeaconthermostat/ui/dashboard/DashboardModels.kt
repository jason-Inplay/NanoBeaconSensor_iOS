package com.inplaytech.nanobeaconthermostat.ui.dashboard

import java.time.Instant

data class DashboardSensorUi(
    val deviceKey: String,
    val localName: String,
    val customName: String,
    val displayName: String,
    val temperatureC: Float?,
    val vccVoltage: Float?,
    val gpioValue: Int?,
    val lastSeen: Instant?,
    val connected: Boolean,
    val isBdProvisioned: Boolean,
)

data class NearbySensorUi(
    val deviceKey: String,
    val localName: String,
    val macAddress: String?,
    val rssi: Int,
    val lastSeen: Instant?,
)
