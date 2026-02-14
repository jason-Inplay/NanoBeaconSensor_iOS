package com.inplaytech.nanobeaconthermostat.repository

import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorDao
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.data.local.DeviceProfileDao
import com.inplaytech.nanobeaconthermostat.data.local.DeviceProfileEntity
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogDao
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogEntity
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.CfgFieldSpec
import com.inplaytech.nanobeaconthermostat.domain.parser.ImportedCfgSpec
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DeviceRepositoryAssignmentTest {
    @Test
    fun assignImportedConfigPersistsAddedSensorsForAdvSets() = runTest {
        val profileDao = FakeDeviceProfileDao()
        val addedDao = FakeAddedSensorDao()
        val temperatureDao = FakeTemperatureLogDao()
        val repository = DeviceRepository(profileDao, addedDao, temperatureDao)
        val spec = ImportedCfgSpec(
            fileName = "Jinchun.cfg",
            localNameType = "UTF-8",
            expectedLocalNameDescription = "From advertisement (UTF-8)",
            formatDescription = null,
            prefixHex = "630203",
            companyId = 0x0263,
            prefixRemainder = byteArrayOf(0x03),
            fields = listOf(CfgFieldSpec("CUSTID", 4, 0), CfgFieldSpec("VCC", 2, 4), CfgFieldSpec("TEMP", 2, 6)),
            tempOffset = 6,
            tempLength = 2,
            vccOffset = 4,
            vccLength = 2,
            gpioOffset = null,
            gpioLength = null,
            tempUnit = 0.0078125f,
            vccUnit = 0.0078125f,
            advProfiles = listOf(
                AdvProfile(
                    advSetId = 0,
                    prefixHex = "630203",
                    companyId = 0x0263,
                    remainingPrefix = byteArrayOf(0x03),
                    fields = emptyList(),
                    expectedMinLen = 12,
                    tempOffset = 6,
                    tempLength = 2,
                    vccOffset = 4,
                    vccLength = 2,
                    gpioOffset = null,
                    gpioLength = null,
                ),
                AdvProfile(
                    advSetId = 1,
                    prefixHex = "630203",
                    companyId = 0x0263,
                    remainingPrefix = byteArrayOf(0x03),
                    fields = emptyList(),
                    expectedMinLen = 12,
                    tempOffset = 6,
                    tempLength = 2,
                    vccOffset = 4,
                    vccLength = 2,
                    gpioOffset = null,
                    gpioLength = null,
                ),
            )
        )

        val result = repository.assignImportedConfigToSensor(
            baseDeviceKey = "QR|MAC|AA:BB:CC:DD:EE:FF",
            localName = "IN102",
            spec = spec,
            macAddress = "AA:BB:CC:DD:EE:FF",
        )

        val addedSensors = repository.addedSensors.first()
        val addedKeys = addedSensors.map { it.deviceKey }.sorted()
        assertEquals(
            listOf(
                "MAC|AA:BB:CC:DD:EE:FF",
                "MAC|AA:BB:CC:DD:EE:FF#adv0",
                "MAC|AA:BB:CC:DD:EE:FF#adv1",
            ),
            addedKeys
        )
        assertTrue(addedSensors.all { it.macAddress == "AA:BB:CC:DD:EE:FF" })
        assertTrue(addedSensors.any { it.localName.contains("AdvSet 0 (Normal)") })
        assertTrue(addedSensors.any { it.localName.contains("AdvSet 1 (Triggered)") })
        assertEquals(2, result.deviceKeys.size)
        assertTrue(result.deviceKeys.all { it.contains("#adv") })
    }

    @Test
    fun assignImportedConfigReturnsUpdatedAssignmentOnOverwrite() = runTest {
        val profileDao = FakeDeviceProfileDao()
        val addedDao = FakeAddedSensorDao()
        val temperatureDao = FakeTemperatureLogDao()
        val repository = DeviceRepository(profileDao, addedDao, temperatureDao)
        val spec = ImportedCfgSpec(
            fileName = "simple.cfg",
            localNameType = "UTF-8",
            expectedLocalNameDescription = "From advertisement (UTF-8)",
            formatDescription = null,
            prefixHex = "0505",
            companyId = 0x0505,
            prefixRemainder = byteArrayOf(),
            fields = emptyList(),
            tempOffset = 0,
            tempLength = 2,
            vccOffset = 2,
            vccLength = 1,
            gpioOffset = null,
            gpioLength = null,
            tempUnit = 0.01f,
            vccUnit = 0.03125f,
            advProfiles = listOf(
                AdvProfile(
                    advSetId = 0,
                    prefixHex = "0505",
                    companyId = 0x0505,
                    remainingPrefix = byteArrayOf(),
                    fields = emptyList(),
                    expectedMinLen = 3,
                    tempOffset = 0,
                    tempLength = 2,
                    vccOffset = 2,
                    vccLength = 1,
                    gpioOffset = null,
                    gpioLength = null,
                )
            ),
        )

        val first = repository.assignImportedConfigToSensor("MAC|AA:BB:CC:DD:EE:FF", "IN05T", spec)
        val second = repository.assignImportedConfigToSensor("MAC|AA:BB:CC:DD:EE:FF", "IN05T", spec)
        assertEquals(false, first.updatedExisting)
        assertEquals(true, second.updatedExisting)
    }
}

private class FakeDeviceProfileDao : DeviceProfileDao {
    private val map = LinkedHashMap<String, DeviceProfileEntity>()
    private val flow = MutableStateFlow<List<DeviceProfileEntity>>(emptyList())

    override fun observeAll(): Flow<List<DeviceProfileEntity>> = flow

    override suspend fun getByKey(deviceKey: String): DeviceProfileEntity? = map[deviceKey]

    override suspend fun upsert(profile: DeviceProfileEntity) {
        map[profile.deviceKey] = profile
        flow.value = map.values.toList()
    }
}

private class FakeAddedSensorDao : AddedSensorDao {
    private val map = LinkedHashMap<String, AddedSensorEntity>()
    private val flow = MutableStateFlow<List<AddedSensorEntity>>(emptyList())

    override fun observeAll(): Flow<List<AddedSensorEntity>> = flow

    override suspend fun upsert(sensor: AddedSensorEntity) {
        map[sensor.deviceKey] = sensor
        flow.value = map.values.toList()
    }

    override suspend fun delete(deviceKey: String) {
        map.remove(deviceKey)
        flow.value = map.values.toList()
    }

    override suspend fun isAdded(deviceKey: String): Boolean = map.containsKey(deviceKey)

    override suspend fun getByKey(deviceKey: String): AddedSensorEntity? = map[deviceKey]
}

private class FakeTemperatureLogDao : TemperatureLogDao {
    private val map = LinkedHashMap<String, MutableList<TemperatureLogEntity>>()

    override suspend fun insert(entity: TemperatureLogEntity) {
        map.getOrPut(entity.deviceKey) { mutableListOf() }.add(entity)
    }

    override fun observeHistory(deviceKey: String): Flow<List<TemperatureLogEntity>> {
        return MutableStateFlow(map[deviceKey]?.toList().orEmpty())
    }

    override suspend fun pruneOlderThan(beforeEpochMs: Long) {
        map.keys.forEach { key ->
            map[key] = map[key].orEmpty().filter { it.timestampEpochMs >= beforeEpochMs }.toMutableList()
        }
    }
}
