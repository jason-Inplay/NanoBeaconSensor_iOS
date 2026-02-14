package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface TemperatureLogDao {
    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(entity: TemperatureLogEntity)

    @Query(
        "SELECT * FROM temperature_logs " +
            "WHERE deviceKey = :deviceKey " +
            "ORDER BY timestampEpochMs ASC"
    )
    fun observeHistory(deviceKey: String): Flow<List<TemperatureLogEntity>>

    @Query("DELETE FROM temperature_logs WHERE timestampEpochMs < :beforeEpochMs")
    suspend fun pruneOlderThan(beforeEpochMs: Long)
}
