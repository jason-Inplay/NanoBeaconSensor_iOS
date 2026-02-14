package com.inplaytech.nanobeaconthermostat.ui.sensorsettings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SensorSettingsScreen(viewModel: SensorSettingsViewModel, onDone: () -> Unit) {
    val state by viewModel.uiState.collectAsState()
    val profile = state.profile

    var loadedDeviceKey by remember { mutableStateOf<String?>(null) }
    var customName by remember { mutableStateOf("") }
    var lowThreshold by remember { mutableStateOf("") }
    var highThreshold by remember { mutableStateOf("") }
    var tempOffset by remember { mutableStateOf("") }
    var tempLength by remember { mutableStateOf("") }
    var tempSlope by remember { mutableStateOf("") }
    var tempBias by remember { mutableStateOf("") }
    var vccOffset by remember { mutableStateOf("") }
    var vccLength by remember { mutableStateOf("") }
    var gpioOffset by remember { mutableStateOf("") }
    var gpioLength by remember { mutableStateOf("") }

    LaunchedEffect(profile?.deviceKey) {
        val active = profile ?: return@LaunchedEffect
        if (loadedDeviceKey != active.deviceKey) {
            loadedDeviceKey = active.deviceKey
            customName = active.customName
            lowThreshold = active.lowThresholdC.toString()
            highThreshold = active.highThresholdC.toString()
            tempOffset = active.tempDataOffset.toString()
            tempLength = active.tempDataLength.toString()
            tempSlope = active.tempSlope.toString()
            tempBias = active.tempOffset.toString()
            vccOffset = active.vccDataOffset.toString()
            vccLength = active.vccDataLength.toString()
            gpioOffset = active.gpioDataOffset.toString()
            gpioLength = active.gpioDataLength.toString()
        }
    }
    val saveAndExit: () -> Unit = {
        profile?.let { activeProfile ->
            viewModel.save(
                activeProfile.copy(
                    customName = customName.trim(),
                    lowThresholdC = lowThreshold.toFloatOrNull() ?: activeProfile.lowThresholdC,
                    highThresholdC = highThreshold.toFloatOrNull() ?: activeProfile.highThresholdC,
                    tempDataOffset = tempOffset.toIntOrNull() ?: activeProfile.tempDataOffset,
                    tempDataLength = tempLength.toIntOrNull() ?: activeProfile.tempDataLength,
                    tempSlope = tempSlope.toFloatOrNull() ?: activeProfile.tempSlope,
                    tempOffset = tempBias.toFloatOrNull() ?: activeProfile.tempOffset,
                    vccDataOffset = vccOffset.toIntOrNull() ?: activeProfile.vccDataOffset,
                    vccDataLength = vccLength.toIntOrNull() ?: activeProfile.vccDataLength,
                    gpioDataOffset = gpioOffset.toIntOrNull() ?: activeProfile.gpioDataOffset,
                    gpioDataLength = gpioLength.toIntOrNull() ?: activeProfile.gpioDataLength,
                )
            )
            onDone()
        }
    }

    Scaffold(
        contentWindowInsets = WindowInsets.navigationBars,
        topBar = {
            TopAppBar(
                title = { Text("Sensor Settings") },
                actions = {
                    TextButton(onClick = saveAndExit) { Text("Done") }
                },
                windowInsets = WindowInsets.statusBars,
            )
        }
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .windowInsetsPadding(WindowInsets.navigationBars)
                .padding(16.dp)
                .verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            if (profile == null) {
                Text("Loading sensor settings…")
                return@Column
            }

            Text("Sensor Name", style = MaterialTheme.typography.titleMedium)
            OutlinedTextField(
                value = customName,
                onValueChange = { customName = it },
                label = { Text("Sensor name") },
                supportingText = { Text("This name is shown on dashboard and detail.") },
                modifier = Modifier.fillMaxWidth(),
            )

            Text("Thresholds", style = MaterialTheme.typography.titleMedium)
            OutlinedTextField(value = lowThreshold, onValueChange = { lowThreshold = it }, label = { Text("Too Low (°C)") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = highThreshold, onValueChange = { highThreshold = it }, label = { Text("Too High (°C)") }, modifier = Modifier.fillMaxWidth())

            Text("Per-device parsing", style = MaterialTheme.typography.titleMedium)
            OutlinedTextField(value = tempOffset, onValueChange = { tempOffset = it }, label = { Text("Temp Data Offset") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = tempLength, onValueChange = { tempLength = it }, label = { Text("Temp Data Length") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = tempSlope, onValueChange = { tempSlope = it }, label = { Text("Temp Data Slope") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = tempBias, onValueChange = { tempBias = it }, label = { Text("Temp Offset") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = vccOffset, onValueChange = { vccOffset = it }, label = { Text("VCC Data Offset") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = vccLength, onValueChange = { vccLength = it }, label = { Text("VCC Data Length") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = gpioOffset, onValueChange = { gpioOffset = it }, label = { Text("GPIO Data Offset") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = gpioLength, onValueChange = { gpioLength = it }, label = { Text("GPIO Data Length") }, modifier = Modifier.fillMaxWidth())

            Button(
                onClick = saveAndExit,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text("Save")
            }
        }
    }
}
