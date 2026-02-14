package com.inplaytech.nanobeaconthermostat.util

import com.inplaytech.nanobeaconthermostat.domain.model.TemperatureUnit
import java.time.Instant
import kotlin.math.roundToInt

object Formatters {
    fun temperature(valueC: Float?, unit: TemperatureUnit): String {
        if (valueC == null) return "--"
        val display = if (unit == TemperatureUnit.C) valueC else (valueC * 9f / 5f) + 32f
        return String.format("%.1f°%s", display, if (unit == TemperatureUnit.C) "C" else "F")
    }

    fun secondsAgo(lastSeen: Instant?): String {
        if (lastSeen == null) return "--"
        val seconds = (Instant.now().epochSecond - lastSeen.epochSecond).coerceAtLeast(0)
        return "${seconds}s ago"
    }

    fun signal(rssi: Int): String {
        return when {
            rssi >= -60 -> "Strong"
            rssi >= -80 -> "OK"
            else -> "Weak"
        }
    }

    fun volts(v: Float?): String = v?.let { String.format("%.2f V", it) } ?: "--"
}
