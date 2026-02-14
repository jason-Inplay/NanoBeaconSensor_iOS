package com.inplaytech.nanobeaconthermostat.ui.sensorsettings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class SensorSettingsUiState(
    val profile: DeviceProfile? = null,
)

class SensorSettingsViewModel(
    private val deviceKey: String,
    private val deviceRepository: DeviceRepository,
) : ViewModel() {
    val uiState: StateFlow<SensorSettingsUiState> = deviceRepository.profiles
        .map { SensorSettingsUiState(profile = it[deviceKey]) }
        .stateIn(
            scope = viewModelScope,
            started = SharingStarted.WhileSubscribed(5_000),
            initialValue = SensorSettingsUiState(),
        )

    fun save(profile: DeviceProfile) {
        viewModelScope.launch {
            deviceRepository.updateProfile(profile)
        }
    }
}
