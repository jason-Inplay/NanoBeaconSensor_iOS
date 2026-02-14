package com.inplaytech.nanobeaconthermostat.domain.parser

data class ImportedCfgSpec(
    val fileName: String,
    val localNameType: String,
    val expectedLocalNameDescription: String,
    val formatDescription: String?,
    val prefixHex: String = "",
    val companyId: Int? = null,
    val prefixRemainder: ByteArray = byteArrayOf(),
    val fields: List<CfgFieldSpec> = emptyList(),
    val tempOffset: Int?,
    val tempLength: Int?,
    val vccOffset: Int?,
    val vccLength: Int?,
    val gpioOffset: Int?,
    val gpioLength: Int?,
    val tempUnit: Float?,
    val vccUnit: Float?,
    val advProfiles: List<AdvProfile> = emptyList(),
) {
    val payloadDataOffset: Int = prefixRemainder.size
}

data class CfgFieldSpec(
    val name: String,
    val sizeBytes: Int,
    val offset: Int,
)

data class AdvProfile(
    val advSetId: Int,
    val prefixHex: String,
    val companyId: Int,
    val remainingPrefix: ByteArray,
    val fields: List<CfgFieldSpec>,
    val expectedMinLen: Int?,
    val tempOffset: Int?,
    val tempLength: Int?,
    val vccOffset: Int?,
    val vccLength: Int?,
    val gpioOffset: Int?,
    val gpioLength: Int?,
) {
    val payloadDataOffset: Int = remainingPrefix.size
}

object CfgImportParser {
    private val tokenRegex = Regex("\"?([A-Za-z0-9_]+)\"?\\s*[:=]\\s*\"?([A-Za-z0-9_\\.\\-]+)\"?")
    private val nByteTokenRegex = Regex("([A-Za-z0-9_]+)\\((\\d+)byte\\)", RegexOption.IGNORE_CASE)
    private val dataValueRegex = Regex("\"?data\"?\\s*[:=]\\s*\"([^\"]+)\"", RegexOption.IGNORE_CASE)
    private val bracketTokenRegex = Regex("<\\s*([A-Za-z0-9_]+)\\s+(\\d+)\\s*byte\\b[^>]*>", RegexOption.IGNORE_CASE)
    private val idRegex = Regex("\"?id\"?\\s*:\\s*(\\d+)", RegexOption.IGNORE_CASE)
    private val typeRegex = Regex("\"?type\"?\\s*:\\s*(\\d+)", RegexOption.IGNORE_CASE)

    fun parse(fileName: String, content: String): ImportedCfgSpec {
        val normalized = content.replace("\r\n", "\n")
        val keyValues = tokenRegex.findAll(normalized).associate {
            it.groupValues[1].lowercase() to it.groupValues[2]
        }
        val tempUnit = keyValues["tempunit"]?.toFloatOrNull()
        val vccUnit = keyValues["vccunit"]?.toFloatOrNull()

        val parsedAdvProfiles = parseAdvProfiles(normalized)
        val primary = parsedAdvProfiles.minByOrNull { it.advSetId }?.toBasicProfile() ?: fallbackLegacyProfile(normalized)

        val localNameType = detectLocalNameType(primary?.fields.orEmpty())
        val format = when (localNameType) {
            "BD Address (Hex)" -> "AA:BB:CC:DD:EE:FF"
            "Customer Product ID" -> "CUST-XXXXXXXX"
            else -> null
        }
        val expected = when (localNameType) {
            "BD Address (Hex)" -> "From advertisement BD bytes"
            "Customer Product ID" -> "Runtime-derived customer ID"
            else -> keyValues["localname"] ?: "From advertisement (UTF-8)"
        }

        val advProfiles = parsedAdvProfiles.ifEmpty {
            primary?.let {
                val company = it.companyId ?: return@let null
                listOf(
                    AdvProfile(
                        advSetId = 0,
                        prefixHex = it.prefixHex,
                        companyId = company,
                        remainingPrefix = it.prefixRemainder,
                        fields = it.fields,
                        expectedMinLen = it.prefixRemainder.size + it.fields.sumOf(CfgFieldSpec::sizeBytes),
                        tempOffset = it.tempOffset,
                        tempLength = it.tempLength,
                        vccOffset = it.vccOffset,
                        vccLength = it.vccLength,
                        gpioOffset = it.gpioOffset,
                        gpioLength = it.gpioLength,
                    )
                )
            } ?: emptyList()
        }

        return ImportedCfgSpec(
            fileName = fileName,
            localNameType = localNameType,
            expectedLocalNameDescription = expected,
            formatDescription = format,
            prefixHex = primary?.prefixHex.orEmpty(),
            companyId = primary?.companyId,
            prefixRemainder = primary?.prefixRemainder ?: byteArrayOf(),
            fields = primary?.fields.orEmpty(),
            tempOffset = primary?.tempOffset,
            tempLength = primary?.tempLength,
            vccOffset = primary?.vccOffset,
            vccLength = primary?.vccLength,
            gpioOffset = primary?.gpioOffset,
            gpioLength = primary?.gpioLength,
            tempUnit = tempUnit,
            vccUnit = vccUnit,
            advProfiles = advProfiles,
        )
    }

    private data class BasicProfile(
        val prefixHex: String,
        val companyId: Int?,
        val prefixRemainder: ByteArray,
        val fields: List<CfgFieldSpec>,
        val tempOffset: Int?,
        val tempLength: Int?,
        val vccOffset: Int?,
        val vccLength: Int?,
        val gpioOffset: Int?,
        val gpioLength: Int?,
    )

    private fun AdvProfile.toBasicProfile(): BasicProfile = BasicProfile(
        prefixHex = prefixHex,
        companyId = companyId,
        prefixRemainder = remainingPrefix,
        fields = fields,
        tempOffset = tempOffset,
        tempLength = tempLength,
        vccOffset = vccOffset,
        vccLength = vccLength,
        gpioOffset = gpioOffset,
        gpioLength = gpioLength,
    )

    private fun parseAdvProfiles(content: String): List<AdvProfile> {
        val advSetArray = extractJsonArrayForKey(content, "advSet") ?: return emptyList()
        val advObjects = splitTopLevelObjects(advSetArray)
        return advObjects.mapNotNull { advObject ->
            val advSetId = idRegex.find(advObject)?.groupValues?.getOrNull(1)?.toIntOrNull() ?: return@mapNotNull null
            val payloadArray = extractJsonArrayForKey(advObject, "payload") ?: return@mapNotNull null
            val payloadObjects = splitTopLevelObjects(payloadArray)
            val dataRule = payloadObjects.firstNotNullOfOrNull { payloadObject ->
                val type = typeRegex.find(payloadObject)?.groupValues?.getOrNull(1)?.toIntOrNull()
                if (type != 255) return@firstNotNullOfOrNull null
                dataValueRegex.find(payloadObject)?.groupValues?.getOrNull(1)
            } ?: return@mapNotNull null

            val basic = parseBasicProfile(dataRule)
            val companyId = basic.companyId ?: return@mapNotNull null
            AdvProfile(
                advSetId = advSetId,
                prefixHex = basic.prefixHex,
                companyId = companyId,
                remainingPrefix = basic.prefixRemainder,
                fields = basic.fields,
                expectedMinLen = basic.prefixRemainder.size + basic.fields.sumOf(CfgFieldSpec::sizeBytes),
                tempOffset = basic.tempOffset,
                tempLength = basic.tempLength,
                vccOffset = basic.vccOffset,
                vccLength = basic.vccLength,
                gpioOffset = basic.gpioOffset,
                gpioLength = basic.gpioLength,
            )
        }.sortedBy { it.advSetId }
    }

    private fun fallbackLegacyProfile(content: String): BasicProfile? {
        val firstData = dataValueRegex.find(content)?.groupValues?.getOrNull(1).orEmpty()
        if (firstData.isNotBlank()) return parseBasicProfile(firstData)

        val fields = parseFieldsFromLegacyPayloadLine(content)
        if (fields.isEmpty()) return null
        val stats = buildFieldStats(fields)
        return BasicProfile(
            prefixHex = "",
            companyId = null,
            prefixRemainder = byteArrayOf(),
            fields = fields,
            tempOffset = stats.tempOffset,
            tempLength = stats.tempLength,
            vccOffset = stats.vccOffset,
            vccLength = stats.vccLength,
            gpioOffset = stats.gpioOffset,
            gpioLength = stats.gpioLength,
        )
    }

    private fun parseBasicProfile(dataRule: String): BasicProfile {
        val prefixHex = extractPrefixHex(dataRule)
        val prefixBytes = prefixHex.hexToBytesOrNull() ?: byteArrayOf()
        val companyId = parseCompanyId(prefixBytes)
        val prefixRemainder = if (prefixBytes.size > 2) prefixBytes.copyOfRange(2, prefixBytes.size) else byteArrayOf()
        val fields = parseFieldsFromDataRule(dataRule)
        val stats = buildFieldStats(fields)
        return BasicProfile(
            prefixHex = prefixHex,
            companyId = companyId,
            prefixRemainder = prefixRemainder,
            fields = fields,
            tempOffset = stats.tempOffset,
            tempLength = stats.tempLength,
            vccOffset = stats.vccOffset,
            vccLength = stats.vccLength,
            gpioOffset = stats.gpioOffset,
            gpioLength = stats.gpioLength,
        )
    }

    private data class FieldStats(
        val tempOffset: Int?,
        val tempLength: Int?,
        val vccOffset: Int?,
        val vccLength: Int?,
        val gpioOffset: Int?,
        val gpioLength: Int?,
    )

    private fun buildFieldStats(fields: List<CfgFieldSpec>): FieldStats {
        var tempOffset: Int? = null
        var tempLength: Int? = null
        var vccOffset: Int? = null
        var vccLength: Int? = null
        var gpioOffset: Int? = null
        var gpioLength: Int? = null
        fields.forEach { field ->
            when (field.name.uppercase()) {
                "TEMP" -> if (tempOffset == null) {
                    tempOffset = field.offset
                    tempLength = field.sizeBytes
                }
                "VCC" -> if (vccOffset == null) {
                    vccOffset = field.offset
                    vccLength = field.sizeBytes
                }
                "GPIO" -> if (gpioOffset == null) {
                    gpioOffset = field.offset
                    gpioLength = field.sizeBytes
                }
            }
        }
        return FieldStats(tempOffset, tempLength, vccOffset, vccLength, gpioOffset, gpioLength)
    }

    private fun detectLocalNameType(fields: List<CfgFieldSpec>): String {
        if (fields.any { it.name.equals("STRADDR", ignoreCase = true) }) return "BD Address (Hex)"
        if (fields.any { it.name.equals("CUSTID", ignoreCase = true) }) return "Customer Product ID"
        return "UTF-8"
    }

    private fun extractPrefixHex(dataRule: String): String {
        val prefix = dataRule.substringBefore('<').trim().filterNot(Char::isWhitespace)
        return prefix.uppercase()
    }

    private fun parseFieldsFromDataRule(dataRule: String): List<CfgFieldSpec> {
        val fields = mutableListOf<CfgFieldSpec>()
        var runningOffset = 0
        bracketTokenRegex.findAll(dataRule).forEach { match ->
            val name = match.groupValues[1].uppercase()
            val size = match.groupValues[2].toIntOrNull()
            if (size != null) {
                fields += CfgFieldSpec(name = name, sizeBytes = size, offset = runningOffset)
                runningOffset += size
            }
        }
        return fields
    }

    private fun parseFieldsFromLegacyPayloadLine(content: String): List<CfgFieldSpec> {
        val userDataLine = content.lineSequence()
            .firstOrNull { line ->
                line.contains("payload", ignoreCase = true) &&
                    !line.contains("local", ignoreCase = true)
            }.orEmpty()
        val fields = mutableListOf<CfgFieldSpec>()
        var runningOffset = 0
        nByteTokenRegex.findAll(userDataLine).forEach { match ->
            val token = match.groupValues[1]
            val len = match.groupValues[2].toIntOrNull() ?: 0
            fields += CfgFieldSpec(name = token.uppercase(), sizeBytes = len, offset = runningOffset)
            runningOffset += len
        }
        return fields
    }

    private fun parseCompanyId(prefixBytes: ByteArray): Int? {
        if (prefixBytes.size < 2) return null
        val low = prefixBytes[0].toInt() and 0xFF
        val high = prefixBytes[1].toInt() and 0xFF
        return low or (high shl 8)
    }

    private fun String.hexToBytesOrNull(): ByteArray? {
        val normalized = trim().removePrefix("0x").removePrefix("0X")
        if (normalized.isEmpty() || normalized.length % 2 != 0) return null
        if (!normalized.all { it.isDigit() || it.lowercaseChar() in 'a'..'f' }) return null
        return ByteArray(normalized.length / 2) { index ->
            normalized.substring(index * 2, index * 2 + 2).toInt(16).toByte()
        }
    }

    private fun extractJsonArrayForKey(content: String, key: String): String? {
        val keyRegex = Regex("\"$key\"\\s*:", RegexOption.IGNORE_CASE)
        val keyMatch = keyRegex.find(content) ?: return null
        val colonIndex = keyMatch.range.last
        val openIndex = content.indexOf('[', colonIndex + 1)
        if (openIndex == -1) return null
        val closeIndex = findMatchingBracket(content, openIndex, '[', ']') ?: return null
        return content.substring(openIndex + 1, closeIndex)
    }

    private fun splitTopLevelObjects(arrayBody: String): List<String> {
        val objects = mutableListOf<String>()
        var inString = false
        var escape = false
        var depth = 0
        var objectStart = -1
        arrayBody.forEachIndexed { index, char ->
            if (inString) {
                if (escape) {
                    escape = false
                } else if (char == '\\') {
                    escape = true
                } else if (char == '"') {
                    inString = false
                }
                return@forEachIndexed
            }
            if (char == '"') {
                inString = true
                return@forEachIndexed
            }
            if (char == '{') {
                if (depth == 0) objectStart = index
                depth++
                return@forEachIndexed
            }
            if (char == '}') {
                depth--
                if (depth == 0 && objectStart >= 0) {
                    objects += arrayBody.substring(objectStart, index + 1)
                    objectStart = -1
                }
            }
        }
        return objects
    }

    private fun findMatchingBracket(text: String, start: Int, open: Char, close: Char): Int? {
        var depth = 0
        var inString = false
        var escape = false
        for (index in start until text.length) {
            val char = text[index]
            if (inString) {
                if (escape) {
                    escape = false
                } else if (char == '\\') {
                    escape = true
                } else if (char == '"') {
                    inString = false
                }
                continue
            }
            if (char == '"') {
                inString = true
                continue
            }
            if (char == open) depth++
            if (char == close) {
                depth--
                if (depth == 0) return index
            }
        }
        return null
    }
}
