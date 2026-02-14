package com.inplaytech.nanobeaconthermostat.domain.parser

import java.security.MessageDigest

object DeviceKeyFactory {
    fun fromAdvertisement(
        companyId: Int?,
        localName: String?,
        manufacturerData: ByteArray,
        fallbackAddress: String?,
    ): String {
        val normalizedName = (localName ?: "UNKNOWN").trim().uppercase()
        val normalizedCompany = companyId?.let { String.format("%04X", it) } ?: "0000"

        val uniqueChunk = when {
            manufacturerData.size >= 8 -> manufacturerData.copyOfRange(2, 8).toHex()
            manufacturerData.isNotEmpty() -> sha256(manufacturerData).take(16)
            !fallbackAddress.isNullOrBlank() -> fallbackAddress.replace(":", "").uppercase()
            else -> "NOUNIQUE"
        }

        return "$normalizedCompany|$normalizedName|$uniqueChunk"
    }

    private fun sha256(bytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
        return digest.toHex()
    }

    private fun ByteArray.toHex(): String = joinToString("") { "%02X".format(it) }
}
