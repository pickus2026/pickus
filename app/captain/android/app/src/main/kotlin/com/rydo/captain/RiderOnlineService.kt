package com.rydo.captain

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/** User-started online shift: keeps GPS and offer alerts alive across other apps. */
class RiderOnlineService : Service(), LocationListener {
    companion object {
        var current: RiderOnlineService? = null
            private set
        @Volatile var appVisible = true
        private const val CHANNEL = "pickus_online"
        private const val NOTICE = 4101
    }

    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadScheduledExecutor()
    private lateinit var overlay: RiderOverlay
    private lateinit var locations: LocationManager
    @Volatile private var session = ""
    @Volatile private var apiUrl = ""
    @Volatile private var generation = 0
    @Volatile private var latestLocation: Location? = null
    private var lastUploadedAt = 0L
    private val dismissed = ConcurrentHashMap.newKeySet<String>()
    private var activeOffer: String? = null
    var sessionExpired = false
        private set

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        current = this
        overlay = RiderOverlay(applicationContext)
        locations = getSystemService(LOCATION_SERVICE) as LocationManager
        if (Build.VERSION.SDK_INT >= 26) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(
                NotificationChannel(CHANNEL, "Rider online status", NotificationManager.IMPORTANCE_LOW)
            )
        }
        worker.scheduleWithFixedDelay({ poll() }, 1, 3, TimeUnit.SECONDS)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val token = intent?.getStringExtra("token")
        val base = intent?.getStringExtra("apiUrl")
        if (token.isNullOrBlank() || base.isNullOrBlank() ||
            !base.startsWith("https://") ||
            checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) != PackageManager.PERMISSION_GRANTED) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (session != token || apiUrl != base) {
            generation++
            dismissed.clear()
            clearOffer()
        }
        session = token
        sessionExpired = false
        overlay.setSessionExpired(false)
        apiUrl = base.trimEnd('/')
        try {
            val notification = notice("You're online. Listening for nearby orders.")
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTICE, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(NOTICE, notification)
            }
            startLocation()
            overlay.show()
        } catch (_: SecurityException) {
            stopSelf()
        }
        // Credentials stay only in memory. A force stop requires reopening the app.
        return START_NOT_STICKY
    }

    private fun notice(text: String): Notification {
        val open = PendingIntent.getActivity(this, 0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(this)
        return builder.setSmallIcon(R.drawable.ic_stat_pickus)
            .setContentTitle(if (sessionExpired) "Pickus Rider • Sign in required" else "Pickus Rider • Online").setContentText(text)
            .setContentIntent(open).setOngoing(true).setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_SERVICE).build()
    }

    private fun updateNotice(text: String) {
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(NOTICE, notice(text))
    }

    @Suppress("MissingPermission")
    private fun startLocation() {
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            if (locations.isProviderEnabled(provider)) {
                locations.requestLocationUpdates(provider, 10000L, 10f, this, Looper.getMainLooper())
                locations.getLastKnownLocation(provider)?.let { onLocationChanged(it) }
            }
        }
    }

    override fun onLocationChanged(location: Location) {
        val prior = latestLocation
        if (prior == null || location.time > prior.time ||
            (location.time == prior.time && location.accuracy < prior.accuracy)) {
            latestLocation = location
        }
    }
    override fun onProviderEnabled(provider: String) { startLocation() }
    override fun onProviderDisabled(provider: String) { latestLocation = null; clearOffer() }
    @Deprecated("Deprecated by Android")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    fun refreshOverlay() { overlay.show() }
    fun setOverlayEnabled(enabled: Boolean) { overlay.setEnabled(enabled) }
    fun foreground(visible: Boolean) {
        appVisible = visible
        if (visible) overlay.silence() else clearOffer()
        overlay.show()
    }
    fun offer(id: String?, duration: Int) {
        if (sessionExpired) return
        if (id != null && dismissed.contains(id)) { clearOffer(); return }
        activeOffer = id
        overlay.alert(id, duration, sound = !appVisible)
    }
    fun dismiss(id: String) {
        dismissed.add(id)
        if (activeOffer == id) clearOffer()
    }
    private fun clearOffer() {
        activeOffer = null
        overlay.alert(null, 0)
    }

    fun expireSession() {
        generation++
        session = ""
        sessionExpired = true
        latestLocation = null
        locations.removeUpdates(this)
        clearOffer()
        overlay.setSessionExpired(true)
        updateNotice("Session expired. Open Rider and sign in again. Orders are paused.")
    }

    private fun utc(millis: Long): String = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        .apply { timeZone = TimeZone.getTimeZone("UTC") }.format(Date(millis))

    private fun expiry(value: String): Long {
        return try {
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
                .apply { timeZone = TimeZone.getTimeZone("UTC") }.parse(value)?.time ?: 0L
        } catch (_: Exception) { 0L }
    }

    private class ApiFailure(val code: Int) : Exception()

    private fun request(base: String, token: String, path: String, data: JSONObject? = null): String {
        val connection = URL("$base/api/v1$path").openConnection() as HttpURLConnection
        try {
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 8000
            connection.readTimeout = 8000
            connection.setRequestProperty("Authorization", "Bearer $token")
            connection.setRequestProperty("Accept", "application/json")
            if (data != null) {
                connection.requestMethod = "PUT"
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(data.toString().toByteArray(Charsets.UTF_8)) }
            }
            val code = connection.responseCode
            if (code !in 200..299) throw ApiFailure(code)
            return connection.inputStream.bufferedReader().use { it.readText() }
        } finally { connection.disconnect() }
    }

    private fun poll() {
        if (appVisible || session.isEmpty()) return
        val expectedGeneration = generation
        val token = session
        val base = apiUrl
        try {
            val state = JSONObject(request(base, token, "/captain/dispatch"))
            if (!state.optBoolean("online")) {
                main.post { if (generation == expectedGeneration) stopSelf() }
                return
            }
            val point = latestLocation
            if (point == null || System.currentTimeMillis() - point.time > 120000 || point.accuracy > 200) {
                main.post { if (generation == expectedGeneration) {
                    clearOffer()
                    updateNotice("Waiting for precise GPS to find nearby orders.")
                } }
                return
            }
            if (System.currentTimeMillis() - lastUploadedAt >= 10000) {
                request(base, token, "/captain/location", JSONObject()
                    .put("latitude", point.latitude).put("longitude", point.longitude)
                    .put("accuracy", point.accuracy.toDouble()).put("capturedAt", utc(point.time)))
                lastUploadedAt = System.currentTimeMillis()
            }
            val orders = JSONArray(request(base, token, "/orders?status=requested"))
            var id: String? = null
            var remaining = 0
            for (i in 0 until orders.length()) {
                val order = orders.getJSONObject(i)
                val candidate = order.optString("id")
                val duration = expiry(order.optString("expiresAt")) - System.currentTimeMillis()
                if (candidate.isNotEmpty() && !dismissed.contains(candidate) && duration > 0) {
                    id = candidate
                    remaining = duration.coerceAtMost(1800000).toInt()
                    break
                }
            }
            main.post {
                if (generation == expectedGeneration && !appVisible && session == token) {
                    offer(id, remaining)
                    updateNotice(if (id == null) "You're online. Listening for nearby orders." else "New order available. Tap to open Rider.")
                }
            }
        } catch (error: Exception) {
            main.post { if (generation == expectedGeneration) {
                clearOffer()
                if (error is ApiFailure && error.code == 401) expireSession()
                else if (error is ApiFailure && error.code == 403) stopSelf()
                else updateNotice("Connection interrupted. Retrying nearby orders…")
            } }
        }
    }

    override fun onDestroy() {
        generation++
        session = ""
        worker.shutdownNow()
        main.removeCallbacksAndMessages(null)
        locations.removeUpdates(this)
        overlay.hide()
        current = null
        super.onDestroy()
    }
}
