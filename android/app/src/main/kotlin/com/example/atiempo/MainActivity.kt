package com.example.atiempo

import android.app.Activity
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "atiempo/ringtone_picker"
    private val RINGTONE_REQUEST_CODE = 4091
    private val AUDIO_FILE_REQUEST_CODE = 4092
    private var pendingResult: MethodChannel.Result? = null

    private var alarmPlayer: MediaPlayer? = null
    private var previousAlarmVolume: Int = -1
    private val stopHandler = Handler(Looper.getMainLooper())
    private val stopRunnable = Runnable { stopLoudAlarmInternal() }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isDndAccessGranted" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.isNotificationPolicyAccessGranted)
                    }

                    "openDndSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                            result.success(false)
                        }
                    }

                    "isNotificationListenerGranted" -> {
                        val cn = ComponentName(this, AlarmBoostListenerService::class.java)
                        val flat = Settings.Secure.getString(
                            contentResolver,
                            "enabled_notification_listeners"
                        ) ?: ""
                        result.success(flat.contains(cn.flattenToString()))
                    }

                    "openNotificationListenerSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                            result.success(false)
                        }
                    }

                    "playLoudAlarm" -> {
                        val uriStr = call.argument<String>("uri")
                        val durationMs = call.argument<Int>("durationMs") ?: 15000
                        playLoudAlarmInternal(uriStr, durationMs.toLong())
                        result.success(true)
                    }

                    "stopLoudAlarm" -> {
                        stopLoudAlarmInternal()
                        result.success(true)
                    }

                    "pickSystemRingtone" -> {
                        if (pendingResult != null) {
                            result.error("ALREADY_ACTIVE", "Selector ya abierto", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val currentUriStr = call.argument<String>("existingUri")
                        val existingUri = if (!currentUriStr.isNullOrEmpty()) {
                            Uri.parse(currentUriStr)
                        } else {
                            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        }

                        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALL)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Seleccionar tono del sistema")
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                            putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, existingUri)
                        }
                        startActivityForResult(intent, RINGTONE_REQUEST_CODE)
                    }

                    "pickAudioFile" -> {
                        if (pendingResult != null) {
                            result.error("ALREADY_ACTIVE", "Selector ya abierto", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "audio/*"
                        }
                        startActivityForResult(intent, AUDIO_FILE_REQUEST_CODE)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun playLoudAlarmInternal(uriStr: String?, durationMs: Long) {
        stopLoudAlarmInternal()
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            previousAlarmVolume = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            audioManager.setStreamVolume(AudioManager.STREAM_ALARM, maxVol, 0)

            val targetUri: Uri = if (!uriStr.isNullOrEmpty()) {
                Uri.parse(uriStr)
            } else {
                RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            }

            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

            alarmPlayer = MediaPlayer().apply {
                setAudioAttributes(attrs)
                setDataSource(applicationContext, targetUri)
                isLooping = true
                setVolume(1.0f, 1.0f)
                prepare()
                start()
            }

            stopHandler.postDelayed(stopRunnable, durationMs)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun stopLoudAlarmInternal() {
        stopHandler.removeCallbacks(stopRunnable)
        try {
            alarmPlayer?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Exception) {
        } finally {
            alarmPlayer = null
        }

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
        stopLoudAlarmInternal()
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != RINGTONE_REQUEST_CODE && requestCode != AUDIO_FILE_REQUEST_CODE) return

        val result = pendingResult
        pendingResult = null
        if (result == null) return

        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }

        if (requestCode == RINGTONE_REQUEST_CODE) {
            val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            }

            if (uri != null) {
                val ringtone = RingtoneManager.getRingtone(this, uri)
                val title = ringtone?.getTitle(this) ?: "Tono del sistema"
                result.success(mapOf("uri" to uri.toString(), "title" to title))
            } else {
                result.success(null)
            }
            return
        }

        if (requestCode == AUDIO_FILE_REQUEST_CODE) {
            val uri: Uri? = data.data
            if (uri == null) {
                result.success(null)
                return
            }

            try {
                val fileName = getDisplayName(uri) ?: "tono_personalizado.mp3"
                val tonesDir = File(filesDir, "custom_tones")
                if (!tonesDir.exists()) tonesDir.mkdirs()

                tonesDir.listFiles()?.forEach { it.delete() }

                val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                val destFile = File(tonesDir, "${System.currentTimeMillis()}_$safeName")

                contentResolver.openInputStream(uri)?.use { input ->
                    FileOutputStream(destFile).use { output ->
                        input.copyTo(output)
                    }
                }

                result.success(
                    mapOf(
                        "uri" to Uri.fromFile(destFile).toString(),
                        "title" to fileName
                    )
                )
            } catch (e: Exception) {
                result.error("AUDIO_COPY_ERROR", e.message, null)
            }
        }
    }

    private fun getDisplayName(uri: Uri): String? {
        var name: String? = null
        contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (cursor.moveToFirst() && nameIndex >= 0) {
                name = cursor.getString(nameIndex)
            }
        }
        return name
    }
}