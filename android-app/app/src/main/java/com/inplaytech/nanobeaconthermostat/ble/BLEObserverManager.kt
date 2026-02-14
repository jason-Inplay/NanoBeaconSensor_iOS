package com.inplaytech.nanobeaconthermostat.ble

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import com.inplaytech.nanobeaconthermostat.data.repository.AppPreferences
import com.inplaytech.nanobeaconthermostat.data.repository.DeviceRepository
import com.inplaytech.nanobeaconthermostat.data.local.AddedSensorEntity
import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.model.ObservedSensor
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvertisementParser
import com.inplaytech.nanobeaconthermostat.domain.parser.BdAddressMatcher
import com.inplaytech.nanobeaconthermostat.util.BluetoothPermissions
import java.time.Instant
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.abs
import kotlin.math.absoluteValue
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import timber.log.Timber

internal data class ImportedAdvMatch(
    val profile: DeviceProfile,
    val companyId: Int,
    val payload: ByteArray,
    val parsed: AdvertisementParser.ParseResult,
)

class BLEObserverManager(
    private val context: Context,
    private val deviceRepository: DeviceRepository,
    private val defaultDispatcher: CoroutineDispatcher = Dispatchers.Default,
) {
    private val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val parserScope = CoroutineScope(SupervisorJob() + defaultDispatcher)

    private val bluetoothManager = context.getSystemService(BluetoothManager::class.java)
    private val bluetoothAdapter: BluetoothAdapter? = bluetoothManager?.adapter
    private val scanner: BluetoothLeScanner?
        get() = bluetoothAdapter?.bluetoothLeScanner

    private val devicesMap = LinkedHashMap<String, ObservedSensor>()
    private val qrDevicesMap = LinkedHashMap<String, ObservedSensor>()
    private val profilesMap = ConcurrentHashMap<String, DeviceProfile>()
    private val addedSensorsMap = ConcurrentHashMap<String, AddedSensorEntity>()
    private val lock = Any()
    private var dirty = false
    private var snapshotLoopJob: Job? = null
    private var scanStarted = false
    private var appInForeground = false
    private var currentPrefs = AppPreferences()

    private val _devicesSnapshot = MutableStateFlow<List<ObservedSensor>>(emptyList())
    val devicesSnapshot: StateFlow<List<ObservedSensor>> = _devicesSnapshot.asStateFlow()

    private val _bluetoothState = MutableStateFlow(resolveBluetoothState())
    val bluetoothState: StateFlow<BluetoothState> = _bluetoothState.asStateFlow()

    private val _qrDevicesSnapshot = MutableStateFlow<List<ObservedSensor>>(emptyList())
    val qrDevicesSnapshot: StateFlow<List<ObservedSensor>> = _qrDevicesSnapshot.asStateFlow()

    private val _isScanning = MutableStateFlow(false)
    val isScanning: StateFlow<Boolean> = _isScanning.asStateFlow()

    init {
        appScope.launch {
            deviceRepository.profiles.collect { profiles ->
                profilesMap.clear()
                profilesMap.putAll(profiles)
            }
        }
        appScope.launch {
            deviceRepository.addedSensors.collect { sensors ->
                addedSensorsMap.clear()
                sensors.forEach { sensor -> addedSensorsMap[sensor.deviceKey] = sensor }
            }
        }
    }

    fun updatePreferences(preferences: AppPreferences) {
        currentPrefs = preferences
        reconcileScanState()
    }

    fun setAppForeground(foreground: Boolean) {
        appInForeground = foreground
        _bluetoothState.value = resolveBluetoothState()
        reconcileScanState()
    }

    fun clearDevices() {
        synchronized(lock) {
            devicesMap.clear()
            dirty = true
        }
    }

    fun signalLabel(rssi: Int): String {
        return when {
            rssi >= -60 -> "Strong"
            rssi >= -80 -> "OK"
            else -> "Weak"
        }
    }

    private fun reconcileScanState() {
        val shouldScan = appInForeground && currentPrefs.scanEnabled && resolveBluetoothState() == BluetoothState.ON && hasScanPermission()
        if (shouldScan) startScanIfNeeded() else stopScanIfNeeded()
    }

    private fun resolveBluetoothState(): BluetoothState {
        val adapter = bluetoothAdapter ?: return BluetoothState.UNAVAILABLE
        if (!hasScanPermission()) return BluetoothState.UNAUTHORIZED
        return if (adapter.isEnabled) BluetoothState.ON else BluetoothState.OFF
    }

    private fun hasScanPermission(): Boolean {
        return BluetoothPermissions.hasScanPermission(context)
    }

    @SuppressLint("MissingPermission")
    private fun startScanIfNeeded() {
        if (scanStarted) return
        val leScanner = scanner ?: return
        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()

        leScanner.startScan(null, settings, callback)
        scanStarted = true
        _isScanning.value = true
        startSnapshotLoopIfNeeded()
        Timber.i("BLE scan started")
    }

    @SuppressLint("MissingPermission")
    private fun stopScanIfNeeded() {
        if (!scanStarted) return
        scanner?.stopScan(callback)
        scanStarted = false
        _isScanning.value = false
        snapshotLoopJob?.cancel()
        snapshotLoopJob = null
        Timber.i("BLE scan stopped")
    }

    private fun startSnapshotLoopIfNeeded() {
        if (snapshotLoopJob != null) return
        snapshotLoopJob = appScope.launch {
            while (true) {
                delay(350)
                val snapshot = synchronized(lock) {
                    if (!dirty) return@synchronized null
                    dirty = false
                    Pair(devicesMap.values.toList(), qrDevicesMap.values.toList())
                }
                if (snapshot != null) {
                    _devicesSnapshot.value = snapshot.first
                    _qrDevicesSnapshot.value = snapshot.second
                }
            }
        }
    }

    private val callback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            parserScope.launch {
                runCatching { handleScanResult(result) }
                    .onFailure { Timber.w(it, "Ignoring scan result parse failure") }
            }
        }

        override fun onBatchScanResults(results: MutableList<ScanResult>) {
            parserScope.launch {
                results.forEach {
                    runCatching { handleScanResult(it) }
                        .onFailure { err -> Timber.w(err, "Ignoring batched scan result parse failure") }
                }
            }
        }
    }

    private suspend fun handleScanResult(result: ScanResult) {
        val record = result.scanRecord ?: return
        val preferredCompanyId = if (currentPrefs.filterByCompanyId) currentPrefs.companyIdValue else null
        val manufacturerEntry = extractManufacturerEntry(record.manufacturerSpecificData, preferredCompanyId) ?: return
        val companyId = manufacturerEntry.first
        val manufacturerPayload = manufacturerEntry.second
        val manufacturerBytesWithCompanyId = manufacturerDataWithCompanyId(companyId, manufacturerPayload)
        val companyIds = extractCompanyIds(record.manufacturerSpecificData)
        val rawAdvHex = record.bytes?.sanitizeAdvertisementBytes()?.toHexSpaced()
        val manufacturerSummary = buildManufacturerSummary(record.manufacturerSpecificData)
        val baseKey = sensorKey(result)
        val advertisedLocalName = DeviceNameResolver.safeDeviceName(
            scanRecordName = record.deviceName,
            hasConnectPermission = BluetoothPermissions.hasConnectPermission(context),
            deviceNameProvider = { result.device?.name },
        )
        val displayName = advertisedLocalName.ifBlank { result.device?.address ?: "Unknown" }
        val qrDeviceKey = "QR|$baseKey"

        val qrProfile = profilesMap[qrDeviceKey] ?: DeviceProfile(
            deviceKey = qrDeviceKey,
            localName = displayName,
            tempDataLength = 0,
            vccDataLength = 0,
            vccScale = null,
            gpioDataLength = 0,
            gpioDataOffset = -1,
        )
        val qrParsed = AdvertisementParser.parse(companyId, manufacturerPayload, qrProfile)
        synchronized(lock) {
            qrDevicesMap[qrDeviceKey] = ObservedSensor(
                deviceKey = qrDeviceKey,
                localName = displayName,
                advertisedLocalName = advertisedLocalName,
                companyIds = companyIds,
                bluetoothAddress = result.device?.address,
                companyId = qrParsed.companyId,
                rssi = result.rssi,
                lastSeen = Instant.now(),
                temperatureC = qrParsed.temperatureC,
                vccVoltage = qrParsed.vccVoltage,
                gpioValue = qrParsed.gpioValue,
                rawAdvHex = rawAdvHex,
                manufacturerDataSummary = manufacturerSummary,
                manufacturerData = manufacturerBytesWithCompanyId,
            )
            dirty = true
        }

        val qrProvisionedMatches = addedSensorsMap.values
            .asSequence()
            .filter { it.isBDProvisioned && !it.expectedBdAddress.isNullOrBlank() }
            .mapNotNull { added ->
                val match = BdAddressMatcher.findMatchForExpected(
                    manufacturerDataWithCompanyId = manufacturerBytesWithCompanyId,
                    expectedCanonicalBd = added.expectedBdAddress!!,
                    prefs = currentPrefs,
                ) ?: return@mapNotNull null
                added to match
            }
            .toList()

        qrProvisionedMatches.forEach { (added, bdMatch) ->
            val profile = profilesMap[added.deviceKey] ?: DeviceProfile(
                deviceKey = added.deviceKey,
                localName = added.localName,
                tempDataLength = added.tempDataLength ?: 0,
                tempDataOffset = added.tempDataOffset ?: 0,
                tempSlope = 1f,
                tempOffset = 0f,
                vccDataOffset = added.vccDataOffset ?: 0,
                vccDataLength = added.vccDataLength ?: 0,
                vccScale = added.vccScale,
                gpioDataOffset = added.gpioDataOffset ?: -1,
                gpioDataLength = added.gpioDataLength ?: 0,
            )
            val parsed = AdvertisementParser.parse(companyId, manufacturerPayload, profile)
            synchronized(lock) {
                devicesMap[added.deviceKey] = ObservedSensor(
                    deviceKey = added.deviceKey,
                    localName = displayName,
                    advertisedLocalName = advertisedLocalName,
                    companyIds = companyIds,
                    bluetoothAddress = result.device?.address,
                    companyId = parsed.companyId,
                    rssi = result.rssi,
                    lastSeen = Instant.now(),
                    temperatureC = parsed.temperatureC,
                    vccVoltage = parsed.vccVoltage,
                    gpioValue = parsed.gpioValue,
                    rawAdvHex = rawAdvHex,
                    manufacturerDataSummary = manufacturerSummary,
                    matchedBdAddress = bdMatch.address,
                    matchedBdEndianness = bdMatch.endianness,
                    manufacturerData = manufacturerBytesWithCompanyId,
                )
                dirty = true
            }
        }

        val importedAdvProfiles = profilesMap.values
            .filter { it.deviceKey.startsWith("$baseKey#adv") && it.importCompanyId != null && it.importAdvSetId != null }
        if (importedAdvProfiles.isNotEmpty()) {
            val matches = importedAdvProfiles.mapNotNull { profile ->
                val expectedCompanyId = profile.importCompanyId ?: return@mapNotNull null
                val payload = record.manufacturerSpecificData.get(expectedCompanyId) ?: return@mapNotNull null
                val remainingPrefix = parseHexBytes(profile.importRemainingPrefixHex)
                if (payload.size < remainingPrefix.size) return@mapNotNull null
                if (!AdvertisementParser.matchesPrefix(payload, remainingPrefix)) return@mapNotNull null
                val parsed = AdvertisementParser.parse(expectedCompanyId, payload, profile)
                ImportedAdvMatch(
                    profile = profile,
                    companyId = expectedCompanyId,
                    payload = payload,
                    parsed = parsed,
                )
            }

            val matchesToUpdate = matchesToUpdate(matches)
            if (matchesToUpdate.isNotEmpty()) {
                val observedNow = Instant.now()
                synchronized(lock) {
                    matchesToUpdate.forEach { match ->
                        val dataWithCompany = manufacturerDataWithCompanyId(match.companyId, match.payload)
                        val existing = devicesMap[match.profile.deviceKey]
                        val observed = ObservedSensor(
                            deviceKey = match.profile.deviceKey,
                            localName = match.profile.localName.ifBlank { displayName },
                            advertisedLocalName = advertisedLocalName,
                            companyIds = companyIds,
                            bluetoothAddress = result.device?.address,
                            companyId = match.companyId,
                            rssi = result.rssi,
                            lastSeen = observedNow,
                            temperatureC = match.parsed.temperatureC,
                            vccVoltage = match.parsed.vccVoltage,
                            gpioValue = match.parsed.gpioValue,
                            rawAdvHex = rawAdvHex,
                            manufacturerDataSummary = manufacturerSummary,
                            manufacturerData = dataWithCompany,
                        )
                        devicesMap[match.profile.deviceKey] = if (existing == null) {
                            observed
                        } else {
                            existing.copy(
                                localName = observed.localName,
                                advertisedLocalName = observed.advertisedLocalName,
                                companyIds = observed.companyIds,
                                bluetoothAddress = observed.bluetoothAddress,
                                rssi = observed.rssi,
                                lastSeen = observed.lastSeen,
                                temperatureC = observed.temperatureC,
                                vccVoltage = observed.vccVoltage,
                                gpioValue = observed.gpioValue,
                                rawAdvHex = observed.rawAdvHex,
                                manufacturerDataSummary = observed.manufacturerDataSummary,
                                manufacturerData = observed.manufacturerData,
                            )
                        }
                    }
                    dirty = true
                }
                return
            }
        }

        if (currentPrefs.filterByCompanyId && !companyIds.contains(currentPrefs.companyIdValue)) return
        if (currentPrefs.filterByLocalName) {
            val filter = currentPrefs.localNameValue.trim()
            if (filter.isNotEmpty() && !advertisedLocalName.contains(filter, ignoreCase = true)) return
        }

        val deviceKey = baseKey

        val profile = profilesMap[deviceKey] ?: deviceRepository.getOrCreateProfile(deviceKey, displayName)
        val parsed = AdvertisementParser.parse(companyId, manufacturerPayload, profile)

        val observed = ObservedSensor(
            deviceKey = deviceKey,
            localName = displayName,
            advertisedLocalName = advertisedLocalName,
            companyIds = companyIds,
            bluetoothAddress = result.device?.address,
            companyId = parsed.companyId,
            rssi = result.rssi,
            lastSeen = Instant.now(),
            temperatureC = parsed.temperatureC,
            vccVoltage = parsed.vccVoltage,
            gpioValue = parsed.gpioValue,
            rawAdvHex = rawAdvHex,
            manufacturerDataSummary = manufacturerSummary,
            manufacturerData = manufacturerBytesWithCompanyId,
        )

        synchronized(lock) {
            val existing = devicesMap[deviceKey]
            devicesMap[deviceKey] = if (existing == null) {
                observed
            } else {
                existing.copy(
                    localName = observed.localName,
                    advertisedLocalName = observed.advertisedLocalName,
                    companyIds = observed.companyIds,
                    rssi = observed.rssi,
                    lastSeen = observed.lastSeen,
                    temperatureC = observed.temperatureC,
                    vccVoltage = observed.vccVoltage,
                    gpioValue = observed.gpioValue,
                    rawAdvHex = observed.rawAdvHex,
                    manufacturerDataSummary = observed.manufacturerDataSummary,
                    manufacturerData = observed.manufacturerData,
                )
            }
            dirty = true
        }
    }

    private fun extractManufacturerEntry(
        data: android.util.SparseArray<ByteArray>,
        preferredCompanyId: Int? = null,
    ): Pair<Int, ByteArray>? {
        if (data.size() == 0) return null
        if (preferredCompanyId != null) {
            val preferredPayload = data.get(preferredCompanyId)
            if (preferredPayload != null) return preferredCompanyId to preferredPayload
        }
        val key = data.keyAt(0)
        val value = data.get(key) ?: return null
        return key to value
    }

    private fun manufacturerDataWithCompanyId(companyId: Int, payload: ByteArray): ByteArray {
        val idLow = (companyId and 0xFF).toByte()
        val idHigh = ((companyId shr 8) and 0xFF).toByte()
        val combined = ByteArray(payload.size + 2)
        combined[0] = idLow
        combined[1] = idHigh
        payload.copyInto(combined, destinationOffset = 2)
        return combined
    }

    private fun buildManufacturerSummary(data: android.util.SparseArray<ByteArray>): String? {
        if (data.size() == 0) return null
        val entries = buildList {
            for (index in 0 until data.size()) {
                val companyId = data.keyAt(index)
                val payload = data.get(companyId) ?: continue
                add("MFG[0x${companyId.toHex4()}]=${payload.toHexSpaced()}")
            }
        }
        return entries.joinToString(" | ").ifBlank { null }
    }

    private fun extractCompanyIds(data: android.util.SparseArray<ByteArray>): Set<Int> {
        if (data.size() == 0) return emptySet()
        return buildSet {
            for (index in 0 until data.size()) add(data.keyAt(index))
        }
    }

    private fun Int.toHex4(): String = String.format("%04X", this and 0xFFFF)

    private fun ByteArray.toHexSpaced(): String = joinToString(" ") { "%02X".format(it.toInt() and 0xFF) }

    private fun ByteArray.sanitizeAdvertisementBytes(): ByteArray {
        if (isEmpty()) return this
        val out = ArrayList<Byte>(size)
        var index = 0
        while (index < size) {
            val length = this[index].toInt() and 0xFF
            if (length == 0) break
            val next = index + length + 1
            if (next > size) break
            for (i in index until next) out.add(this[i])
            index = next
        }
        return if (out.isEmpty()) this else out.toByteArray()
    }

    private fun parseHexBytes(value: String?): ByteArray {
        val normalized = value?.trim().orEmpty()
        if (normalized.isEmpty() || normalized.length % 2 != 0) return byteArrayOf()
        return runCatching {
            ByteArray(normalized.length / 2) { index ->
                normalized.substring(index * 2, index * 2 + 2).toInt(16).toByte()
            }
        }.getOrDefault(byteArrayOf())
    }

    fun sensorKey(result: ScanResult): String {
        val record = result.scanRecord
        val preferredCompanyId = if (currentPrefs.filterByCompanyId) currentPrefs.companyIdValue else null
        val manufacturerDataWithCompanyId = extractManufacturerEntry(
            record?.manufacturerSpecificData ?: android.util.SparseArray(),
            preferredCompanyId = preferredCompanyId,
        )
            ?.let { manufacturerDataWithCompanyId(it.first, it.second) }
        return buildSensorKey(
            address = result.device?.address,
            scanRecordName = record?.deviceName,
            manufacturerDataWithCompanyId = manufacturerDataWithCompanyId,
        )
    }

    fun connectionText(lastSeen: Instant?, thresholdSeconds: Long = 10L): String {
        if (lastSeen == null) return "Not in range"
        val seconds = abs(Instant.now().epochSecond - lastSeen.epochSecond)
        return if (seconds <= thresholdSeconds) "Connected" else "Not in range"
    }

    companion object {
        internal fun matchesToUpdate(matches: List<ImportedAdvMatch>): List<ImportedAdvMatch> {
            if (matches.isEmpty()) return emptyList()
            if (matches.size == 1) return matches
            return if (profilesArePayloadIndistinguishable(matches)) {
                // Imported advSet entries can legitimately share identical payload signatures.
                // In that case packets cannot be tied to one advSet, so mirror latest values to all.
                matches.sortedBy { it.profile.importAdvSetId ?: Int.MAX_VALUE }
            } else {
                listOfNotNull(selectBestImportedMatch(matches))
            }
        }

        internal fun selectBestImportedMatch(matches: List<ImportedAdvMatch>): ImportedAdvMatch? {
            if (matches.isEmpty()) return null
            if (matches.size == 1) return matches.first()
            return matches.sortedWith(
                compareByDescending<ImportedAdvMatch> { it.profile.importRemainingPrefixHex.hexLengthBytes() }
                    .thenBy {
                        val expected = it.profile.importExpectedMinLen
                        if (expected == null) Int.MAX_VALUE else (expected - it.payload.size).absoluteValue
                    }
                    .thenBy {
                        // If profiles are otherwise indistinguishable at payload level, default to AdvSet 0.
                        // In that case we cannot reliably infer which advSet originated the packet.
                        if (it.profile.importAdvSetId == 0) 0 else 1
                    }
                    .thenBy { it.profile.importAdvSetId ?: Int.MAX_VALUE }
            ).firstOrNull()
        }

        private fun profilesArePayloadIndistinguishable(matches: List<ImportedAdvMatch>): Boolean {
            if (matches.isEmpty()) return false
            val fingerprint = matches.first().profile.payloadFingerprint()
            return matches.all { it.profile.payloadFingerprint() == fingerprint }
        }

        private fun DeviceProfile.payloadFingerprint(): String {
            return listOf(
                importCompanyId ?: -1,
                importRemainingPrefixHex?.uppercase().orEmpty(),
                importExpectedMinLen ?: -1,
                tempDataOffset,
                tempDataLength,
                vccDataOffset,
                vccDataLength,
                gpioDataOffset,
                gpioDataLength,
            ).joinToString("|")
        }

        internal fun buildSensorKey(
            address: String?,
            scanRecordName: String?,
            manufacturerDataWithCompanyId: ByteArray?,
        ): String {
            val normalizedAddress = address?.trim()?.uppercase()?.takeIf { it.isNotEmpty() }
            if (normalizedAddress != null) return "MAC|$normalizedAddress"

            if (manufacturerDataWithCompanyId != null && manufacturerDataWithCompanyId.size >= 2) {
                val companyLow = manufacturerDataWithCompanyId[0].toInt() and 0xFF
                val companyHigh = manufacturerDataWithCompanyId[1].toInt() and 0xFF
                val companyId = companyLow or (companyHigh shl 8)
                val payload = manufacturerDataWithCompanyId.copyOfRange(2, manufacturerDataWithCompanyId.size)
                val stableBytes = if (payload.size >= 6) payload.copyOfRange(0, 6) else payload
                val stableHex = stableBytes.joinToString("") { "%02X".format(it) }
                return "ADV|${String.format("%04X", companyId)}|$stableHex"
            }

            val name = scanRecordName?.trim()?.uppercase()?.takeIf { it.isNotEmpty() } ?: "UNKNOWN"
            return "NAME|$name"
        }

        private fun String?.hexLengthBytes(): Int {
            val normalized = this?.trim().orEmpty()
            if (normalized.isEmpty()) return 0
            return normalized.length / 2
        }

    }
}
