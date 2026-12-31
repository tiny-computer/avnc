/*
 * Copyright (c) 2022  Gaurav Ujjwal.
 *
 * SPDX-License-Identifier:  GPL-3.0-or-later
 *
 * See COPYING.txt for more details.
 */

package com.gaurav.avnc.ui.pref

import android.app.Activity
import android.app.Instrumentation
import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.edit
import androidx.core.net.toUri
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.intent.Intents
import androidx.test.espresso.intent.matcher.IntentMatchers
import androidx.test.espresso.matcher.ViewMatchers.withSubstring
import androidx.test.espresso.matcher.ViewMatchers.withText
import androidx.test.ext.junit.rules.ActivityScenarioRule
import androidx.test.filters.SdkSuppress
import com.gaurav.avnc.CleanPrefsRule
import com.gaurav.avnc.R
import com.gaurav.avnc.checkIsDisplayed
import com.gaurav.avnc.checkWillBeDisplayed
import com.gaurav.avnc.doClick
import com.gaurav.avnc.instrumentation
import com.gaurav.avnc.setupFileOpenIntent
import com.gaurav.avnc.targetContext
import com.gaurav.avnc.targetPrefs
import com.gaurav.avnc.ui.prefs.PrefsActivity
import com.gaurav.avnc.util.AppPreferences
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import java.io.File

class ImportExportTest {
    @Rule
    @JvmField
    val prefsRule = CleanPrefsRule()

    @Rule
    @JvmField
    val activityRule = ActivityScenarioRule(PrefsActivity::class.java)

    @Before
    fun openImportExportScreen() {
        onView(withText(R.string.pref_tools)).doClick()
        onView(withText(R.string.pref_import_export)).doClick()
        onView(withText(R.string.title_import)).checkIsDisplayed()
        onView(withText(R.string.title_export)).checkIsDisplayed()
    }

    @Before
    fun initIntents() = Intents.init()

    @After
    fun releaseIntents() = Intents.release()

    @Test
    fun missingFilePickerApp() {
        Intents.intending(IntentMatchers.hasAction(Intent.ACTION_CREATE_DOCUMENT))
                .respondWithFunction { throw ActivityNotFoundException() }

        onView(withText(R.string.title_export)).doClick()
        onView(withSubstring("No app found to choose backup file")).checkWillBeDisplayed()
    }

    @Test
    fun importSettings() {
        // `profiles` is included to verify that legacy server data is ignored.
        val sampleJson = """{ "profiles": [{ "name": "Ignored" }], "preferences": { "gesture_style": "touchpad", "vk_open_with_keyboard": true }}"""
        setupFileOpenIntent(sampleJson)

        onView(withText(R.string.title_import)).doClick()
        onView(withText(R.string.msg_imported)).checkWillBeDisplayed()

        instrumentation.waitForIdleSync()
        val pref = AppPreferences(targetContext)
        assertEquals("touchpad", pref.input.gesture.style)
        assertEquals(true, pref.input.vkOpenWithKeyboard)
    }

    @Test
    @SdkSuppress(minSdkVersion = 28)
    fun exportSettings() {
        val pref = AppPreferences(targetContext)
        pref.input.vkLayout = "Foobar"
        targetPrefs.edit {
            putBoolean("rt_bool", true)
            putString("rt_str", "hello")
            putInt("rt_int", 7)
            putFloat("rt_float", 1.5f)
        }

        // Setup export file
        val file = File.createTempFile("avnc", "test")
        Intents.intending(IntentMatchers.hasAction(Intent.ACTION_CREATE_DOCUMENT))
                .respondWith(Instrumentation.ActivityResult(Activity.RESULT_OK, Intent().setData(file.toUri())))

        onView(withText(R.string.title_export)).doClick()
        onView(withText(R.string.msg_exported)).checkWillBeDisplayed()

        // Verify exported data
        instrumentation.waitForIdleSync()
        val data = file.bufferedReader().use { it.readText() }
        assertTrue(data.contains("vk_keys_layout"))
        assertTrue(data.contains("Foobar"))
        assertTrue(data.contains("rt_bool"))
        assertTrue(data.contains("rt_str"))
        assertTrue(data.contains("rt_int"))
        assertTrue(data.contains("rt_float"))
        assertFalse(data.contains("profiles"))
    }
}
