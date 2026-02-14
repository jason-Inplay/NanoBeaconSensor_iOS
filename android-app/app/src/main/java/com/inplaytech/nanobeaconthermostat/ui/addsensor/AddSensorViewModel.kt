package com.inplaytech.nanobeaconthermostat.ui.addsensor

import androidx.compose.runtime.mutableStateListOf
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.ble.BluetoothState
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferencesRepository
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import java.time.Instant
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class AddSensorRowUi(
    val deviceKey: String,
    val localName: String,
    val rssi: Int,
    val lastSeenEpochSec: Long,
    val temperatureC: Float?,
    val vccVoltage: Float?,
    val isAdded: Boolean,
)

data class AddSensorUiState(
    val rows: List<AddSensorRowUi> = emptyList(),
    val bluetoothState: BluetoothState = BluetoothState.UNKNOWN,
    val loading: Boolean = true,
    val searchQuery: String = "",
    val timedOut: Boolean = false,
    val companyIdInvalid: Boolean = false,
    val filterByCompanyId: Boolean = true,
    val companyIdText: String = "0505",
    val filterByLocalName: Boolean = false,
    val localNameText: String = "",
)

class AddSensorViewModel(
    private val deviceRepository: DeviceRepository,
    private val appPreferencesRepository: AppPreferencesRepository,
    private val bleObserverManager: BLEObserverManager,
) : ViewModel() {

    private val frozenOrder = mutableStateListOf<String>()
    private val searchQuery = MutableStateFlow("")
    private val companyIdInvalid = MutableStateFlow(false)
    private val openedAtEpochSec = Instant.now().epochSecond

    private val prefs: StateFlow<AppPreferences> = appPreferencesRepository.preferences.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AppPreferences(),
    )
    private val prefsWithValidation = combine(prefs, companyIdInvalid) { p, invalid -> p to invalid }

    val uiState: StateFlow<AddSensorUiState> = combine(
        bleObserverManager.devicesSnapshot,
        deviceRepository.addedSensors,
        bleObserverManager.bluetoothState,
        searchQuery,
        prefsWithValidation,
    ) { live, addedSensors, bluetooth, query, prefsState ->
        val prefsValue = prefsState.first
        val companyInvalid = prefsState.second
        val addedSet = addedSensors.map(AddedSensorEntity::deviceKey).toSet()
        val liveByKey = live.associateBy { it.deviceKey }

        live.forEach { sensor ->
            if (!frozenOrder.contains(sensor.deviceKey)) {
                frozenOrder.add(sensor.deviceKey)
            }
        }
        frozenOrder.removeAll { key -> key !in liveByKey.keys }

        val filtered = frozenOrder.mapNotNull { key ->
            val sensor = liveByKey[key] ?: return@mapNotNull null
            if (!matchesFilters(sensor, query, prefsValue, companyInvalid)) {
                return@mapNotNull null
            }
            AddSensorRowUi(
                deviceKey = sensor.deviceKey,
                localName = sensor.localName,
                rssi = sensor.rssi,
                lastSeenEpochSec = sensor.lastSeen.epochSecond,
                temperatureC = sensor.temperatureC,
                vccVoltage = sensor.vccVoltage,
                isAdded = key in addedSet,
            )
        }
        val elapsed = Instant.now().epochSecond - openedAtEpochSec
        val timedOut = elapsed >= 12 && filtered.isEmpty()

        AddSensorUiState(
            rows = filtered,
            bluetoothState = bluetooth,
            loading = false,
            searchQuery = query,
            timedOut = timedOut,
            companyIdInvalid = companyInvalid,
            filterByCompanyId = prefsValue.filterByCompanyId,
            companyIdText = prefsValue.companyIdValue.toString(16).uppercase().padStart(4, '0'),
            filterByLocalName = prefsValue.filterByLocalName,
            localNameText = prefsValue.localNameValue,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AddSensorUiState(),
    )

    fun addSensor(row: AddSensorRowUi) {
        viewModelScope.launch {
            deviceRepository.addSensor(deviceKey = row.deviceKey, localName = row.localName)
        }
    }

    fun setFilterByCompanyId(enabled: Boolean) {
        viewModelScope.launch { appPreferencesRepository.setFilterByCompanyId(enabled) }
    }

    fun setCompanyIdValue(value: Int) {
        viewModelScope.launch { appPreferencesRepository.setCompanyIdValue(value) }
    }

    fun setCompanyIdInput(value: String) {
        val parsed = com.inplaytech.nanobeaconthermostat.ui.settings.CompanyIdInputParser.parse(value)
        val invalid = value.isNotBlank() && parsed == null
        companyIdInvalid.update { invalid }
        if (parsed != null) {
            viewModelScope.launch { appPreferencesRepository.setCompanyIdValue(parsed) }
        }
    }

    fun setFilterByLocalName(enabled: Boolean) {
        viewModelScope.launch { appPreferencesRepository.setFilterByLocalName(enabled) }
    }

    fun setLocalName(value: String) {
        viewModelScope.launch { appPreferencesRepository.setLocalNameValue(value) }
    }

    fun setSearchQuery(value: String) {
        searchQuery.update { value }
    }

    fun retry() {
        bleObserverManager.clearDevices()
    }

    private fun matchesFilters(
        sensor: com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor,
        query: String,
        prefs: AppPreferences,
        companyIdInvalidInput: Boolean,
    ): Boolean {
        return matchesAddSensorFilters(sensor, query, prefs, companyIdInvalidInput)
    }
}

internal fun matchesAddSensorFilters(
    sensor: com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor,
    query: String,
    prefs: AppPreferences,
    companyIdInvalidInput: Boolean,
): Boolean {
    if (companyIdInvalidInput && prefs.filterByCompanyId) return false
    if (query.isNotBlank() && !sensor.localName.contains(query, ignoreCase = true)) return false
    if (prefs.filterByLocalName) {
        val expected = prefs.localNameValue.trim()
        if (expected.isNotEmpty() && sensor.advertisedLocalName?.contains(expected, ignoreCase = true) != true) {
            return false
        }
    }
    if (prefs.filterByCompanyId) {
        if (sensor.companyIds.isEmpty()) return false
        if (!sensor.companyIds.contains(prefs.companyIdValue)) return false
    }
    return true
}
