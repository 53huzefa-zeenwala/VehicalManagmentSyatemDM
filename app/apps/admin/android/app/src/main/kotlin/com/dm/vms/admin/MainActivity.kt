package com.dm.vms.admin

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createAlertsChannel()
    }

    /**
     * The channel the API sends every push to (D-061, "dm_alerts"): high importance, so reminders and requests
     * show as a banner with sound. Creating it again is harmless; the person's own settings for it are kept.
     */
    private fun createAlertsChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel("dm_alerts", "Trips and requests", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Reminders, transfers, trip changes and emergency requests"
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
