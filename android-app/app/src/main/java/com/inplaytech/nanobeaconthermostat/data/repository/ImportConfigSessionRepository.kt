package com.inplaytech.nanobeaconthermostat.data.repository

import com.inplaytech.nanobeaconthermostat.domain.parser.ImportedCfgSpec
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

class ImportConfigSessionRepository {
    private val _spec = MutableStateFlow<ImportedCfgSpec?>(null)
    val spec: StateFlow<ImportedCfgSpec?> = _spec.asStateFlow()

    fun setSpec(value: ImportedCfgSpec) {
        _spec.value = value
    }
}
