package com.inplaytech.nanobeaconthermostat.domain.parser

import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences

data class BdMatch(
    val address: String,
    val endianness: String,
)

object BdAddressMatcher {
    fun findMatchForExpected(manufacturerDataWithCompanyId: ByteArray, expectedCanonicalBd: String, prefs: AppPreferences): BdMatch? {
        val candidates = extractCandidates(manufacturerDataWithCompanyId, prefs)
        val expectedHex = BdAddressParser.canonicalToHex(expectedCanonicalBd)
        candidates.forEach { candidate ->
            if (candidate.first == expectedHex || candidate.second == expectedHex) {
                val endianness = if (candidate.first == expectedHex) "normal" else "reversed"
                return BdMatch(address = expectedCanonicalBd, endianness = endianness)
            }
        }
        return null
    }

    fun extractCandidates(manufacturerDataWithCompanyId: ByteArray, prefs: AppPreferences): List<Pair<String, String>> {
        if (manufacturerDataWithCompanyId.size < 8) return emptyList()
        val payload = manufacturerDataWithCompanyId.copyOfRange(2, manufacturerDataWithCompanyId.size)
        val windows = linkedSetOf<IntRange>()
        val length = prefs.bdAddressLength.coerceAtLeast(1)

        prefs.bdAddressOffsetFromCompanyId?.let { offset ->
            val start = offset
            val end = offset + length - 1
            if (start >= 0 && end < payload.size) {
                windows += (start..end)
            }
        }

        if (length <= payload.size) {
            for (start in 0..(payload.size - length)) {
                windows += (start until (start + length))
            }
        }

        val output = ArrayList<Pair<String, String>>(windows.size)
        windows.forEach { range ->
            if (range.last >= payload.size) return@forEach
            val bytes = payload.copyOfRange(range.first, range.last + 1)
            if (bytes.size != 6) return@forEach

            val normalHex = bytes.joinToString("") { "%02X".format(it) }
            val reversedHex = bytes.reversedArray().joinToString("") { "%02X".format(it) }
            output += normalHex to reversedHex
        }
        return output
    }
}
