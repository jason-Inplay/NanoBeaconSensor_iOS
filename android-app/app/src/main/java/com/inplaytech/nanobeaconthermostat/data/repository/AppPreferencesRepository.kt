package com.inplaytech.nanobeaconthermostat.data.repository

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.appPreferences by preferencesDataStore(name = "app_preferences")

data class AppPreferences(
    val onboardingCompleted: Boolean = false,
    val scanEnabled: Boolean = true,
    val filterByCompanyId: Boolean = true,
    val companyIdValue: Int = 0x0505,
    val bdAddressOffsetFromCompanyId: Int? = null,
    val bdAddressLength: Int = 6,
    val filterByLocalName: Boolean = false,
    val localNameValue: String = "",
)

class AppPreferencesRepository(private val context: Context) {
    private object Keys {
        val ONBOARDING_COMPLETED = booleanPreferencesKey("onboarding_completed")
        val SCAN_ENABLED = booleanPreferencesKey("scan_enabled")
        val FILTER_BY_COMPANY_ID = booleanPreferencesKey("filter_by_company_id")
        val COMPANY_ID_VALUE = intPreferencesKey("company_id_value")
        val BD_ADDRESS_OFFSET_FROM_COMPANY_ID = intPreferencesKey("bd_address_offset_from_company_id")
        val BD_ADDRESS_LENGTH = intPreferencesKey("bd_address_length")
        val FILTER_BY_LOCAL_NAME = booleanPreferencesKey("filter_by_local_name")
        val LOCAL_NAME_VALUE = androidx.datastore.preferences.core.stringPreferencesKey("local_name_value")
    }

    val preferences: Flow<AppPreferences> = context.appPreferences.data.map { prefs ->
        AppPreferences(
            onboardingCompleted = prefs[Keys.ONBOARDING_COMPLETED] ?: false,
            scanEnabled = prefs[Keys.SCAN_ENABLED] ?: true,
            filterByCompanyId = prefs[Keys.FILTER_BY_COMPANY_ID] ?: true,
            companyIdValue = prefs[Keys.COMPANY_ID_VALUE] ?: 0x0505,
            bdAddressOffsetFromCompanyId = prefs[Keys.BD_ADDRESS_OFFSET_FROM_COMPANY_ID],
            bdAddressLength = prefs[Keys.BD_ADDRESS_LENGTH] ?: 6,
            filterByLocalName = prefs[Keys.FILTER_BY_LOCAL_NAME] ?: false,
            localNameValue = prefs[Keys.LOCAL_NAME_VALUE] ?: "",
        )
    }

    suspend fun setOnboardingCompleted(value: Boolean) {
        context.appPreferences.edit { it[Keys.ONBOARDING_COMPLETED] = value }
    }

    suspend fun setScanEnabled(value: Boolean) {
        context.appPreferences.edit { it[Keys.SCAN_ENABLED] = value }
    }

    suspend fun setFilterByCompanyId(enabled: Boolean) {
        context.appPreferences.edit { it[Keys.FILTER_BY_COMPANY_ID] = enabled }
    }

    suspend fun setCompanyIdValue(value: Int) {
        context.appPreferences.edit { it[Keys.COMPANY_ID_VALUE] = value }
    }

    suspend fun setBdAddressOffsetFromCompanyId(value: Int?) {
        context.appPreferences.edit { prefs ->
            if (value == null) {
                prefs.remove(Keys.BD_ADDRESS_OFFSET_FROM_COMPANY_ID)
            } else {
                prefs[Keys.BD_ADDRESS_OFFSET_FROM_COMPANY_ID] = value
            }
        }
    }

    suspend fun setBdAddressLength(value: Int) {
        context.appPreferences.edit { it[Keys.BD_ADDRESS_LENGTH] = value }
    }

    suspend fun setFilterByLocalName(enabled: Boolean) {
        context.appPreferences.edit { it[Keys.FILTER_BY_LOCAL_NAME] = enabled }
    }

    suspend fun setLocalNameValue(value: String) {
        context.appPreferences.edit { it[Keys.LOCAL_NAME_VALUE] = value }
    }
}
