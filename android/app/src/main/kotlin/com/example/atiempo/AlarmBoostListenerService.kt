package com.example.atiempo

import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class AlarmBoostListenerService : NotificationListenerService() {

    private var previousAlarmVolume: Int = -1
    private val restoreHandler = Handler(Looper.getMainLooper())
    private val restoreRunnable = Runnable { restoreVolume() }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName != packageName) return

        val channelId = sbn.notification?.channelId ?: ""
        if (channelId.startsWith("atiempo_alarmas_")) {
            boostAlarmVolume(16000L)
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName != packageName) return

        val channelId = sbn.notification?.channelId ?: ""
        if (channelId.startsWith("atiempo_alarmas_")) {
            restoreVolume()
        }
    }

    private fun boostAlarmVolume(durationMs: Long) {
        restoreHandler.removeCallbacks(restoreRunnable)
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val currentVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)

            if (previousAlarmVolume < 0) {
                previousAlarmVolume = currentVol
            }
            if (currentVol < maxVol) {
                audioManager.setStreamVolume(AudioManager.STREAM_ALARM, maxVol, 0)
            }
            restoreHandler.postDelayed(restoreRunnable, durationMs)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun restoreVolume() {
        restoreHandler.removeCallbacks(restoreRunnable)
        if (previousAlarmVolume >= 0) {
            try {
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                audioManager.setStreamVolume(AudioManager.STREAM_ALARM, previousAlarmVolume, 0)
            } catch (_: Exception) {
            }
            previousAlarmVolume = -1
        }
    }

    override fun onDestroy() {
        restoreVolume()
        super.onDestroy()
    }
}