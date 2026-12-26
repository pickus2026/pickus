package com.rydo.captain

import android.content.Intent
import android.net.Uri
import android.media.AudioManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.AlertDialog
import android.os.BatteryManager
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

    private fun requestOverlayPermission() {
        AlertDialog.Builder(this)
            .setTitle("Allow floating rider logo")
            .setMessage("Show the rider logo over other apps while online and blink for new orders. On the next screen, select Pickus Rider and allow Display over other apps. Tap × on the logo anytime to hide it.")
            .setPositiveButton("Open Settings") { _, _ ->
                try {
                    startActivity(Intent(android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:$packageName")))
                } catch (_: Exception) { RiderOnlineService.current?.setOverlayEnabled(false) }
            }
            .setNegativeButton("Not now") { _, _ ->
                applicationContext.getSharedPreferences("rider_overlay", MODE_PRIVATE)
                    .edit().putBoolean("enabled", false).apply()
                RiderOnlineService.current?.setOverlayEnabled(false)
            }
            .show()
    }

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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.rydo.captain/battery")
            .setMethodCallHandler { call, result ->
                if (call.method != "level") {
                    result.notImplemented()
                } else {
                    val level = (getSystemService(BATTERY_SERVICE) as BatteryManager)
                        .getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                    if (level in 0..100) result.success(level)
                    else result.error("BATTERY_UNAVAILABLE", "Could not read battery level.", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.rydo.captain/overlay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(riderOverlay.enabled() && riderOverlay.allowed())
                    "takeAcceptedOrder" -> {
                        val prefs = applicationContext.getSharedPreferences("rider_overlay", MODE_PRIVATE)
                        val id = prefs.getString("accepted_order", null)
                        result.success(id)
                    }
                    "acknowledgeAcceptedOrder" -> {
                        val prefs = applicationContext.getSharedPreferences("rider_overlay", MODE_PRIVATE)
                        if (prefs.getString("accepted_order", null) == call.arguments as? String) {
                            prefs.edit().remove("accepted_order").apply()
                        }
                        result.success(null)
                    }
                    "offer" -> {
                        RiderOnlineService.current?.offer(call.argument<String>("id"), call.argument<Int>("duration") ?: 0)
                        result.success(null)
                    }
                    "dismiss" -> {
                        (call.arguments as? String)?.let { RiderOnlineService.current?.dismiss(it) }
                        result.success(null)
                    }
                    "setOnline" -> {
                        if (call.argument<Boolean>("online") != true) {
                            if (RiderOnlineService.current?.sessionExpired != true) {
                                stopService(Intent(this, RiderOnlineService::class.java))
                            }
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        val token = call.argument<String>("token")
                        val apiUrl = call.argument<String>("apiUrl")
                        if (token.isNullOrBlank() || apiUrl.isNullOrBlank()) {
                            result.error("ONLINE_SESSION", "Sign in before enabling online alerts.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(this, RiderOnlineService::class.java)
                                .putExtra("token", token).putExtra("apiUrl", apiUrl)
                            if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
                            if (call.argument<Boolean>("requestPermission") == true && riderOverlay.enabled() && !riderOverlay.allowed()) {
                                requestOverlayPermission()
                            }
                            result.success(riderOverlay.enabled() && riderOverlay.allowed())
                        } catch (_: Exception) {
                            result.error("ONLINE_ALERTS", "Could not start online alerts. Check location permission.", null)
                        }
                    }
                    "sessionEnded" -> {
                        if (call.arguments == true) RiderOnlineService.current?.expireSession()
                        else stopService(Intent(this, RiderOnlineService::class.java))
                        result.success(null)
                    }
                    "setEnabled" -> {
                        val enabled = call.arguments == true
                        applicationContext.getSharedPreferences("rider_overlay", MODE_PRIVATE)
                            .edit().putBoolean("enabled", enabled).apply()
                        RiderOnlineService.current?.setOverlayEnabled(enabled)
                        if (enabled && !riderOverlay.allowed()) {
                            try {
                                requestOverlayPermission()
                            } catch (_: Exception) {
                                RiderOnlineService.current?.setOverlayEnabled(false)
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
                if (call.method == "success") {
                    val audio = getSystemService(AUDIO_SERVICE) as AudioManager
                    if (audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                        try {
                            val tone = android.media.ToneGenerator(AudioManager.STREAM_NOTIFICATION, 35)
                            tone.startTone(android.media.ToneGenerator.TONE_PROP_ACK, 220)
                            android.os.Handler(mainLooper).postDelayed({ tone.release() }, 350)
                        } catch (_: RuntimeException) { }
                    }
                    result.success(null)
                    return@setMethodCallHandler
                }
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
        stopOrderAlert()
        super.onDestroy()
    }

    override fun onStart() {
        super.onStart()
        RiderOnlineService.appVisible = true
        RiderOnlineService.current?.foreground(true)
    }

    override fun onResume() {
        super.onResume()
        RiderOnlineService.current?.refreshOverlay()
    }

    override fun onStop() {
        super.onStop()
        RiderOnlineService.appVisible = false
        RiderOnlineService.current?.foreground(false)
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
