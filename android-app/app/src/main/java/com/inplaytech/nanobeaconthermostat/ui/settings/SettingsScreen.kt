package com.inplaytech.nanobeaconthermostat.ui.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable
fun SettingsScreen(
    viewModel: SettingsViewModel,
    onOpenAbout: () -> Unit,
    onAddByQr: () -> Unit,
    onImportCfg: () -> Unit,
) {
    val uiState by viewModel.uiState.collectAsState()
    var companyIdInput by remember { mutableStateOf(uiState.prefs.companyIdValue.toString(16).uppercase()) }
    var companyIdError by remember { mutableStateOf<String?>(null) }
    var localNameInput by remember { mutableStateOf(uiState.prefs.localNameValue) }

    LaunchedEffect(uiState.prefs.localNameValue) {
        if (localNameInput != uiState.prefs.localNameValue) {
            localNameInput = uiState.prefs.localNameValue
        }
    }

    Scaffold { innerPadding ->
    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .padding(innerPadding)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Text("Settings", style = MaterialTheme.typography.headlineSmall)
        }
        item {
            Card {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("IN120 sensors broadcast temperature via BLE advertisements (Tx-only). The app does not pair or connect.")
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("Scan enabled")
                        Switch(checked = uiState.prefs.scanEnabled, onCheckedChange = viewModel::setScanEnabled)
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("Filter by Company ID")
                        Switch(checked = uiState.prefs.filterByCompanyId, onCheckedChange = viewModel::setFilterByCompanyId)
                    }
                    OutlinedTextField(
                        value = companyIdInput,
                        onValueChange = {
                            companyIdInput = it
                            companyIdError = null
                        },
                        label = { Text("Company ID (hex)") },
                        isError = companyIdError != null,
                    )
                    if (companyIdError != null) {
                        Text(companyIdError!!, color = MaterialTheme.colorScheme.error)
                    }
                    Button(onClick = {
                        val parsed = CompanyIdInputParser.parse(companyIdInput)
                        if (parsed == null) {
                            companyIdError = "Invalid company ID. Use hex (0505 or 0x0505) or decimal."
                        } else {
                            viewModel.setCompanyIdValue(parsed)
                            companyIdInput = parsed.toString(16).uppercase().padStart(4, '0')
                            companyIdError = null
                        }
                    }) { Text("Apply Company ID") }
                    Text("Only manufacturer data starting with this Company ID are shown in normal scan flows.")
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("Filter by BLE Local Name")
                        Switch(checked = uiState.prefs.filterByLocalName, onCheckedChange = viewModel::setFilterByLocalName)
                    }
                    OutlinedTextField(
                        value = localNameInput,
                        onValueChange = { localNameInput = it },
                        label = { Text("Local name") },
                    )
                    Button(onClick = { viewModel.setLocalNameValue(localNameInput) }) {
                        Text("Apply Local Name")
                    }
                }
            }
        }
        item {
            Card {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Config Import", style = MaterialTheme.typography.titleMedium)
                    Button(onClick = onImportCfg) { Text("Import IN120 Config (.cfg)") }
                    Button(onClick = onAddByQr) { Text("Add by QR") }
                }
            }
        }
        item {
            Button(onClick = onOpenAbout) { Text("About") }
        }
    }
    }
}
