package com.example.atiempo

import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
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

                    "isBatteryOptimizationIgnored" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }

                    "openBatteryOptimizationSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallback)
                            result.success(false)
                        }
                    }

                    "scheduleNativeVolumeBoost" -> {
                        val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong() ?: 0L
                        val percent = call.argument<Int>("percent") ?: 100
                        val requestCode = call.argument<Int>("requestCode") ?: 0
                        if (triggerAtMillis > System.currentTimeMillis()) {
                            AlarmVolumeReceiver.scheduleBoost(
                                applicationContext,
                                triggerAtMillis,
                                percent,
                                requestCode
                            )
                        }
                        result.success(true)
                    }

                    "cancelNativeVolumeBoost" -> {
                        val requestCode = call.argument<Int>("requestCode") ?: 0
                        AlarmVolumeReceiver.cancelBoost(applicationContext, requestCode)
                        result.success(true)
                    }

                    "boostVolumeNow" -> {
                        val percent = call.argument<Int>("percent") ?: 100
                        val durationMs = call.argument<Number>("durationMs")?.toLong() ?: 20000L
                        AlarmVolumeReceiver.boostNowAndScheduleRestore(
                            applicationContext,
                            percent,
                            durationMs
                        )
                        result.success(true)
                    }

                    "restoreVolumeNow" -> {
                        AlarmVolumeReceiver.restoreNow(applicationContext)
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