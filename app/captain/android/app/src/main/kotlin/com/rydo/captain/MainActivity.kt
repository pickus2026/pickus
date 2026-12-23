package com.rydo.captain

import android.content.Intent
import android.net.Uri
import android.media.AudioManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Bundle
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val riderOverlay by lazy { RiderOverlay(applicationContext) }
    private val orderTone by lazy { OrderSound(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(
                NotificationChannel("pickus_announcements", "Pickus notifications", NotificationManager.IMPORTANCE_DEFAULT)
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.rydo.captain/overlay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(riderOverlay.enabled() && riderOverlay.allowed())
                    "offer" -> {
                        riderOverlay.alert(call.argument<String>("id"), call.argument<Int>("duration") ?: 0)
                        result.success(null)
                    }
                    "setEnabled" -> {
                        val enabled = call.arguments == true
                        riderOverlay.setEnabled(enabled)
                        if (enabled && !riderOverlay.allowed()) {
                            try {
                                startActivity(Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")))
                            } catch (_: Exception) {
                                riderOverlay.setEnabled(false)
                                result.error("OVERLAY_SETTINGS", "Could not open overlay permission settings.", null)
                                return@setMethodCallHandler
                            }
                        }
                        result.success(riderOverlay.enabled() && riderOverlay.allowed())
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.rydo.captain/order_alert")
            .setMethodCallHandler { call, result ->
                if (call.method == "stop") {
                    stopOrderAlert()
                    result.success(null)
                    return@setMethodCallHandler
                }
                if (call.method != "play" && call.method != "start") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                    val continuous = call.method == "start"
                    val duration = (call.arguments as? Number)?.toInt()?.coerceIn(1, 1800000) ?: 650
                    val toneStarted = orderTone.start(if (continuous) duration else 5000, continuous)
                    val vibrator = getSystemService(VIBRATOR_SERVICE) as Vibrator
                    if (vibrator.hasVibrator()) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            vibrator.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 220, 140, 320), -1))
                        } else {
                            @Suppress("DEPRECATION")
                            vibrator.vibrate(longArrayOf(0, 220, 140, 320), -1)
                        }
                    }
                    result.success(mapOf(
                        "toneStarted" to toneStarted,
                        "notificationVolume" to audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION),
                        "vibratorAvailable" to vibrator.hasVibrator()
                    ))
                } catch (error: Exception) {
                    result.error("ORDER_ALERT_FAILED", error.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.rydo.captain/google_maps")
            .setMethodCallHandler { call, result ->
                if (call.method == "openPhone") {
                    val phone = call.arguments as? String
                    if (phone == null || !Regex("^\\+?[0-9]{7,15}$").matches(phone)) {
                        result.error("INVALID_PHONE", "Invalid phone number", null)
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", phone, null)))
                        result.success(true)
                    } catch (_: Exception) { result.success(false) }
                    return@setMethodCallHandler
                }
                if (call.method != "openDirections") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val url = call.arguments as? String
                val uri = url?.let { Uri.parse(it) }
                if (uri?.scheme != "https" || uri.host != "www.google.com" || uri.path != "/maps/dir/") {
                    result.error("INVALID_URL", "Invalid Google Maps URL", null)
                    return@setMethodCallHandler
                }
                try {
                    val destination = uri.getQueryParameter("destination")
                    if (destination.isNullOrBlank()) {
                        result.error("INVALID_URL", "Missing navigation destination", null)
                        return@setMethodCallHandler
                    }
                    val navigationUri = Uri.parse("google.navigation:q=${Uri.encode(destination)}&mode=d")
                    try {
                        startActivity(Intent(Intent.ACTION_VIEW, navigationUri).setPackage("com.google.android.apps.maps"))
                    } catch (_: android.content.ActivityNotFoundException) {
                        startActivity(Intent(Intent.ACTION_VIEW, uri))
                    }
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
    }

    override fun onDestroy() {
        riderOverlay.hide()
        stopOrderAlert()
        orderTone?.release()
        orderTone = null
        super.onDestroy()
    }

    override fun onStart() {
        super.onStart()
        riderOverlay.hide()
    }

    override fun onStop() {
        super.onStop()
        if (!isFinishing && !isChangingConfigurations) riderOverlay.show()
    }

    private fun stopOrderAlert() {
        orderTone.stop()
        (getSystemService(VIBRATOR_SERVICE) as Vibrator).cancel()
    }

    override fun onPause() {
        stopOrderAlert()
        super.onPause()
    }
}
