package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "temperature_logs")
data class TemperatureLogEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val deviceKey: String,
    val timestampEpochMs: Long,
    val temperatureC: Float,
)
