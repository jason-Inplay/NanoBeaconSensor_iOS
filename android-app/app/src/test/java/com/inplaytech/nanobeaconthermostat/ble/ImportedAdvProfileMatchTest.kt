package com.inplaytech.nanobeaconthermostat.ble

import com.inplaytech.nanobeaconthermostat.domain.model.DeviceProfile
import com.inplaytech.nanobeaconthermostat.domain.parser.AdvertisementParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ImportedAdvProfileMatchTest {
    @Test
    fun selectsAdv0WhenBothProfilesIndistinguishable() {
        val adv0 = DeviceProfile(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv0",
            localName = "IN (AdvSet 0)",
            importAdvSetId = 0,
            importCompanyId = 0x0263,
            importRemainingPrefixHex = "03",
            importExpectedMinLen = 12,
        )
        val adv1 = adv0.copy(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv1",
            localName = "IN (AdvSet 1)",
            importAdvSetId = 1,
        )
        val payload = byteArrayOf(0x03, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)
        val parse = AdvertisementParser.ParseResult(0x0263, payload, null, null, null)
        val selected = BLEObserverManager.selectBestImportedMatch(
            listOf(
                ImportedAdvMatch(adv0, 0x0263, payload, parse),
                ImportedAdvMatch(adv1, 0x0263, payload, parse),
            )
        )
        assertEquals("MAC|AA:BB:CC:DD:EE:FF#adv0", selected?.profile?.deviceKey)
    }

    @Test
    fun returnsNoMatchWhenProfilePrefixDoesNotMatch() {
        val payload = byteArrayOf(0x03, 0x01, 0x02)
        val prefix = byteArrayOf(0x04)
        assertFalse(AdvertisementParser.matchesPrefix(payload, prefix))
        assertNull(BLEObserverManager.selectBestImportedMatch(emptyList()))
    }

    @Test
    fun prefersExpectedLengthClosestMatchForAdv1() {
        val adv0 = DeviceProfile(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv0",
            localName = "IN (AdvSet 0)",
            importAdvSetId = 0,
            importCompanyId = 0x0263,
            importRemainingPrefixHex = "03",
            importExpectedMinLen = 20,
        )
        val adv1 = adv0.copy(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv1",
            localName = "IN (AdvSet 1)",
            importAdvSetId = 1,
            importExpectedMinLen = 12,
        )
        val payload = byteArrayOf(0x03, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)
        val parse = AdvertisementParser.ParseResult(0x0263, payload, null, null, null)
        val selected = BLEObserverManager.selectBestImportedMatch(
            listOf(
                ImportedAdvMatch(adv0, 0x0263, payload, parse),
                ImportedAdvMatch(adv1, 0x0263, payload, parse),
            )
        )
        assertEquals("MAC|AA:BB:CC:DD:EE:FF#adv1", selected?.profile?.deviceKey)
    }

    @Test
    fun updatesBothEntriesWhenProfilesIndistinguishable() {
        val adv0 = DeviceProfile(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv0",
            localName = "IN (AdvSet 0)",
            importAdvSetId = 0,
            importCompanyId = 0x0263,
            importRemainingPrefixHex = "03",
            importExpectedMinLen = 12,
            tempDataOffset = 11,
            tempDataLength = 2,
            vccDataOffset = 9,
            vccDataLength = 2,
        )
        val adv1 = adv0.copy(
            deviceKey = "MAC|AA:BB:CC:DD:EE:FF#adv1",
            localName = "IN (AdvSet 1)",
            importAdvSetId = 1,
        )
        val payload = byteArrayOf(0x03, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11)
        val parse = AdvertisementParser.ParseResult(0x0263, payload, 25f, 3.1f, null)
        val selected = BLEObserverManager.matchesToUpdate(
            listOf(
                ImportedAdvMatch(adv0, 0x0263, payload, parse),
                ImportedAdvMatch(adv1, 0x0263, payload, parse),
            )
        )
        assertEquals(2, selected.size)
        assertTrue(selected.any { it.profile.deviceKey.endsWith("#adv0") })
        assertTrue(selected.any { it.profile.deviceKey.endsWith("#adv1") })
    }
}
