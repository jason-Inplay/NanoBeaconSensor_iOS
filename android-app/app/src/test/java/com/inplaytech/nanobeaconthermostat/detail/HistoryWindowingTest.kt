package com.inplaytech.nanobeaconthermostat.detail

import com.inplaytech.nanobeaconthermostat.ui.detail.HistoryWindow
import com.inplaytech.nanobeaconthermostat.ui.detail.HistoryWindowing
import org.junit.Assert.assertEquals
import org.junit.Test

class HistoryWindowingTest {
    @Test
    fun cutoffEpochMsUsesExpectedDurations() {
        val now = 1_700_000_000_000L
        assertEquals(now - 60L * 60L * 1000L, HistoryWindowing.cutoffEpochMs(HistoryWindow.ONE_HOUR, now))
        assertEquals(now - 24L * 60L * 60L * 1000L, HistoryWindowing.cutoffEpochMs(HistoryWindow.TWENTY_FOUR_HOURS, now))
        assertEquals(now - 7L * 24L * 60L * 60L * 1000L, HistoryWindowing.cutoffEpochMs(HistoryWindow.SEVEN_DAYS, now))
    }

    @Test
    fun axisBoundsUsesFixedWindowsFor24hAnd7d() {
        val now = 1_700_000_000_000L
        val earliest = now - 2L * 60L * 60L * 1000L
        val latest = now - 30L * 60L * 1000L

        val bounds24h = HistoryWindowing.axisBounds(
            window = HistoryWindow.TWENTY_FOUR_HOURS,
            nowEpochMs = now,
            earliestSampleEpochMs = earliest,
            latestSampleEpochMs = latest,
        )
        assertEquals(now - 24L * 60L * 60L * 1000L, bounds24h.first)
        assertEquals(now, bounds24h.second)

        val bounds7d = HistoryWindowing.axisBounds(
            window = HistoryWindow.SEVEN_DAYS,
            nowEpochMs = now,
            earliestSampleEpochMs = earliest,
            latestSampleEpochMs = latest,
        )
        assertEquals(now - 7L * 24L * 60L * 60L * 1000L, bounds7d.first)
        assertEquals(now, bounds7d.second)
    }

    @Test
    fun axisBoundsUsesDataRangeForOneHour() {
        val earliest = 1000L
        val latest = 5000L
        val bounds = HistoryWindowing.axisBounds(
            window = HistoryWindow.ONE_HOUR,
            nowEpochMs = 9999L,
            earliestSampleEpochMs = earliest,
            latestSampleEpochMs = latest,
        )
        assertEquals(earliest, bounds.first)
        assertEquals(latest, bounds.second)
    }
}

