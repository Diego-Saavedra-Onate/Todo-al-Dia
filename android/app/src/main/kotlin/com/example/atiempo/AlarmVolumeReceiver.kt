package com.example.atiempo

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import kotlin.math.roundToInt

class AlarmVolumeReceiver : BroadcastReceiver() {

    companion object {
        const val ACTION_BOOST = "com.example.atiempo.ACTION_BOOST_VOLUME"
        const val ACTION_RESTORE = "com.example.atiempo.ACTION_RESTORE_VOLUME"
        const val EXTRA_PERCENT = "volume_percent"
        private const val PREFS_NAME = "atiempo_volume_prefs"
        private const val KEY_PREV_VOL = "previous_alarm_volume"

        fun scheduleBoost(context: Context, triggerAtMillis: Long, percent: Int, requestCode: Int) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AlarmVolumeReceiver::class.java).apply {
                action = ACTION_BOOST
                putExtra(EXTRA_PERCENT, percent.coerceIn(70, 100))
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
                } else {
                    val info = AlarmManager.AlarmClockInfo(triggerAtMillis, pendingIntent)
                    alarmManager.setAlarmClock(info, pendingIntent)
                }
            } catch (_: Exception) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pendingIntent)
            }
        }

        fun cancelBoost(context: Context, requestCode: Int) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, AlarmVolumeReceiver::class.java).apply {
                action = ACTION_BOOST
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pendingIntent != null) {
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }

        fun boostNowAndScheduleRestore(context: Context, percent: Int, durationMs: Long = 20000L) {
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

            val currentVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val targetVol = ((maxVol * percent.coerceIn(70, 100)) / 100.0)
                .roundToInt()
                .coerceIn(1, maxVol)

            if (!prefs.contains(KEY_PREV_VOL)) {
                prefs.edit().putInt(KEY_PREV_VOL, currentVol).apply()
            }

            try {
                audioManager.setStreamVolume(AudioManager.STREAM_ALARM, targetVol, 0)
            } catch (_: Exception) {
            }

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val restoreIntent = Intent(context, AlarmVolumeReceiver::class.java).apply {
                action = ACTION_RESTORE
            }
            val restorePending = PendingIntent.getBroadcast(
                context,
                889900,
                restoreIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val restoreAt = System.currentTimeMillis() + durationMs
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, restoreAt, restorePending)
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, restoreAt, restorePending)
                }
            } catch (_: Exception) {
                alarmManager.set(AlarmManager.RTC_WAKEUP, restoreAt, restorePending)
            }
        }

        fun restoreNow(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (!prefs.contains(KEY_PREV_VOL)) return

            val prevVol = prefs.getInt(KEY_PREV_VOL, -1)
            prefs.edit().remove(KEY_PREV_VOL).apply()

            if (prevVol >= 0) {
                try {
                    val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    audioManager.setStreamVolume(AudioManager.STREAM_ALARM, prevVol, 0)
                } catch (_: Exception) {
                }
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            ACTION_BOOST -> {
                val percent = intent.getIntExtra(EXTRA_PERCENT, 100)
                boostNowAndScheduleRestore(context, percent, 20000L)
            }
            ACTION_RESTORE -> {
                restoreNow(context)
            }
        }
    }
}