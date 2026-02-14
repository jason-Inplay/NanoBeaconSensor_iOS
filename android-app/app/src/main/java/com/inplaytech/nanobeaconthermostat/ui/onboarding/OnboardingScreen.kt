package com.inplaytech.nanobeaconthermostat.ui.onboarding

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp

@Composable
fun OnboardingScreen(onAddSensor: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        verticalArrangement = Arrangement.SpaceBetween,
    ) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text("Set up your IN120 Temperature Sensor", style = MaterialTheme.typography.headlineMedium)
            Text("Requires compatible InPlay IN120 sensor hardware.", style = MaterialTheme.typography.bodyLarge)
            Text("Turn on Bluetooth and keep your sensor nearby.", style = MaterialTheme.typography.bodyLarge)
            Text("Connected means detected + receiving broadcasts (no pairing).", style = MaterialTheme.typography.bodyMedium)
        }
        Button(onClick = onAddSensor) {
            Text("Add Sensor")
        }
    }
}
