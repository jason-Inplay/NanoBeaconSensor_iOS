package com.inplaytech.nanobeaconthermostat.ui.addsensor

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
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.inplaytech.nanobeaconthermostat.ble.BluetoothState
import com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit
import com.inplaytech.nanobeaconthermostat.util.Formatters
import java.time.Instant

@Composable
fun AddSensorScreen(
    viewModel: AddSensorViewModel,
    onBack: () -> Unit,
    onOpenBluetoothSettings: () -> Unit,
) {
    val uiState by viewModel.uiState.collectAsState()

    Column(modifier = Modifier.fillMaxSize()) {
        Row(modifier = Modifier.fillMaxWidth().padding(16.dp), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("Scanning for IN120 devices...", style = MaterialTheme.typography.titleLarge)
            TextButton(onClick = onBack) { Text("Done") }
        }
        LinearProgressIndicator(modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp))

        Card(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
            Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                    Text("Filter by Company ID")
                    Switch(checked = uiState.filterByCompanyId, onCheckedChange = viewModel::setFilterByCompanyId)
                }
                OutlinedTextField(value = uiState.companyIdText, onValueChange = {
                    viewModel.setCompanyIdInput(it)
                }, label = { Text("Company ID (hex)") }, isError = uiState.companyIdInvalid)
                Text(
                    if (uiState.companyIdInvalid) {
                        "Invalid company id"
                    } else {
                        "Company ID supports 0x0505 or 0505"
                    },
                    style = MaterialTheme.typography.bodySmall,
                    color = if (uiState.companyIdInvalid) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.onSurfaceVariant
                )
                Row(horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                    Text("Filter by BLE local name")
                    Switch(checked = uiState.filterByLocalName, onCheckedChange = viewModel::setFilterByLocalName)
                }
                OutlinedTextField(value = uiState.localNameText, onValueChange = {
                    viewModel.setLocalName(it)
                }, label = { Text("Local name") })
            }
        }

        OutlinedTextField(
            value = uiState.searchQuery,
            onValueChange = viewModel::setSearchQuery,
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp),
            label = { Text("Search by name") },
        )

        if (uiState.bluetoothState == BluetoothState.OFF || uiState.bluetoothState == BluetoothState.UNAUTHORIZED) {
            Card(modifier = Modifier.padding(16.dp)) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        if (uiState.bluetoothState == BluetoothState.OFF) {
                            "Bluetooth is Off. Turn on Bluetooth to scan labels."
                        } else {
                            "Nearby broadcasts permission required to scan."
                        }
                    )
                    TextButton(onClick = onOpenBluetoothSettings) { Text("Turn on Bluetooth") }
                }
            }
        }

        if (uiState.rows.isEmpty()) {
            Card(modifier = Modifier.padding(16.dp)) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("No IN120 device found", style = MaterialTheme.typography.titleMedium)
                    Text("This app scans IN120 BLE advertisements and does not pair or connect.")
                    if (uiState.timedOut) {
                        Button(onClick = viewModel::retry) { Text("Retry") }
                        TextButton(onClick = {}) { Text("Troubleshooting") }
                    }
                }
            }
        } else {
            LazyColumn {
                items(uiState.rows, key = { it.deviceKey }) { row ->
                    Card(modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp)) {
                        Row(modifier = Modifier.padding(12.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text(row.localName, style = MaterialTheme.typography.titleMedium)
                                Text("Signal: ${Formatters.signal(row.rssi)}")
                                Text("Last seen: ${Instant.now().epochSecond - row.lastSeenEpochSec}s ago")
                                Text("Temp: ${Formatters.temperature(row.temperatureC, TemperatureUnit.C)}")
                                Text("VCC: ${Formatters.volts(row.vccVoltage)}")
                            }
                            Button(onClick = { viewModel.addSensor(row) }, enabled = !row.isAdded) {
                                Text(if (row.isAdded) "Added" else "Add")
                            }
                        }
                    }
                }
            }
        }
    }
}
