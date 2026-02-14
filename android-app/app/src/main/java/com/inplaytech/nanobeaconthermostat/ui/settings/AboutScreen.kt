package com.inplaytech.nanobeaconthermostat.ui.settings

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.inplaytech.nanobeaconthermostat.BuildConfig

@Composable
fun AboutScreen() {
    Column(modifier = Modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("NanoBeacon Thermostat", style = MaterialTheme.typography.headlineSmall)
        Text("Companion app for InPlay IN120 BLE advertising-only temperature sensors. Scans nearby sensors and displays live temperature data from broadcast packets.")
        Text("Requires compatible InPlay IN120 temperature sensor hardware to display live readings.")
        Text("Connected means matched device detected and receiving broadcasts (no BLE pairing).")
        Text("Version ${BuildConfig.VERSION_NAME} (Build ${BuildConfig.VERSION_CODE})")

        Card {
            Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                LinkRow("Privacy Policy", "https://github.com/InPlay-Jason-Personal/NanobeaconThermostat/blob/main/PRIVACY.md")
                LinkRow("Terms of Use", "https://github.com/InPlay-Jason-Personal/NanobeaconThermostat/blob/main/TERMS.md")
                LinkRow("Support", "https://github.com/InPlay-Jason-Personal/NanobeaconThermostat/blob/main/SUPPORT.md")
                LinkRow("Security", "https://github.com/InPlay-Jason-Personal/NanobeaconThermostat/blob/main/SECURITY.md")
            }
        }

        Text("© 2026 InPlay Inc")
    }
}

@Composable
private fun LinkRow(title: String, url: String) {
    val context = LocalContext.current
    Text(
        text = title,
        color = MaterialTheme.colorScheme.primary,
        modifier = Modifier.clickable {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
        }
    )
}
