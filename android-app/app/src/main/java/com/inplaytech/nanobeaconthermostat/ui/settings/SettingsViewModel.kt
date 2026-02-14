package com.inplaytech.nanobeaconthermostat.ui.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferencesRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class SettingsUiState(
    val prefs: AppPreferences = AppPreferences(),
)

class SettingsViewModel(
    private val appPreferencesRepository: AppPreferencesRepository,
) : ViewModel() {
    val uiState: StateFlow<SettingsUiState> = appPreferencesRepository.preferences
        .map { prefs -> SettingsUiState(prefs = prefs) }
        .stateIn(
        scope = viewModelScope,
        started = SharingStarted.WhileSubscribed(5_000),
        initialValue = SettingsUiState(),
    )

    fun setFilterByCompanyId(enabled: Boolean) {
        viewModelScope.launch { appPreferencesRepository.setFilterByCompanyId(enabled) }
    }

    fun setCompanyIdValue(value: Int) {
        viewModelScope.launch { appPreferencesRepository.setCompanyIdValue(value) }
    }

    fun setBdAddressOffsetFromCompanyId(value: Int?) {
        viewModelScope.launch { appPreferencesRepository.setBdAddressOffsetFromCompanyId(value) }
    }

    fun setBdAddressLength(value: Int) {
        viewModelScope.launch { appPreferencesRepository.setBdAddressLength(value) }
    }

    fun setFilterByLocalName(enabled: Boolean) {
        viewModelScope.launch { appPreferencesRepository.setFilterByLocalName(enabled) }
    }

    fun setLocalNameValue(value: String) {
        viewModelScope.launch { appPreferencesRepository.setLocalNameValue(value) }
    }

    fun setScanEnabled(enabled: Boolean) {
        viewModelScope.launch { appPreferencesRepository.setScanEnabled(enabled) }
    }
}
