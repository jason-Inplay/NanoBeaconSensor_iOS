package com.inplaytech.nanobeaconthermostat.ui.qr

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferencesRepository
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressMatcher
import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressParser
import java.time.Instant
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class AddByQrCandidateUi(
    val localName: String,
    val rssi: Int,
    val lastSeenEpochSec: Long,
    val matchedEndianness: String,
)

data class AddByQrUiState(
    val rawInput: String = "",
    val normalizedBd: String? = null,
    val inputError: String? = null,
    val candidate: AddByQrCandidateUi? = null,
    val timeoutGuidance: Boolean = false,
)

class AddByQrViewModel(
    private val bleObserverManager: BLEObserverManager,
    private val appPreferencesRepository: AppPreferencesRepository,
    private val deviceRepository: DeviceRepository,
) : ViewModel() {
    private val input = MutableStateFlow("")
    private val openedAt = Instant.now().epochSecond

    val uiState: StateFlow<AddByQrUiState> = combine(
        input,
        bleObserverManager.qrDevicesSnapshot,
        appPreferencesRepository.preferences,
    ) { raw, devices, prefs ->
        val normalized = BdAddressParser.normalize(raw)
        val error = if (raw.isNotBlank() && normalized == null) "Expected 12 hex chars (AA:BB:CC:DD:EE:FF)." else null

        val best = normalized?.let { bd ->
            devices.mapNotNull { sensor ->
                val match = BdAddressMatcher.findMatchForExpected(sensor.manufacturerData, bd, prefs) ?: return@mapNotNull null
                Triple(sensor, bd, match.endianness)
            }.maxByOrNull { it.first.rssi }
        }
        val elapsed = Instant.now().epochSecond - openedAt

        AddByQrUiState(
            rawInput = raw,
            normalizedBd = normalized,
            inputError = error,
            candidate = best?.let { (sensor, _, endianness) ->
                AddByQrCandidateUi(
                    localName = sensor.localName,
                    rssi = sensor.rssi,
                    lastSeenEpochSec = sensor.lastSeen.epochSecond,
                    matchedEndianness = endianness,
                )
            },
            timeoutGuidance = elapsed >= 12 && best == null && normalized != null,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = AddByQrUiState(),
    )

    fun onInput(value: String) {
        input.update { value }
    }

    fun addSensor(onAdded: (String) -> Unit) {
        val state = uiState.value
        val normalized = state.normalizedBd ?: return
        val candidate = state.candidate
        viewModelScope.launch {
            val added = deviceRepository.addOrUpdateQrProvisionedSensor(
                localName = candidate?.localName ?: "QR Sensor",
                expectedBdAddressCanonical = normalized,
                matchedEndianness = candidate?.matchedEndianness,
            )
            onAdded(added.deviceKey)
        }
    }
}
