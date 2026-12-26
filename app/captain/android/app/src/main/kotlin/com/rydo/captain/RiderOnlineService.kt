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
import android.media.AudioManager
import android.os.Vibrator
import android.os.VibrationEffect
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
        private const val ORDER_CHANNEL = "pickus_floating_orders"
        private const val NOTICE = 4101
        private const val ORDER_NOTICE = 4102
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
    private var acceptingOffer: String? = null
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
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(
                NotificationChannel(ORDER_CHANNEL, "New delivery orders", NotificationManager.IMPORTANCE_HIGH)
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
        val now = System.currentTimeMillis()
        if (location.accuracy > 200 || location.time > now + 10000 || now - location.time > 120000) return
        if (prior == null || now - prior.time > 120000 || location.accuracy < prior.accuracy ||
            (location.accuracy == prior.accuracy && location.time > prior.time)) {
            latestLocation = location
        }
    }
    override fun onProviderEnabled(provider: String) { startLocation() }
    override fun onProviderDisabled(provider: String) {
        if (!locations.isProviderEnabled(LocationManager.GPS_PROVIDER) &&
            !locations.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
            latestLocation = null
            clearOffer()
            overlay.setPaused(true)
        }
    }
    @Deprecated("Deprecated by Android")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    fun refreshOverlay() { overlay.show() }
    fun setOverlayEnabled(enabled: Boolean) { overlay.setEnabled(enabled) }
    fun foreground(visible: Boolean) {
        appVisible = visible
        if (visible) clearOffer()
        overlay.show()
    }
    fun offer(id: String?, duration: Int, distanceKm: Double? = null, earnings: Double? = null) {
        if (sessionExpired) return
        if (id != null && dismissed.contains(id)) { clearOffer(); return }
        if (acceptingOffer != null) return
        activeOffer = id
        overlay.alert(id, duration, distanceKm, earnings, sound = !appVisible) { acceptOffer(it) }
        if (id != null && !appVisible && (!overlay.enabled() || !overlay.allowed())) {
            val open = PendingIntent.getActivity(this, 1,
                Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, ORDER_CHANNEL)
                else @Suppress("DEPRECATION") Notification.Builder(this)
            val notification = builder.setSmallIcon(R.drawable.ic_stat_pickus)
                .setContentTitle("New Pickus order")
                .setContentText("Tap to review and accept before it expires.")
                .setContentIntent(open).setAutoCancel(true)
                .setCategory(Notification.CATEGORY_CALL).build()
            if (Build.VERSION.SDK_INT < 33 ||
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).notify(ORDER_NOTICE, notification)
            }
        }
    }
    fun dismiss(id: String) {
        dismissed.add(id)
        if (activeOffer == id) clearOffer()
    }
    private fun clearOffer() {
        activeOffer = null
        overlay.alert(null, 0, null, null)
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(ORDER_NOTICE)
    }

    private fun acceptOffer(id: String) {
        if (id != activeOffer || acceptingOffer != null || session.isBlank()) return
        acceptingOffer = id
        overlay.accepting()
        val token = session
        val base = apiUrl
        val expectedGeneration = generation
        worker.execute {
            try {
                val connection = URL("$base/api/v1/orders/${java.net.URLEncoder.encode(id, "UTF-8")}/actions/accepted")
                    .openConnection() as HttpURLConnection
                val code = try {
                    connection.requestMethod = "POST"
                    connection.connectTimeout = 8000
                    connection.readTimeout = 8000
                    connection.doOutput = true
                    connection.setRequestProperty("Authorization", "Bearer $token")
                    connection.setRequestProperty("Content-Type", "application/json")
                    connection.outputStream.use { it.write("{}".toByteArray()) }
                    connection.responseCode
                } finally { connection.disconnect() }
                main.post {
                    if (generation != expectedGeneration || acceptingOffer != id) return@post
                    acceptingOffer = null
                    if (code in 200..299) {
                        dismissed.add(id)
                        getSharedPreferences("rider_overlay", MODE_PRIVATE).edit()
                            .putString("accepted_order", id).apply()
                        overlay.accepted()
                        activeOffer = null
                        updateNotice("Order accepted. Tap to open delivery.")
                    } else {
                        if (code == 404 || code == 409) { dismissed.add(id); clearOffer() }
                        else overlay.acceptFailed("Could not accept. Open Rider to retry.")
                    }
                }
            } catch (_: Exception) {
                main.post { if (generation == expectedGeneration && acceptingOffer == id) {
                    acceptingOffer = null
                    // An uncertain POST result must be verified in the app before retrying.
                    dismissed.add(id)
                    clearOffer()
                    updateNotice("Check Rider for the order acceptance result.")
                } }
            }
        }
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
            if (Build.VERSION.SDK_INT >= 26) java.time.Instant.parse(value).toEpochMilli()
            else SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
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
                    overlay.setPaused(true)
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
            var distanceKm: Double? = null
            var earnings: Double? = null
            for (i in 0 until orders.length()) {
                val order = orders.getJSONObject(i)
                val candidate = order.optString("id")
                val duration = expiry(order.optString("expiresAt")) - System.currentTimeMillis()
                if (candidate.isNotEmpty() && !dismissed.contains(candidate) && duration > 0) {
                    id = candidate
                    remaining = duration.coerceAtMost(1800000).toInt()
                    distanceKm = order.optDouble("deliveryKm").takeIf { it.isFinite() && it >= 0 }
                    earnings = order.optDouble("fee").takeIf { it.isFinite() && it >= 0 }
                    break
                }
            }
            main.post {
                if (generation == expectedGeneration && !appVisible && session == token) {
                    overlay.setPaused(false)
                    offer(id, remaining, distanceKm, earnings)
                    updateNotice(if (id == null) "You're online. Listening for nearby orders." else "New order available. Tap to open Rider.")
                }
            }
        } catch (error: Exception) {
            main.post { if (generation == expectedGeneration) {
                clearOffer()
                overlay.setPaused(true)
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
