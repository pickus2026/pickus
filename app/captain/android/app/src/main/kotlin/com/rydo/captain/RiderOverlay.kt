package com.rydo.captain

import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.ImageView
import android.widget.FrameLayout
import android.widget.TextView
import android.widget.LinearLayout
import android.widget.Button
import android.view.View
import kotlin.math.abs
import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.os.Handler
import android.os.Looper
import android.media.AudioManager
import android.os.Vibrator
import android.os.VibrationEffect

/** Online rider shortcut, owned by the foreground service across app screens. */
class RiderOverlay(private val context: Context) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var bubble: FrameLayout? = null
    private var logo: ImageView? = null
    private var details: FrameLayout? = null
    private var offerArtwork: FloatingOfferView? = null
    private var closeControl: View? = null
    private var acceptButton: Button? = null
    private var statusDot: View? = null
    private var paused = false
    private var params: WindowManager.LayoutParams? = null
    private var expansion: ValueAnimator? = null
    private var acceptAction: ((String) -> Unit)? = null
    private var blinking: ObjectAnimator? = null
    private val tone = OrderSound(context)
    private var offerId: String? = null
    private var sessionExpired = false
    private val handler = Handler(Looper.getMainLooper())
    private val expire = Runnable { clearAlert() }

    fun alert(id: String?, duration: Int, distanceKm: Double?, earnings: Double?, sound: Boolean = true,
              onAccept: ((String) -> Unit)? = null) {
        if (id == null || duration <= 0 || sessionExpired) { clearAlert(); return }
        show()
        if (!sound) tone.stop()
        if (!enabled() || !allowed() || bubble == null) return
        if (offerId == id) return
        clearAlert()
        offerId = id
        acceptAction = onAccept
        offerArtwork?.distance = distanceKm?.let { String.format(java.util.Locale.US, "%.1f km", it) } ?: "— km"
        offerArtwork?.earnings = earnings?.let { String.format(java.util.Locale.US, "₹%.2f", it) } ?: "₹—"
        acceptButton?.isEnabled = true
        offerArtwork?.action = "Accept"
        acceptButton?.contentDescription = "Accept order, ${offerArtwork?.distance}, earnings ${offerArtwork?.earnings}"
        acceptButton?.setOnClickListener { offerId?.let { acceptAction?.invoke(it) } }
        details?.visibility = View.VISIBLE
        logo?.visibility = View.GONE
        closeControl?.visibility = View.GONE
        statusDot?.visibility = View.GONE
        bubble?.background = null
        resize(expandedWidth())
        logo?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.TRANSPARENT)
            setStroke((3 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1), Color.rgb(37, 99, 235))
        }
        blinking = ObjectAnimator.ofFloat(logo, "alpha", 1f, .25f, 1f).apply {
            this.duration = 1200
            repeatCount = ValueAnimator.INFINITE
            start()
        }
        try {
            if (sound) {
                val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
                if (audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) tone.start(duration.coerceAtMost(1800000), true)
                if (audio.ringerMode != AudioManager.RINGER_MODE_SILENT) {
                    val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                    if (vibrator.hasVibrator()) {
                        if (Build.VERSION.SDK_INT >= 26) vibrator.vibrate(VibrationEffect.createOneShot(180, VibrationEffect.DEFAULT_AMPLITUDE))
                        else { @Suppress("DEPRECATION") vibrator.vibrate(180) }
                    }
                }
            }
        } catch (_: RuntimeException) { }
        handler.postDelayed(expire, duration.coerceAtMost(1800000).toLong())
    }

    fun silence() { tone.stop() }

    fun setPaused(value: Boolean) {
        paused = value
        statusDot?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(if (value) Color.rgb(245, 158, 11) else Color.rgb(34, 197, 94))
            setStroke((2 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1), Color.WHITE)
        }
        logo?.contentDescription = if (value) "Orders paused. Open Pickus Rider to check GPS."
            else "Pickus Rider online. Tap to open, or tap close to hide floating orders."
    }

    fun accepting() { tone.stop(); blinking?.cancel(); acceptButton?.isEnabled = false; offerArtwork?.action = "Wait…"; acceptButton?.contentDescription = "Accepting order" }
    fun accepted() {
        offerArtwork?.action = "Done"
        tone.stop()
        (context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator).cancel()
        clearAlert()
        openApp()
    }
    fun acceptFailed(message: String) {
        offerArtwork?.action = "Open"
        acceptButton?.contentDescription = "Open Rider to retry"
        acceptButton?.isEnabled = true
        acceptButton?.setOnClickListener { openApp() }
        android.widget.Toast.makeText(context, message, android.widget.Toast.LENGTH_SHORT).show()
    }

    private fun openApp() {
        context.startActivity(Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        })
    }

    private fun expandedWidth(): Int {
        val density = context.resources.displayMetrics.density
        return (560 * density).toInt().coerceAtMost(context.resources.displayMetrics.widthPixels - (16 * density).toInt())
    }

    private fun resize(target: Int) {
        val p = params ?: return
        val v = bubble ?: return
        expansion?.cancel()
        val width = context.resources.displayMetrics.widthPixels
        val start = p.width
        val endX = p.x.coerceIn(0, (width - target).coerceAtLeast(0))
        val idleHeight = (56 * context.resources.displayMetrics.density).toInt()
        p.height = if (offerId == null) idleHeight else (target * 177f / 1116f).toInt().coerceAtLeast(idleHeight)
        expansion = ValueAnimator.ofInt(start, target).apply {
            duration = 300
            addUpdateListener {
                p.width = it.animatedValue as Int
                p.x = endX
                try { windows.updateViewLayout(v, p) } catch (_: RuntimeException) { }
            }
            start()
        }
    }

    private fun clearAlert() {
        handler.removeCallbacks(expire)
        blinking?.cancel(); blinking = null
        logo?.alpha = 1f
        applyIdleBorder()
        tone.stop()
        offerId = null
        acceptAction = null
        details?.visibility = View.GONE
        logo?.visibility = View.VISIBLE
        closeControl?.visibility = View.VISIBLE
        statusDot?.visibility = View.VISIBLE
        bubble?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL; setColor(Color.WHITE)
            setStroke((2 * context.resources.displayMetrics.density).toInt(), Color.rgb(0, 188, 212))
        }
        resize((56 * context.resources.displayMetrics.density).toInt())
    }
    private val preferences = context.getSharedPreferences("rider_overlay", Context.MODE_PRIVATE)

    fun setSessionExpired(value: Boolean) {
        sessionExpired = value
        clearAlert()
        show()
        applyIdleBorder()
    }

    private fun applyIdleBorder() {
        logo?.background = if (sessionExpired) GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.TRANSPARENT)
            setStroke((3 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1), Color.rgb(220, 38, 38))
        } else null
        logo?.contentDescription = if (sessionExpired) "Session expired. Open Pickus Rider to sign in."
            else if (paused) "Orders paused. Open Pickus Rider to check GPS."
            else "Pickus Rider online. Tap to open, or tap close to hide floating orders."
    }

    fun enabled() = preferences.getBoolean("enabled", true)
    fun allowed() = Build.VERSION.SDK_INT >= 23 && Settings.canDrawOverlays(context)
    fun setEnabled(value: Boolean) {
        preferences.edit().putBoolean("enabled", value).apply()
        if (!value) hide() else show()
    }

    fun show() {
        if (!enabled() || !allowed() || bubble != null || RiderOnlineService.appVisible) { if (RiderOnlineService.appVisible) hide(); return }
        val density = context.resources.displayMetrics.density
        val size = (56 * density).toInt()
        @Suppress("DEPRECATION")
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(size, size, type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = preferences.getInt("x", 16).coerceIn(0, (context.resources.displayMetrics.widthPixels - size).coerceAtLeast(0))
            y = preferences.getInt("y", context.resources.displayMetrics.heightPixels / 3).coerceIn(0, (context.resources.displayMetrics.heightPixels - size).coerceAtLeast(0))
        }
        val view = FrameLayout(context)
        val image = ImageView(context).apply {
            setImageResource(R.mipmap.ic_launcher)
            val inset = (8 * context.resources.displayMetrics.density).toInt()
            setPadding(inset, inset, inset, inset)
            contentDescription = "Open Pickus Rider. Long press to hide floating logo."
            setOnClickListener { tone.stop(); openApp() }
        }
        view.addView(image, FrameLayout.LayoutParams(size, size, Gravity.LEFT or Gravity.CENTER_VERTICAL))
        val row = FrameLayout(context).apply { visibility = View.GONE }
        val artwork = FloatingOfferView(context)
        row.addView(artwork, FrameLayout.LayoutParams(-1, -1))
        val actions = LinearLayout(context).apply { orientation = LinearLayout.HORIZONTAL }
        val open = View(context).apply {
            contentDescription = "Open Pickus Rider delivery request"
            setOnClickListener { tone.stop(); openApp() }
        }
        val accept = Button(context).apply {
            text = ""; contentDescription = "Accept order"; isAllCaps = false
            background = android.graphics.drawable.ColorDrawable(Color.TRANSPARENT)
            minimumWidth = 0; minimumHeight = 0; setPadding(0, 0, 0, 0)
            setOnClickListener { offerId?.let { acceptAction?.invoke(it) } }
        }
        actions.addView(open, LinearLayout.LayoutParams(0, -1, .70f))
        actions.addView(accept, LinearLayout.LayoutParams(0, -1, .30f))
        row.addView(actions, FrameLayout.LayoutParams(-1, -1))
        view.addView(row, FrameLayout.LayoutParams(-1, -1))
        view.background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE; cornerRadius = size / 2f
            setColor(Color.WHITE); setStroke((2 * density).toInt(), Color.rgb(0, 188, 212))
        }
        view.elevation = 8 * density
        val close = TextView(context).apply {
            text = "×"
            textSize = 15f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            contentDescription = "Close floating orders"
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.rgb(31, 41, 55)) }
            setOnClickListener { setEnabled(false) }
        }
        view.addView(close, FrameLayout.LayoutParams((22 * density).toInt(), (22 * density).toInt(), Gravity.TOP or Gravity.LEFT).apply {
            leftMargin = (34 * density).toInt()
        })
        val dot = View(context)
        view.addView(dot, FrameLayout.LayoutParams((12 * density).toInt(), (12 * density).toInt(), Gravity.BOTTOM or Gravity.LEFT).apply {
            leftMargin = (4 * density).toInt()
            bottomMargin = (3 * density).toInt()
        })
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false
        val slop = ViewConfiguration.get(context).scaledTouchSlop
        val dragListener = View.OnTouchListener { target, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX; downY = event.rawY
                    startX = params.x; startY = params.y; dragged = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    if (abs(event.rawX - downX) > slop || abs(event.rawY - downY) > slop) dragged = true
                    if (dragged && bubble != null) {
                        image.cancelLongPress()
                        params.x = (startX + event.rawX - downX).toInt().coerceIn(0, (context.resources.displayMetrics.widthPixels - params.width).coerceAtLeast(0))
                        params.y = (startY + event.rawY - downY).toInt().coerceIn(0, (context.resources.displayMetrics.heightPixels - size).coerceAtLeast(0))
                        try { windows.updateViewLayout(view, params) } catch (_: RuntimeException) { hide() }
                    }
                    dragged
                }
                MotionEvent.ACTION_UP -> {
                    if (dragged) {
                        params.x = if (params.x + params.width / 2 < context.resources.displayMetrics.widthPixels / 2) 0 else context.resources.displayMetrics.widthPixels - params.width
                        preferences.edit().putInt("x", params.x).putInt("y", params.y).apply()
                        try { windows.updateViewLayout(view, params) } catch (_: RuntimeException) { }
                    } else target.performClick()
                    true
                }
                else -> true
            }
        }
        image.setOnTouchListener(dragListener)
        open.setOnTouchListener(dragListener)
        try { windows.addView(view, params); bubble = view; logo = image; this.params = params; details = row; offerArtwork = artwork; closeControl = close; acceptButton = accept; statusDot = dot } catch (_: RuntimeException) { bubble = null; logo = null }
        applyIdleBorder()
        setPaused(paused)
    }

    fun hide() {
        clearAlert()
        val view = bubble ?: return
        bubble = null
        logo = null
        params = null
        details = null
        offerArtwork = null
        closeControl = null
        acceptButton = null
        statusDot = null
        expansion?.cancel()
        try { windows.removeView(view) } catch (_: RuntimeException) { }
    }
}
