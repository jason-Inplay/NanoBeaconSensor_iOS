package com.inplaytech.nanobeaconthermostat.ui.dashboard

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.ble.BluetoothState
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferencesRepository
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import java.time.Instant
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.FlowPreview

data class DashboardUiState(
    val loading: Boolean = true,
    val bluetoothState: BluetoothState = BluetoothState.UNKNOWN,
    val sensors: List<DashboardSensorUi> = emptyList(),
    val nearbySensors: List<NearbySensorUi> = emptyList(),
    val scanEnabled: Boolean = true,
)

@OptIn(FlowPreview::class)
class DashboardViewModel(
    private val deviceRepository: DeviceRepository,
    private val appPreferencesRepository: AppPreferencesRepository,
    private val bleObserverManager: BLEObserverManager,
) : ViewModel() {

    private val prefs: StateFlow<AppPreferences> = appPreferencesRepository.preferences.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AppPreferences(),
    )

    val uiState: StateFlow<DashboardUiState> = combine(
        deviceRepository.addedSensors,
        deviceRepository.profiles,
        bleObserverManager.devicesSnapshot,
        bleObserverManager.bluetoothState,
        prefs,
    ) { added, profiles, live, bluetoothState, prefsValue ->
        val liveByKey = live.associateBy { it.deviceKey }
        val advBaseKeys = added
            .asSequence()
            .mapNotNull { sensor ->
                val index = sensor.deviceKey.lastIndexOf("#adv")
                if (index > 0) sensor.deviceKey.substring(0, index) else null
            }
            .toSet()
        val effectiveAdded = added.filterNot { sensor ->
            sensor.deviceKey in advBaseKeys
        }
        val list = effectiveAdded
            .mapNotNull { addedSensor ->
                val liveSensor = liveByKey[addedSensor.deviceKey]
                addedSensor.toUi(liveSensor, profiles[addedSensor.deviceKey])
            }
        val savedKeys = effectiveAdded.map { it.deviceKey }.toSet()
        val nearby = live
            .filter { it.deviceKey !in savedKeys }
            .filter { matchesNearbyFilters(it, prefsValue) }
            .map {
                NearbySensorUi(
                    deviceKey = it.deviceKey,
                    localName = it.localName,
                    macAddress = it.bluetoothAddress,
                    rssi = it.rssi,
                    lastSeen = it.lastSeen,
                )
            }
        DashboardUiState(
            loading = false,
            bluetoothState = bluetoothState,
            sensors = list,
            nearbySensors = nearby,
            scanEnabled = prefsValue.scanEnabled,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = DashboardUiState(),
    )

    init {
        viewModelScope.launch {
            combine(
                deviceRepository.addedSensors,
                deviceRepository.profiles,
                bleObserverManager.devicesSnapshot,
            ) { added, profiles, live ->
                Triple(added, profiles, live.associateBy { it.deviceKey })
            }
                .debounce(500)
                .collect { (added, profiles, liveByKey) ->
                    cacheLiveReadings(added, liveByKey, profiles)
                }
        }
    }

    fun setScanEnabled(enabled: Boolean) {
        viewModelScope.launch {
            appPreferencesRepository.setScanEnabled(enabled)
        }
    }

    fun removeSensor(deviceKey: String) {
        viewModelScope.launch {
            deviceRepository.removeSensor(deviceKey)
        }
    }

    fun addNearbySensor(deviceKey: String) {
        val nearby = uiState.value.nearbySensors.firstOrNull { it.deviceKey == deviceKey } ?: return
        viewModelScope.launch {
            deviceRepository.addSensor(
                deviceKey = nearby.deviceKey,
                localName = nearby.localName.ifBlank { nearby.macAddress ?: nearby.deviceKey },
                macAddress = nearby.macAddress,
            )
        }
    }

    private suspend fun cacheLiveReadings(
        added: List<AddedSensorEntity>,
        liveByKey: Map<String, ObservedSensor>,
        profiles: Map<String, DeviceProfile>,
    ) {
        added.forEach { sensor ->
            val live = liveByKey[sensor.deviceKey] ?: return@forEach
            val profile = profiles[sensor.deviceKey]
            val supportsTemp = (profile?.tempDataLength ?: 0) > 0
            val supportsVcc = (profile?.vccDataOffset ?: -1) >= 0
            val effectiveCustomName = profile?.customName ?: sensor.customName
            deviceRepository.updateCachedReading(
                deviceKey = sensor.deviceKey,
                localName = sensor.localName,
                customName = effectiveCustomName,
                temperatureC = if (supportsTemp) live.temperatureC else null,
                vccVoltage = if (supportsVcc) live.vccVoltage else null,
                gpioValue = live.gpioValue,
                bdMatchEndianness = live.matchedBdEndianness,
                lastSeenEpochMs = live.lastSeen.toEpochMilli(),
            )
        }
    }

    private fun AddedSensorEntity.toUi(live: ObservedSensor?, profile: DeviceProfile?): DashboardSensorUi {
        val liveLastSeen = live?.lastSeen
        val persistedLastSeen = lastSeenEpochMs?.let { Instant.ofEpochMilli(it) }
        val activeLastSeen = liveLastSeen ?: persistedLastSeen
        val connected = activeLastSeen?.let { Instant.now().epochSecond - it.epochSecond <= 10 } ?: false

        val supportsTemp = (profile?.tempDataLength ?: 0) > 0
        val supportsVcc = (profile?.vccDataOffset ?: -1) >= 0
        val currentTemp = if (supportsTemp) live?.temperatureC ?: lastTemperatureC else null
        val currentVcc = if (supportsVcc) live?.vccVoltage ?: lastVccVoltage else null
        val effectiveCustomName = profile?.customName ?: customName
        val displayName = if (effectiveCustomName.isBlank()) localName else effectiveCustomName

        return DashboardSensorUi(
            deviceKey = deviceKey,
            localName = localName,
            customName = effectiveCustomName,
            displayName = displayName,
            temperatureC = currentTemp,
            vccVoltage = currentVcc,
            gpioValue = if ((profile?.gpioDataLength ?: 0) > 0) live?.gpioValue ?: lastGpioValue else null,
            lastSeen = activeLastSeen,
            connected = connected,
            isBdProvisioned = isBDProvisioned,
        )
    }

    private fun matchesNearbyFilters(live: ObservedSensor?, prefs: AppPreferences): Boolean {
        if (prefs.filterByLocalName) {
            val expected = prefs.localNameValue.trim()
            if (expected.isNotEmpty()) {
                val localName = live?.advertisedLocalName ?: live?.localName
                if (localName?.contains(expected, ignoreCase = true) != true) return false
            }
        }
        if (prefs.filterByCompanyId) {
            val ids = live?.companyIds.orEmpty()
            if (ids.isEmpty() || !ids.contains(prefs.companyIdValue)) return false
        }
        return true
    }
}
