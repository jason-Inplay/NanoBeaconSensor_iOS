package com.inplaytech.nanobeaconthermostat.domain.model

import java.time.Instant

data class ObservedSensor(
    val deviceKey: String,
    val localName: String,
    val advertisedLocalName: String?,
    val companyIds: Set<Int>,
    val bluetoothAddress: String?,
    val companyId: Int?,
    val rssi: Int,
    val lastSeen: Instant,
    val temperatureC: Float?,
    val vccVoltage: Float?,
    val gpioValue: Int?,
    val rawAdvHex: String?,
    val manufacturerDataSummary: String?,
    val matchedBdAddress: String? = null,
    val matchedBdEndianness: String? = null,
    val manufacturerData: ByteArray,
)
