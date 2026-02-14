package com.inplaytech.nanobeaconthermostat.domain.parser

object BdAddressParser {
    private val bareHexRegex = Regex("^[0-9A-Fa-f]{12}$")
    private val colonRegex = Regex("^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$")
    private val dashRegex = Regex("^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$")
    private val bdParamRegex = Regex("^bd=([0-9A-Fa-f]{12})$", RegexOption.IGNORE_CASE)
    private val bdAddrPrefixRegex = Regex("^BDADDR:([0-9A-Fa-f]{12})$", RegexOption.IGNORE_CASE)

    fun normalize(raw: String): String? {
        val value = raw.trim()
        val hex = when {
            bareHexRegex.matches(value) -> value
            colonRegex.matches(value) -> value.replace(":", "")
            dashRegex.matches(value) -> value.replace("-", "")
            bdParamRegex.matches(value) -> bdParamRegex.matchEntire(value)?.groupValues?.get(1)
            bdAddrPrefixRegex.matches(value) -> bdAddrPrefixRegex.matchEntire(value)?.groupValues?.get(1)
            else -> null
        } ?: return null

        val upper = hex.uppercase()
        return upper.chunked(2).joinToString(":")
    }

    fun canonicalToHex(canonical: String): String = canonical.replace(":", "").uppercase()
}
