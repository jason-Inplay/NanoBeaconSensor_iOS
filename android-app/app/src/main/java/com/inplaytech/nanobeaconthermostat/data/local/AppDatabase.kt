package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Database
import androidx.room.RoomDatabase

@Database(
    entities = [DeviceProfileEntity::class, AddedSensorEntity::class, TemperatureLogEntity::class],
    version = 5,
    exportSchema = false,
)
abstract class AppDatabase : RoomDatabase() {
    abstract fun deviceProfileDao(): DeviceProfileDao
    abstract fun addedSensorDao(): AddedSensorDao
    abstract fun temperatureLogDao(): TemperatureLogDao
}
