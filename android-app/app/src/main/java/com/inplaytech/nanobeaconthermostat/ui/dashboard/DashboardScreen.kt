package com.inplaytech.nanobeaconthermostat.ui.dashboard

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Card
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.FloatingActionButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.AlertDialog
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.outlined.Settings
import com.inplaytech.nanobeaconthermostat.ble.BluetoothState
import com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit
import com.inplaytech.nanobeaconthermostat.util.Formatters

@Composable
fun DashboardScreen(
    viewModel: DashboardViewModel,
    onAddSensor: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenDetail: (String) -> Unit,
    onOpenSensorSettings: (String) -> Unit,
    onOpenBluetoothSettings: () -> Unit,
) {
    val uiState by viewModel.uiState.collectAsState()
    var pendingRemoveKey by remember { mutableStateOf<String?>(null) }

    Scaffold(
        floatingActionButton = {
            FloatingActionButton(onClick = onAddSensor) {
                Icon(Icons.Filled.Add, contentDescription = "Add Sensor")
            }
        }
    ) { innerPadding ->
    Column(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Column {
                Text("My NanoBeacon Sensors", style = MaterialTheme.typography.headlineSmall)
                Text("Connected means detected + receiving broadcasts.", style = MaterialTheme.typography.bodySmall)
            }
            Row {
                IconButton(onClick = onOpenSettings) {
                    Icon(Icons.Outlined.Settings, contentDescription = "Settings")
                }
            }
        }

        if (uiState.bluetoothState == BluetoothState.OFF || uiState.bluetoothState == BluetoothState.UNAUTHORIZED) {
            Card(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        if (uiState.bluetoothState == BluetoothState.OFF) {
                            "Bluetooth is Off. Turn on Bluetooth to scan sensors."
                        } else {
                            "Nearby devices permission required to scan."
                        }
                    )
                    TextButton(onClick = onOpenBluetoothSettings) { Text("Turn on Bluetooth") }
                }
            }
        }
        if (uiState.bluetoothState == BluetoothState.UNAVAILABLE) {
            Card(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                Column(modifier = Modifier.padding(12.dp)) {
                    Text("Bluetooth LE is unsupported on this device.")
                }
            }
        }

        LazyColumn(modifier = Modifier.fillMaxSize()) {
            if (uiState.sensors.isEmpty()) {
                item {
                    Card(modifier = Modifier.padding(16.dp)) {
                        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("No sensors added yet", style = MaterialTheme.typography.titleMedium)
                            Text("Tap Add Sensor to scan for nearby IN120 devices.")
                        }
                    }
                }
            }
            items(uiState.sensors, key = { it.deviceKey }) { sensor ->
                ElevatedCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 8.dp),
                    onClick = { onOpenDetail(sensor.deviceKey) }
                ) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(sensor.displayName, style = MaterialTheme.typography.titleMedium)
                        Text(sensor.localName, style = MaterialTheme.typography.bodySmall)
                        Text(
                            "Temperature: ${sensor.temperatureC?.let { Formatters.temperature(it, TemperatureUnit.C) } ?: "N/A"}",
                            style = MaterialTheme.typography.bodyLarge
                        )
                        Text(if (sensor.connected) "Connected" else "Not in range")
                        Text("Last update: ${Formatters.secondsAgo(sensor.lastSeen)}")
                        if (sensor.vccVoltage != null) {
                            Text("VCC: ${Formatters.volts(sensor.vccVoltage)}")
                        }
                        if (sensor.gpioValue != null) {
                            Text("GPIO: ${if (sensor.gpioValue != 0) "HIGH" else "LOW"}")
                        }
                        Row {
                            TextButton(onClick = { onOpenSensorSettings(sensor.deviceKey) }) { Text("Settings") }
                            TextButton(onClick = { pendingRemoveKey = sensor.deviceKey }) { Text("Remove") }
                        }
                    }
                }
            }
            item {
                Card(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Nearby devices", style = MaterialTheme.typography.titleMedium)
                        if (uiState.nearbySensors.isEmpty()) {
                            Text("No nearby unsaved devices right now.")
                        }
                    }
                }
            }
            items(uiState.nearbySensors, key = { it.deviceKey }) { nearby ->
                ElevatedCard(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 6.dp)
                ) {
                    Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(nearby.localName, style = MaterialTheme.typography.titleMedium)
                        Text("MAC: ${nearby.macAddress ?: "—"}", style = MaterialTheme.typography.bodySmall)
                        Text("RSSI: ${Formatters.signal(nearby.rssi)} • ${Formatters.secondsAgo(nearby.lastSeen)}", style = MaterialTheme.typography.bodySmall)
                        Row {
                            TextButton(onClick = { viewModel.addNearbySensor(nearby.deviceKey) }) { Text("Add") }
                        }
                    }
                }
            }
        }
    }
    }
    if (pendingRemoveKey != null) {
        AlertDialog(
            onDismissRequest = { pendingRemoveKey = null },
            confirmButton = {
                TextButton(onClick = {
                    viewModel.removeSensor(pendingRemoveKey!!)
                    pendingRemoveKey = null
                }) { Text("Delete") }
            },
            dismissButton = { TextButton(onClick = { pendingRemoveKey = null }) { Text("Cancel") } },
            title = { Text("Delete sensor?") },
            text = { Text("This removes it from My NanoBeacon Sensors.") },
        )
    }
}
