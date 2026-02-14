package com.inplaytech.nanobeaconthermostat.ui.detail

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.data.local.TemperatureLogEntity
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import java.time.Instant
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update

enum class HistoryWindow {
    ONE_HOUR,
    TWENTY_FOUR_HOURS,
    SEVEN_DAYS,
}

data class DeviceDetailUiState(
    val deviceKey: String,
    val profile: DeviceProfile? = null,
    val localName: String = "",
    val advertisedLocalName: String = "",
    val bluetoothAddress: String? = null,
    val companyIds: Set<Int> = emptySet(),
    val rawAdvHex: String? = null,
    val manufacturerDataSummary: String? = null,
    val customName: String = "",
    val temperatureC: Float? = null,
    val vccVoltage: Float? = null,
    val gpioValue: Int? = null,
    val lastSeenEpochSec: Long? = null,
    val connected: Boolean = false,
    val supportsTemperature: Boolean = true,
    val lowThresholdC: Float = 18f,
    val highThresholdC: Float = 28f,
    val thresholdStatus: String = "Normal",
    val history: List<TemperatureLogEntity> = emptyList(),
    val historyWindow: HistoryWindow = HistoryWindow.ONE_HOUR,
)

class DeviceDetailViewModel(
    private val deviceKey: String,
    private val deviceRepository: DeviceRepository,
    bleObserverManager: BLEObserverManager,
) : ViewModel() {
    private val historyWindow = MutableStateFlow(HistoryWindow.ONE_HOUR)

    val uiState: StateFlow<DeviceDetailUiState> = combine(
        deviceRepository.profiles.map { it[deviceKey] },
        deviceRepository.addedSensors.map { list -> list.find { it.deviceKey == deviceKey } },
        bleObserverManager.devicesSnapshot.map { list -> list.find { it.deviceKey == deviceKey } },
        deviceRepository.observeTemperatureHistory(deviceKey),
        historyWindow,
    ) { profile: DeviceProfile?, added: AddedSensorEntity?, live: ObservedSensor?, history: List<TemperatureLogEntity>, window: HistoryWindow ->
        val localName = profile?.localName ?: added?.localName ?: live?.localName.orEmpty()
        val advertisedName = live?.localName ?: added?.expectedLocalName ?: added?.localName ?: "Unknown"
        val bluetoothAddress = live?.bluetoothAddress ?: added?.macAddress
        val customName = profile?.customName.orEmpty()
        val lastSeen = live?.lastSeen?.epochSecond ?: added?.lastSeenEpochMs?.let { Instant.ofEpochMilli(it).epochSecond }
        val connected = lastSeen?.let { java.time.Instant.now().epochSecond - it <= 10 } ?: false
        val supportsTemp = (profile?.tempDataLength ?: added?.tempDataLength ?: 0) > 0
        val lowThreshold = profile?.lowThresholdC ?: 18f
        val highThreshold = profile?.highThresholdC ?: 28f
        val currentTemp = if (supportsTemp) live?.temperatureC ?: added?.lastTemperatureC else null
        val thresholdStatus = when {
            currentTemp == null -> "N/A"
            currentTemp < lowThreshold -> "Too Low"
            currentTemp > highThreshold -> "Too High"
            else -> "Normal"
        }
        val nowMs = Instant.now().toEpochMilli()
        val cutoff = HistoryWindowing.cutoffEpochMs(window, nowMs)
        val filteredHistory = history.filter { it.timestampEpochMs >= cutoff }
        DeviceDetailUiState(
            deviceKey = deviceKey,
            profile = profile,
            localName = localName,
            advertisedLocalName = advertisedName,
            bluetoothAddress = bluetoothAddress,
            companyIds = live?.companyIds.orEmpty(),
            rawAdvHex = live?.rawAdvHex,
            manufacturerDataSummary = live?.manufacturerDataSummary,
            customName = customName,
            temperatureC = currentTemp,
            vccVoltage = live?.vccVoltage ?: added?.lastVccVoltage,
            gpioValue = live?.gpioValue ?: added?.lastGpioValue,
            lastSeenEpochSec = lastSeen,
            connected = connected,
            supportsTemperature = supportsTemp,
            lowThresholdC = lowThreshold,
            highThresholdC = highThreshold,
            thresholdStatus = thresholdStatus,
            history = filteredHistory,
            historyWindow = window,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = DeviceDetailUiState(deviceKey = deviceKey),
    )

    fun setHistoryWindow(window: HistoryWindow) {
        historyWindow.update { window }
    }
}
