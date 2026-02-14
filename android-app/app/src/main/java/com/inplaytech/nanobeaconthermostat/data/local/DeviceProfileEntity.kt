package com.inplaytech.nanobeaconthermostat.data.local

import androidx.room.Entity
import androidx.room.PrimaryKey
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit

@Entity(tableName = "device_profiles")
data class DeviceProfileEntity(
    @PrimaryKey val deviceKey: String,
    val localName: String,
    val customName: String,
    val importAdvSetId: Int?,
    val importCompanyId: Int?,
    val importRemainingPrefixHex: String?,
    val importExpectedMinLen: Int?,
    val companyIdFilterEnabled: Boolean,
    val companyIdValue: Int,
    val localNameFilterEnabled: Boolean,
    val localNameValue: String,
    val tempDataOffset: Int,
    val tempDataLength: Int,
    val tempSlope: Float,
    val tempOffset: Float,
    val vccDataOffset: Int,
    val vccDataLength: Int,
    val vccScale: Float?,
    val gpioDataOffset: Int,
    val gpioDataLength: Int,
    val temperatureLittleEndian: Boolean,
    val lowThresholdC: Float,
    val highThresholdC: Float,
    val unitPreference: String,
)

fun DeviceProfileEntity.toDomain(): DeviceProfile = DeviceProfile(
    deviceKey = deviceKey,
    localName = localName,
    customName = customName,
    importAdvSetId = importAdvSetId,
    importCompanyId = importCompanyId,
    importRemainingPrefixHex = importRemainingPrefixHex,
    importExpectedMinLen = importExpectedMinLen,
    companyIdFilterEnabled = companyIdFilterEnabled,
    companyIdValue = companyIdValue,
    localNameFilterEnabled = localNameFilterEnabled,
    localNameValue = localNameValue,
    tempDataOffset = tempDataOffset,
    tempDataLength = tempDataLength,
    tempSlope = tempSlope,
    tempOffset = tempOffset,
    vccDataOffset = vccDataOffset,
    vccDataLength = vccDataLength,
    vccScale = vccScale,
    gpioDataOffset = gpioDataOffset,
    gpioDataLength = gpioDataLength,
    temperatureLittleEndian = temperatureLittleEndian,
    lowThresholdC = lowThresholdC,
    highThresholdC = highThresholdC,
    unitPreference = runCatching { TemperatureUnit.valueOf(unitPreference) }.getOrDefault(TemperatureUnit.C)
)

fun DeviceProfile.toEntity(): DeviceProfileEntity = DeviceProfileEntity(
    deviceKey = deviceKey,
    localName = localName,
    customName = customName,
    importAdvSetId = importAdvSetId,
    importCompanyId = importCompanyId,
    importRemainingPrefixHex = importRemainingPrefixHex,
    importExpectedMinLen = importExpectedMinLen,
    companyIdFilterEnabled = companyIdFilterEnabled,
    companyIdValue = companyIdValue,
    localNameFilterEnabled = localNameFilterEnabled,
    localNameValue = localNameValue,
    tempDataOffset = tempDataOffset,
    tempDataLength = tempDataLength,
    tempSlope = tempSlope,
    tempOffset = tempOffset,
    vccDataOffset = vccDataOffset,
    vccDataLength = vccDataLength,
    vccScale = vccScale,
    gpioDataOffset = gpioDataOffset,
    gpioDataLength = gpioDataLength,
    temperatureLittleEndian = temperatureLittleEndian,
    lowThresholdC = lowThresholdC,
    highThresholdC = highThresholdC,
    unitPreference = unitPreference.name
)
