package com.inplaytech.nanobeaconthermostat.data.repository

import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorDao
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.data.local.DeviceProfileDao
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogDao
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogEntity
import com.inplaytech.nanobeaconthermostat.data.local.toDomain
import com.inplaytech.nanobeaconthermostat.data.local.toEntity
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressParser
import com.inplaytech.nanobeaconthermostat.domain.parser.ImportedCfgSpec
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import kotlin.math.abs

data class AssignmentResult(
    val deviceKeys: List<String>,
    val updatedExisting: Boolean,
)

class DeviceRepository(
    private val profileDao: DeviceProfileDao,
    private val addedDao: AddedSensorDao,
    private val temperatureLogDao: TemperatureLogDao,
) {
    val profiles: Flow<Map<String, DeviceProfile>> = profileDao.observeAll().map { list ->
        list.associate { it.deviceKey to it.toDomain() }
    }

    val addedSensors: Flow<List<AddedSensorEntity>> = addedDao.observeAll()

    suspend fun getOrCreateProfile(deviceKey: String, localName: String): DeviceProfile {
        val existing = profileDao.getByKey(deviceKey)
        if (existing != null) return existing.toDomain()

        val profile = DeviceProfile(deviceKey = deviceKey, localName = localName)
        profileDao.upsert(profile.toEntity())
        return profile
    }

    suspend fun updateProfile(profile: DeviceProfile) {
        profileDao.upsert(profile.toEntity())
    }

    fun observeTemperatureHistory(deviceKey: String): Flow<List<TemperatureLogEntity>> {
        return temperatureLogDao.observeHistory(deviceKey)
    }

    suspend fun addSensor(
        deviceKey: String,
        localName: String,
        customName: String = "",
        macAddress: String? = null,
    ) {
        val existingProfile = profileDao.getByKey(deviceKey)?.toDomain() ?: DeviceProfile(deviceKey, localName)
        profileDao.upsert(existingProfile.copy(localName = localName, customName = customName).toEntity())
        addedDao.upsert(
            AddedSensorEntity(
                deviceKey = deviceKey,
                macAddress = macAddress,
                localName = localName,
                customName = customName,
                expectedLocalName = localName,
                displayName = null,
                configFileName = null,
                expectedBdAddress = null,
                isBDProvisioned = false,
                bdMatchEndianness = null,
                tempDataOffset = null,
                tempDataLength = null,
                vccDataOffset = null,
                vccDataLength = null,
                vccScale = null,
                gpioDataOffset = null,
                gpioDataLength = null,
                createdAtEpochMs = System.currentTimeMillis(),
                lastTemperatureC = null,
                lastVccVoltage = null,
                lastGpioValue = null,
                lastSeenEpochMs = null,
            )
        )
    }

    suspend fun addOrUpdateQrProvisionedSensor(
        localName: String,
        expectedBdAddressCanonical: String,
        matchedEndianness: String?,
        customName: String = "",
    ): AddedSensorEntity {
        val normalizedBd = BdAddressParser.normalize(expectedBdAddressCanonical)
            ?: error("Invalid canonical BD address")
        val key = "BD|${BdAddressParser.canonicalToHex(normalizedBd)}"
        val existing = addedDao.getByKey(key)

        val entity = (existing ?: AddedSensorEntity(
            deviceKey = key,
            macAddress = null,
            localName = localName,
            customName = customName,
            expectedLocalName = localName,
            displayName = null,
            configFileName = null,
            expectedBdAddress = normalizedBd,
            isBDProvisioned = true,
            bdMatchEndianness = matchedEndianness,
            tempDataOffset = null,
            tempDataLength = null,
            vccDataOffset = null,
            vccDataLength = null,
            vccScale = null,
            gpioDataOffset = null,
            gpioDataLength = null,
            createdAtEpochMs = System.currentTimeMillis(),
            lastTemperatureC = null,
            lastVccVoltage = null,
            lastGpioValue = null,
            lastSeenEpochMs = null,
        )).copy(
            macAddress = existing?.macAddress,
            localName = localName,
            expectedBdAddress = normalizedBd,
            isBDProvisioned = true,
            bdMatchEndianness = matchedEndianness ?: existing?.bdMatchEndianness,
        )
        addedDao.upsert(entity)

        val existingProfile = profileDao.getByKey(key)?.toDomain()
        val profile = (existingProfile ?: DeviceProfile(deviceKey = key, localName = localName)).copy(
            localName = localName,
            customName = if (customName.isNotBlank()) customName else (existingProfile?.customName ?: ""),
        )
        profileDao.upsert(profile.toEntity())
        return entity
    }

    suspend fun assignImportedConfig(deviceKey: String, spec: ImportedCfgSpec) {
        val added = addedDao.getByKey(deviceKey) ?: return
        val updated = added.copy(
            configFileName = spec.fileName,
            tempDataOffset = spec.tempOffset,
            tempDataLength = spec.tempLength,
            vccDataOffset = spec.vccOffset,
            vccDataLength = spec.vccLength,
            vccScale = spec.vccUnit,
            gpioDataOffset = spec.gpioOffset,
            gpioDataLength = spec.gpioLength,
        )
        addedDao.upsert(updated)

        val profile = profileDao.getByKey(deviceKey)?.toDomain()
            ?: DeviceProfile(deviceKey = deviceKey, localName = added.localName)
        profileDao.upsert(
            profile.copy(
                tempDataOffset = (spec.tempOffset?.plus(spec.payloadDataOffset)) ?: profile.tempDataOffset,
                tempDataLength = if (spec.tempUnit == null) 0 else (spec.tempLength ?: 0),
                tempSlope = spec.tempUnit ?: 1f,
                vccDataOffset = (spec.vccOffset?.plus(spec.payloadDataOffset)) ?: profile.vccDataOffset,
                vccDataLength = spec.vccLength ?: 0,
                vccScale = spec.vccUnit,
                gpioDataOffset = spec.gpioOffset?.plus(spec.payloadDataOffset) ?: -1,
                gpioDataLength = spec.gpioLength ?: 0,
                importAdvSetId = spec.advProfiles.firstOrNull()?.advSetId ?: profile.importAdvSetId,
                importCompanyId = spec.companyId ?: profile.importCompanyId,
                importRemainingPrefixHex = spec.prefixRemainder.joinToString("") { "%02X".format(it) },
                importExpectedMinLen = spec.advProfiles.firstOrNull()?.expectedMinLen ?: profile.importExpectedMinLen,
                companyIdFilterEnabled = spec.companyId != null,
                companyIdValue = spec.companyId ?: profile.companyIdValue,
            ).toEntity()
        )
    }

    suspend fun assignImportedConfigToSensor(
        baseDeviceKey: String,
        localName: String,
        spec: ImportedCfgSpec,
        macAddress: String? = null,
    ): AssignmentResult {
        val normalizedBaseKey = normalizeBaseDeviceKey(baseDeviceKey)
        val profiles = spec.advProfiles.ifEmpty { defaultAdvProfile(spec) }
        val writtenKeys = mutableListOf<String>()
        var updatedExisting = false
        if (profiles.isEmpty()) {
            addSensor(normalizedBaseKey, localName, macAddress = macAddress)
            assignImportedConfig(normalizedBaseKey, spec)
            return AssignmentResult(
                deviceKeys = listOf(normalizedBaseKey),
                updatedExisting = false,
            )
        }

        // Keep a base saved record so assignment always appears on dashboard even if adv-specific
        // rows are unavailable due malformed imported profile metadata.
        val baseExisting = addedDao.getByKey(normalizedBaseKey)
        if (baseExisting == null) {
            addSensor(
                deviceKey = normalizedBaseKey,
                localName = localName,
                macAddress = macAddress,
            )
        }

        profiles.forEach { adv ->
            val key = "$normalizedBaseKey#adv${adv.advSetId}"
            val advLabel = when (adv.advSetId) {
                0 -> "AdvSet 0 (Normal)"
                1 -> "AdvSet 1 (Triggered)"
                else -> "AdvSet ${adv.advSetId}"
            }
            val labeledName = "$localName ($advLabel)"
            val existingAdded = addedDao.getByKey(key)
            if (existingAdded != null) updatedExisting = true
            addedDao.upsert(
                (existingAdded ?: AddedSensorEntity(
                    deviceKey = key,
                    macAddress = macAddress,
                    localName = labeledName,
                    customName = "",
                    expectedLocalName = localName,
                    displayName = null,
                    configFileName = spec.fileName,
                    expectedBdAddress = null,
                    isBDProvisioned = false,
                    bdMatchEndianness = null,
                    tempDataOffset = adv.tempOffset,
                    tempDataLength = adv.tempLength,
                    vccDataOffset = adv.vccOffset,
                    vccDataLength = adv.vccLength,
                    vccScale = spec.vccUnit,
                    gpioDataOffset = adv.gpioOffset,
                    gpioDataLength = adv.gpioLength,
                    createdAtEpochMs = System.currentTimeMillis(),
                    lastTemperatureC = null,
                    lastVccVoltage = null,
                    lastGpioValue = null,
                    lastSeenEpochMs = null,
                )).copy(
                    macAddress = macAddress ?: existingAdded?.macAddress,
                    localName = labeledName,
                    configFileName = spec.fileName,
                    tempDataOffset = adv.tempOffset,
                    tempDataLength = adv.tempLength,
                    vccDataOffset = adv.vccOffset,
                    vccDataLength = adv.vccLength,
                    vccScale = spec.vccUnit,
                    gpioDataOffset = adv.gpioOffset,
                    gpioDataLength = adv.gpioLength,
                )
            )

            val existingProfile = profileDao.getByKey(key)?.toDomain()
            if (existingProfile != null) updatedExisting = true
            val profile = (existingProfile ?: DeviceProfile(deviceKey = key, localName = labeledName)).copy(
                localName = labeledName,
                importAdvSetId = adv.advSetId,
                importCompanyId = adv.companyId,
                importRemainingPrefixHex = adv.remainingPrefix.joinToString("") { "%02X".format(it) },
                importExpectedMinLen = adv.expectedMinLen,
                companyIdFilterEnabled = true,
                companyIdValue = adv.companyId,
                tempDataOffset = (adv.tempOffset ?: 0) + adv.payloadDataOffset,
                tempDataLength = if (spec.tempUnit == null) 0 else (adv.tempLength ?: 0),
                tempSlope = spec.tempUnit ?: 1f,
                tempOffset = 0f,
                vccDataOffset = (adv.vccOffset ?: 0) + adv.payloadDataOffset,
                vccDataLength = adv.vccLength ?: 0,
                vccScale = spec.vccUnit,
                gpioDataOffset = adv.gpioOffset?.plus(adv.payloadDataOffset) ?: -1,
                gpioDataLength = adv.gpioLength ?: 0,
            )
            profileDao.upsert(profile.toEntity())
            writtenKeys += key
        }
        return AssignmentResult(
            deviceKeys = writtenKeys,
            updatedExisting = updatedExisting,
        )
    }

    private fun defaultAdvProfile(spec: ImportedCfgSpec): List<AdvProfile> {
        val company = spec.companyId ?: return emptyList()
        return listOf(
            AdvProfile(
                advSetId = 0,
                prefixHex = spec.prefixHex,
                companyId = company,
                remainingPrefix = spec.prefixRemainder,
                fields = spec.fields,
                expectedMinLen = spec.prefixRemainder.size + spec.fields.sumOf { it.sizeBytes },
                tempOffset = spec.tempOffset,
                tempLength = spec.tempLength,
                vccOffset = spec.vccOffset,
                vccLength = spec.vccLength,
                gpioOffset = spec.gpioOffset,
                gpioLength = spec.gpioLength,
            )
        )
    }

    private fun normalizeBaseDeviceKey(baseDeviceKey: String): String {
        val raw = baseDeviceKey.removePrefix("QR|")
        return raw
    }

    suspend fun removeSensor(deviceKey: String) {
        addedDao.delete(deviceKey)
    }

    suspend fun updateCachedReading(
        deviceKey: String,
        localName: String,
        customName: String,
        temperatureC: Float?,
        vccVoltage: Float?,
        gpioValue: Int?,
        bdMatchEndianness: String?,
        lastSeenEpochMs: Long,
    ) {
        val existing = addedDao.getByKey(deviceKey)
        val now = lastSeenEpochMs
        val recent = existing?.lastSeenEpochMs?.let { now - it < 1500 } ?: false
        val sameTemp = existing?.lastTemperatureC?.let { temperatureC?.let { t -> abs(t - it) < 0.01f } } ?: (temperatureC == null)
        val sameVcc = existing?.lastVccVoltage?.let { vccVoltage?.let { v -> abs(v - it) < 0.01f } } ?: (vccVoltage == null)
        val sameGpio = existing?.lastGpioValue == gpioValue
        if (existing != null && recent && sameTemp && sameVcc && sameGpio) return

        addedDao.upsert(
            (existing ?: AddedSensorEntity(
                deviceKey = deviceKey,
                macAddress = null,
                localName = localName,
                customName = customName,
                expectedLocalName = localName,
                displayName = null,
                configFileName = null,
                expectedBdAddress = null,
                isBDProvisioned = false,
                bdMatchEndianness = null,
                tempDataOffset = null,
                tempDataLength = null,
                vccDataOffset = null,
                vccDataLength = null,
                vccScale = null,
                gpioDataOffset = null,
                gpioDataLength = null,
                createdAtEpochMs = System.currentTimeMillis(),
                lastTemperatureC = temperatureC,
                lastVccVoltage = vccVoltage,
                lastGpioValue = gpioValue,
                lastSeenEpochMs = lastSeenEpochMs,
            )).copy(
                localName = localName,
                customName = customName,
                lastTemperatureC = temperatureC,
                lastVccVoltage = vccVoltage,
                lastGpioValue = gpioValue,
                bdMatchEndianness = bdMatchEndianness ?: existing?.bdMatchEndianness,
                lastSeenEpochMs = lastSeenEpochMs,
            )
        )

        if (temperatureC != null) {
            val canAppendHistory = existing?.lastTemperatureC?.let { abs(it - temperatureC) >= 0.05f } ?: true
            if (canAppendHistory) {
                temperatureLogDao.insert(
                    TemperatureLogEntity(
                        deviceKey = deviceKey,
                        timestampEpochMs = lastSeenEpochMs,
                        temperatureC = temperatureC,
                    )
                )
            }
        }
        temperatureLogDao.pruneOlderThan(now - SEVEN_DAYS_MS)
    }

    suspend fun updateCustomName(deviceKey: String, customName: String) {
        val profile = profileDao.getByKey(deviceKey)?.toDomain()
        if (profile != null) {
            profileDao.upsert(profile.copy(customName = customName).toEntity())
        }
        val existing = addedDao.getByKey(deviceKey)
        if (existing != null) {
            addedDao.upsert(existing.copy(customName = customName))
        }
    }

    companion object {
        private const val SEVEN_DAYS_MS = 7L * 24L * 60L * 60L * 1000L
    }
}
