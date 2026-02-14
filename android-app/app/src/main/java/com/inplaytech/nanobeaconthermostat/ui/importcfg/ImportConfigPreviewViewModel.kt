package com.inplaytech.nanobeaconthermostat.ui.importcfg

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.ble.BLEObserverManager
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.data.repository.ImportConfigSessionRepository
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvertisementParser
import com.inplaytech.nanobeaconthermostat.domain.parser.ImportedCfgSpec
import java.time.Instant
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class ImportCandidateUi(
    val deviceKey: String,
    val localName: String,
    val macAddress: String?,
    val rssi: Int,
    val lastSeenSec: Long,
    val temperatureC: Float?,
    val vccVoltage: Float?,
)

data class ImportConfigPreviewUiState(
    val spec: ImportedCfgSpec? = null,
    val searchQuery: String = "",
    val sortBySignal: Boolean = false,
    val candidates: List<ImportCandidateUi> = emptyList(),
    val selectedDeviceKey: String? = null,
)

sealed interface ImportAssignmentEvent {
    data class Success(val deviceKey: String, val message: String) : ImportAssignmentEvent
    data class Error(val message: String) : ImportAssignmentEvent
}

class ImportConfigPreviewViewModel(
    private val deviceRepository: DeviceRepository,
    private val bleObserverManager: BLEObserverManager,
    sessionRepository: ImportConfigSessionRepository,
) : ViewModel() {
    private data class Controls(
        val search: String = "",
        val sortBySignal: Boolean = false,
        val selected: String? = null,
    )

    private val controls = MutableStateFlow(Controls())
    private val eventsChannel = Channel<ImportAssignmentEvent>(capacity = Channel.BUFFERED)
    val events = eventsChannel.receiveAsFlow()

    val uiState: StateFlow<ImportConfigPreviewUiState> = combine(
        sessionRepository.spec,
        bleObserverManager.qrDevicesSnapshot,
        controls,
    ) { spec, devices, ctl ->
        if (spec == null) return@combine ImportConfigPreviewUiState()
        val query = ctl.search
        val sortSignal = ctl.sortBySignal
        val selectedKey = ctl.selected

        val now = Instant.now().epochSecond
        val filtered = devices
            .filter { now - it.lastSeen.epochSecond <= 10 }
            .filter { matchesManufacturerPrefix(it, spec) }
            .filter { matchesIdentity(it, spec) }
            .filter { query.isBlank() || it.localName.contains(query, ignoreCase = true) }
            .distinctBy { it.deviceKey }
            .let { list ->
                if (sortSignal) list.sortedByDescending { it.rssi } else list.sortedByDescending { it.lastSeen }
            }

        val candidates = filtered.map {
            val parsed = parseWithImportedSpec(it, spec)
            ImportCandidateUi(
                deviceKey = it.deviceKey,
                localName = it.localName,
                macAddress = it.bluetoothAddress,
                rssi = it.rssi,
                lastSeenSec = now - it.lastSeen.epochSecond,
                temperatureC = parsed?.temperatureC,
                vccVoltage = parsed?.vccVoltage,
            )
        }
        val resolvedSelected = when {
            selectedKey != null && candidates.any { it.deviceKey == selectedKey } -> selectedKey
            candidates.size == 1 -> candidates.first().deviceKey
            else -> null
        }

        ImportConfigPreviewUiState(
            spec = spec,
            searchQuery = query,
            sortBySignal = sortSignal,
            candidates = candidates,
            selectedDeviceKey = resolvedSelected,
        )
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = ImportConfigPreviewUiState(),
    )

    fun onSearch(value: String) {
        controls.update { it.copy(search = value) }
    }

    fun setSortBySignal(enabled: Boolean) {
        controls.update { it.copy(sortBySignal = enabled) }
    }

    fun selectDevice(deviceKey: String) {
        controls.update { it.copy(selected = deviceKey) }
    }

    fun assignSelectedAndAddIfNeeded() {
        val state = uiState.value
        val key = state.selectedDeviceKey
        if (key.isNullOrBlank()) {
            viewModelScope.launch { eventsChannel.send(ImportAssignmentEvent.Error("Assignment failed: no device selected")) }
            return
        }
        val spec = state.spec
        if (spec == null) {
            viewModelScope.launch { eventsChannel.send(ImportAssignmentEvent.Error("Assignment failed: no config loaded")) }
            return
        }
        if (spec.advProfiles.isEmpty() && spec.companyId == null) {
            viewModelScope.launch { eventsChannel.send(ImportAssignmentEvent.Error("Assignment failed: invalid cfg profile")) }
            return
        }
        val row = state.candidates.firstOrNull { it.deviceKey == key }
        if (row == null) {
            viewModelScope.launch { eventsChannel.send(ImportAssignmentEvent.Error("Assignment failed: selected device not available")) }
            return
        }
        viewModelScope.launch {
            runCatching {
                deviceRepository.assignImportedConfigToSensor(
                    baseDeviceKey = key,
                    localName = row.localName,
                    spec = spec,
                    macAddress = row.macAddress,
                )
            }.onSuccess { result ->
                val primaryKey = result.deviceKeys.firstOrNull().orEmpty()
                val macText = row.macAddress ?: "Unknown MAC"
                val message = if (result.updatedExisting) {
                    "Updated assignment: $macText / ${spec.fileName}"
                } else {
                    "Assignment successful: $macText / ${spec.fileName}"
                }
                eventsChannel.send(ImportAssignmentEvent.Success(primaryKey, message))
            }.onFailure { err ->
                eventsChannel.send(ImportAssignmentEvent.Error("Assignment failed: ${err.message ?: "unknown error"}"))
            }
        }
    }

    private fun matchesIdentity(sensor: ObservedSensor, spec: ImportedCfgSpec): Boolean {
        return when (spec.localNameType) {
            "UTF-8" -> {
                val expected = spec.expectedLocalNameDescription
                if (expected.equals("From advertisement (UTF-8)", ignoreCase = true)) true
                else sensor.localName.equals(expected, ignoreCase = true) || sensor.localName.startsWith(expected, ignoreCase = true)
            }
            else -> true
        }
    }

    private fun matchesManufacturerPrefix(sensor: ObservedSensor, spec: ImportedCfgSpec): Boolean {
        val companyId = sensor.companyId ?: return false
        val manufacturerPayload = sensor.manufacturerData.drop(2).toByteArray()
        val profiles = spec.advProfiles
        return if (profiles.isEmpty()) {
            AdvertisementParser.matchesImportedSpec(companyId, manufacturerPayload, spec)
        } else {
            profiles.any { AdvertisementParser.matchesAdvProfile(companyId, manufacturerPayload, it) }
        }
    }

    private fun parseWithImportedSpec(sensor: ObservedSensor, spec: ImportedCfgSpec): AdvertisementParser.ParseResult? {
        val companyId = sensor.companyId ?: return null
        val payload = sensor.manufacturerData.drop(2).toByteArray()
        val matchedAdv = resolveMatchedAdvProfile(companyId, payload, spec) ?: return null
        val profile = DeviceProfile(
            deviceKey = sensor.deviceKey,
            localName = sensor.localName,
            tempDataOffset = (matchedAdv.tempOffset ?: 0) + matchedAdv.payloadDataOffset,
            tempDataLength = matchedAdv.tempLength ?: 0,
            tempSlope = spec.tempUnit ?: 1f,
            tempOffset = 0f,
            vccDataOffset = (matchedAdv.vccOffset ?: 0) + matchedAdv.payloadDataOffset,
            vccDataLength = matchedAdv.vccLength ?: 0,
            vccScale = spec.vccUnit,
            gpioDataOffset = if (matchedAdv.gpioOffset != null) matchedAdv.gpioOffset + matchedAdv.payloadDataOffset else -1,
            gpioDataLength = matchedAdv.gpioLength ?: 0,
        )
        return AdvertisementParser.parse(companyId, payload, profile)
    }

    private fun resolveMatchedAdvProfile(companyId: Int, payload: ByteArray, spec: ImportedCfgSpec): AdvProfile? {
        val candidates = spec.advProfiles
        if (candidates.isEmpty()) {
            return if (AdvertisementParser.matchesImportedSpec(companyId, payload, spec)) {
                AdvProfile(
                    advSetId = 0,
                    prefixHex = spec.prefixHex,
                    companyId = spec.companyId ?: companyId,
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
            } else {
                null
            }
        }
        return candidates.filter { AdvertisementParser.matchesAdvProfile(companyId, payload, it) }
            .sortedWith(
                compareByDescending<AdvProfile> { it.remainingPrefix.size }
                    .thenBy { if (it.expectedMinLen == null) Int.MAX_VALUE else kotlin.math.abs(it.expectedMinLen - payload.size) }
                    .thenBy { if (it.advSetId == 0) 0 else 1 }
                    .thenBy { it.advSetId }
            )
            .firstOrNull()
    }
}
