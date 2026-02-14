package com.inplaytech.nanobeaconthermostat.ui.navigation

import android.net.Uri

sealed class Routes(val route: String) {
    data object Onboarding : Routes("onboarding")
    data object Dashboard : Routes("dashboard")
    data object AddSensor : Routes("add_sensor")
    data object AddSensorManual : Routes("add_sensor_manual")
    data object QrScanner : Routes("qr_scanner")
    data object AddByQr : Routes("add_by_qr")
    data object ImportConfigPreview : Routes("import_cfg_preview")
    data object Settings : Routes("settings")
    data object SensorSettings : Routes("sensor_settings/{deviceKey}") {
        fun create(deviceKey: String): String = "sensor_settings/${Uri.encode(deviceKey)}"
    }
    data object About : Routes("about")
    data object Detail : Routes("detail/{deviceKey}") {
        fun create(deviceKey: String): String = "detail/${Uri.encode(deviceKey)}"
    }
}
