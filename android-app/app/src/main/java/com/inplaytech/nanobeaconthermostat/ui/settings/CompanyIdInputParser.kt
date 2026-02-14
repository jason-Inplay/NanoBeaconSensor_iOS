package com.inplaytech.nanobeaconthermostat.ui.settings

object CompanyIdInputParser {
    fun parse(input: String): Int? {
        val text = input.trim()
        if (text.isEmpty()) return null

        val parsed = when {
            text.startsWith("0x", ignoreCase = true) -> {
                text.drop(2).takeIf { it.isNotEmpty() }?.toIntOrNull(16)
            }
            text.any { it in 'A'..'F' || it in 'a'..'f' } -> text.toIntOrNull(16)
            text.all { it.isDigit() } -> {
                if (text.startsWith("0")) text.toIntOrNull(16) else text.toIntOrNull(10)
            }
            else -> null
        } ?: return null

        return parsed.takeIf { it in 0..0xFFFF }
    }
}
