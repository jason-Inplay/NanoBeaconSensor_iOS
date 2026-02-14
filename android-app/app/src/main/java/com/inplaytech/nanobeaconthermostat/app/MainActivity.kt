package com.inplaytech.nanobeaconthermostat.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import com.inplaytech.nanobeaconthermostat.ui.NanoBeaconRoot
import com.inplaytech.nanobeaconthermostat.ui.theme.NanoBeaconTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val appContainer = (application as NanoBeaconApp).container
        setContent {
            NanoBeaconTheme {
                NanoBeaconRoot(appContainer = appContainer)
            }
        }
    }
}
