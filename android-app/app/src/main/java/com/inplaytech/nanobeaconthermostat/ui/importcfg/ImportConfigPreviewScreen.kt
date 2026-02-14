package com.inplaytech.nanobeaconthermostat.ui.importcfg

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.flow.collectLatest
import com.inplaytech.nanobeaconthermostat.util.Formatters

@Composable
fun ImportConfigPreviewScreen(
    viewModel: ImportConfigPreviewViewModel,
    onDone: () -> Unit,
    onAssigned: (String) -> Unit = {},
) {
    val state by viewModel.uiState.collectAsState()
    val snackbarHostState = remember { SnackbarHostState() }
    LaunchedEffect(viewModel) {
        viewModel.events.collectLatest { event ->
            when (event) {
                is ImportAssignmentEvent.Success -> {
                    snackbarHostState.showSnackbar(event.message)
                    onAssigned(event.deviceKey)
                }
                is ImportAssignmentEvent.Error -> {
                    snackbarHostState.showSnackbar(event.message)
                }
            }
        }
    }
    val spec = state.spec
    if (spec == null) {
        Column(modifier = Modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text("No imported cfg available.")
            Button(onClick = onDone) { Text("Back") }
        }
        return
    }

    Scaffold(
        snackbarHost = { SnackbarHost(hostState = snackbarHostState) }
    ) { innerPadding ->
    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(innerPadding).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Import Config Preview", style = MaterialTheme.typography.headlineSmall)
                TextButton(onClick = onDone) { Text("Done") }
            }
        }
        item {
            Card {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("File: ${spec.fileName}")
                    Text("Local Name Type: ${spec.localNameType}")
                    Text("Expected Local Name: ${spec.expectedLocalNameDescription}")
                    if (spec.formatDescription != null) Text("Format: ${spec.formatDescription}")
                    if (spec.advProfiles.isNotEmpty()) Text("Adv Sets: ${spec.advProfiles.joinToString { it.advSetId.toString() }}")
                    Text("TEMP: ${spec.tempOffset?.let { "offset ${spec.tempOffset}, len ${spec.tempLength}" } ?: "Not available"}")
                    Text("VCC: ${spec.vccOffset?.let { "offset ${spec.vccOffset}, len ${spec.vccLength}" } ?: "Not available"}")
                    Text("GPIO: ${spec.gpioOffset?.let { "offset ${spec.gpioOffset}, len ${spec.gpioLength}" } ?: "Not available"}")
                }
            }
        }
        item {
            OutlinedTextField(
                value = state.searchQuery,
                onValueChange = viewModel::onSearch,
                modifier = Modifier.fillMaxWidth(),
                label = { Text("Search nearby devices") },
            )
        }
        item {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Sort by signal")
                Switch(checked = state.sortBySignal, onCheckedChange = viewModel::setSortBySignal)
            }
        }
        if (state.candidates.isEmpty()) {
            item {
                Card {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("No matching IN120 device found nearby.")
                        Text("Ensure broadcasts are active, company ID matches settings, and rescan.")
                    }
                }
            }
        } else {
            items(state.candidates, key = { it.deviceKey }) { row ->
                Card(modifier = Modifier.fillMaxWidth().clickable { viewModel.selectDevice(row.deviceKey) }) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(row.localName, style = MaterialTheme.typography.titleMedium)
                        Text("RSSI: ${row.rssi}")
                        Text("Last seen: ${row.lastSeenSec}s")
                        if (row.temperatureC != null) Text("Temp: ${Formatters.temperature(row.temperatureC, com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit.C)}")
                        if (row.vccVoltage != null) Text("VCC: ${Formatters.volts(row.vccVoltage)}")
                        if (state.selectedDeviceKey == row.deviceKey) Text("Selected")
                    }
                }
            }
        }
        item {
            Button(
                onClick = {
                    viewModel.assignSelectedAndAddIfNeeded()
                },
                enabled = state.selectedDeviceKey != null,
            ) {
                Text("Assign to Device")
            }
        }
    }
    }
}
