package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "added_sensors")
data class AddedSensorEntity(
    @PrimaryKey val deviceKey: String,
    val macAddress: String?,
    val localName: String,
    val customName: String,
    val expectedLocalName: String?,
    val displayName: String?,
    val configFileName: String?,
    val expectedBdAddress: String?,
    val isBDProvisioned: Boolean,
    val bdMatchEndianness: String?,
    val tempDataOffset: Int?,
    val tempDataLength: Int?,
    val vccDataOffset: Int?,
    val vccDataLength: Int?,
    val vccScale: Float?,
    val gpioDataOffset: Int?,
    val gpioDataLength: Int?,
    val createdAtEpochMs: Long,
    val lastTemperatureC: Float?,
    val lastVccVoltage: Float?,
    val lastGpioValue: Int?,
    val lastSeenEpochMs: Long?,
)
