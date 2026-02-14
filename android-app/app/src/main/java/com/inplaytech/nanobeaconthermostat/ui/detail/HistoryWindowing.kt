package com.inplaytech.nanobeaconthermostat.ui.detail

object HistoryWindowing {
    fun cutoffEpochMs(window: HistoryWindow, nowEpochMs: Long): Long {
        return when (window) {
            HistoryWindow.ONE_HOUR -> nowEpochMs - 60L * 60L * 1000L
            HistoryWindow.TWENTY_FOUR_HOURS -> nowEpochMs - 24L * 60L * 60L * 1000L
            HistoryWindow.SEVEN_DAYS -> nowEpochMs - 7L * 24L * 60L * 60L * 1000L
        }
    }

    fun axisBounds(
        window: HistoryWindow,
        nowEpochMs: Long,
        earliestSampleEpochMs: Long,
        latestSampleEpochMs: Long,
    ): Pair<Long, Long> {
        return when (window) {
            HistoryWindow.ONE_HOUR -> earliestSampleEpochMs to latestSampleEpochMs
            HistoryWindow.TWENTY_FOUR_HOURS -> (nowEpochMs - 24L * 60L * 60L * 1000L) to nowEpochMs
            HistoryWindow.SEVEN_DAYS -> (nowEpochMs - 7L * 24L * 60L * 60L * 1000L) to nowEpochMs
        }
    }
}

