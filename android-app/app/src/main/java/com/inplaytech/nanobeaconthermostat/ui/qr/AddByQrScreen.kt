package com.inplaytech.nanobeaconthermostat.ui.qr

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.dp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.core.content.ContextCompat
import java.time.Instant

@Composable
fun AddByQrScreen(viewModel: AddByQrViewModel, onDone: () -> Unit, onAdded: (String) -> Unit) {
    val state by viewModel.uiState.collectAsState()
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var hasCameraPermission by remember {
        mutableStateOf(ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED)
    }
    var lastScannedValue by remember { mutableStateOf<String?>(null) }
    val cameraPermissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        hasCameraPermission = granted
    }

    LaunchedEffect(state.rawInput) {
        if (state.rawInput.isNotBlank() && state.rawInput != lastScannedValue) {
            lastScannedValue = state.rawInput
            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }

    Scaffold { innerPadding ->
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(innerPadding)
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text("Add by QR (BD Address)", style = MaterialTheme.typography.headlineSmall)
            TextButton(onClick = onDone) { Text("Done") }
        }
        if (hasCameraPermission) {
            Card {
                Column(modifier = Modifier.padding(8.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Camera scanner")
                    QrCameraScanner(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(220.dp)
                            .background(Color.Black),
                        onCode = viewModel::onInput,
                    )
                    Text("Tap in preview to refocus.")
                }
            }
        } else {
            Card {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Camera permission is required for QR scanning.")
                    Button(onClick = { cameraPermissionLauncher.launch(Manifest.permission.CAMERA) }) {
                        Text("Retry Camera Permission")
                    }
                    TextButton(onClick = {
                        val intent = Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                            data = Uri.fromParts("package", context.packageName, null)
                        }
                        context.startActivity(intent)
                    }) {
                        Text("Open App Settings")
                    }
                }
            }
        }
        Text("Accepted formats: AABBCCDDEEFF, AA:BB:CC:DD:EE:FF, aa-bb-cc-dd-ee-ff, bd=AABBCCDDEEFF, BDADDR:AABBCCDDEEFF")
        OutlinedTextField(
            value = state.rawInput,
            onValueChange = viewModel::onInput,
            modifier = Modifier.fillMaxWidth(),
            label = { Text("QR or manual BD input") },
            isError = state.inputError != null,
        )
        if (state.inputError != null) {
            Text(state.inputError!!, color = MaterialTheme.colorScheme.error)
        }
        Text("Canonical: ${state.normalizedBd ?: "--"}")

        Card {
            Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("Live BD match")
                val candidate = state.candidate
                if (candidate == null) {
                    Text("No match yet.")
                } else {
                    Text("Device: ${candidate.localName}")
                    Text("Signal: ${candidate.rssi} dBm")
                    Text("Last seen: ${Instant.now().epochSecond - candidate.lastSeenEpochSec}s ago")
                    Text("Endianness: ${candidate.matchedEndianness}")
                }
            }
        }
        if (state.timeoutGuidance) {
            Card {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("No BD match found nearby after scan window.")
                    Text("Keep the label broadcasting and move closer, then retry.")
                }
            }
        }
        Button(
            onClick = {
                viewModel.addSensor { key ->
                    onAdded(key)
                }
            },
            enabled = state.normalizedBd != null,
        ) {
            Text("Add Label")
        }
    }
    }
}
