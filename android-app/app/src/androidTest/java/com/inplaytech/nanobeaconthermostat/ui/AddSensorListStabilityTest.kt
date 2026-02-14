package com.inplaytech.nanobeaconthermostat.ui

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import com.inplaytech.nanobeaconthermostat.app.MainActivity
import org.junit.Rule
import org.junit.Test

class AddSensorListStabilityTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<MainActivity>()

    @Test
    fun addSensorEntryVisible() {
        composeRule.onNodeWithText("Add Sensor").assertIsDisplayed()
    }
}
