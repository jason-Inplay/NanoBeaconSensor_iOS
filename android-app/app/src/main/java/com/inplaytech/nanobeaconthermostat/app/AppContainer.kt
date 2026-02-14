package com.inplaytech.nanobeaconthermostat.app

import android.content.Context
import androidx.room.Room
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.data.local.AppDatabase
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferencesRepository
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.data.repository.ImportConfigSessionRepository

class AppContainer(context: Context) {
    private val appContext = context.applicationContext

    private val database: AppDatabase = Room.databaseBuilder(
        appContext,
        AppDatabase::class.java,
        "nanobeacon.db",
    ).fallbackToDestructiveMigration().build()

    val appPreferencesRepository = AppPreferencesRepository(appContext)
    val importConfigSessionRepository = ImportConfigSessionRepository()
    val deviceRepository = DeviceRepository(
        profileDao = database.deviceProfileDao(),
        addedDao = database.addedSensorDao(),
        temperatureLogDao = database.temperatureLogDao(),
    )

    val bleObserverManager = BLEObserverManager(
        context = appContext,
        deviceRepository = deviceRepository,
    )
}
