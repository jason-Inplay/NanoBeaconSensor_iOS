package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface AddedSensorDao {
    @Query("SELECT * FROM added_sensors")
    fun observeAll(): Flow<List<AddedSensorEntity>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsert(sensor: AddedSensorEntity)

    @Query("DELETE FROM added_sensors WHERE deviceKey = :deviceKey")
    suspend fun delete(deviceKey: String)

    @Query("SELECT EXISTS(SELECT 1 FROM added_sensors WHERE deviceKey = :deviceKey)")
    suspend fun isAdded(deviceKey: String): Boolean

    @Query("SELECT * FROM added_sensors WHERE deviceKey = :deviceKey LIMIT 1")
    suspend fun getByKey(deviceKey: String): AddedSensorEntity?
}
