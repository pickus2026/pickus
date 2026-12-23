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
import kotlin.math.abs
import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.os.Handler
import android.os.Looper

/** Online rider shortcut, owned by the foreground service across app screens. */
class RiderOverlay(private val context: Context) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var bubble: FrameLayout? = null
    private var logo: ImageView? = null
    private var blinking: ObjectAnimator? = null
    private val tone = OrderSound(context)
    private var offerId: String? = null
    private var sessionExpired = false
    private val handler = Handler(Looper.getMainLooper())
    private val expire = Runnable { clearAlert() }

    fun alert(id: String?, duration: Int, sound: Boolean = true) {
        if (id == null || duration <= 0 || sessionExpired) { clearAlert(); return }
        show()
        if (!sound) tone.stop()
        if (!enabled() || !allowed() || bubble == null || offerId == id) return
        clearAlert()
        offerId = id
        logo?.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(Color.TRANSPARENT)
            setStroke((3 * context.resources.displayMetrics.density).toInt().coerceAtLeast(1), Color.rgb(37, 99, 235))
        }
        blinking = ObjectAnimator.ofFloat(logo, "alpha", 1f, .25f, 1f).apply {
            this.duration = 650
            repeatCount = ValueAnimator.INFINITE
            start()
        }
        try {
            if (sound) tone.start(duration.coerceAtMost(1800000), true)
        } catch (_: RuntimeException) { }
        handler.postDelayed(expire, duration.coerceAtMost(1800000).toLong())
    }

    fun silence() { tone.stop() }

    private fun clearAlert() {
        handler.removeCallbacks(expire)
        blinking?.cancel(); blinking = null
        logo?.alpha = 1f
        applyIdleBorder()
        tone.stop()
        offerId = null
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
            else "Open Pickus Rider. Long press to hide floating logo."
    }

    fun enabled() = preferences.getBoolean("enabled", true)
    fun allowed() = Build.VERSION.SDK_INT >= 23 && Settings.canDrawOverlays(context)
    fun setEnabled(value: Boolean) {
        preferences.edit().putBoolean("enabled", value).apply()
        if (!value) hide() else show()
    }

    fun show() {
        if (!enabled() || !allowed() || bubble != null) return
        val density = context.resources.displayMetrics.density
        val size = (80 * density).toInt()
        @Suppress("DEPRECATION")
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(size, size, type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = 16
            y = context.resources.displayMetrics.heightPixels / 3
        }
        val view = FrameLayout(context)
        val image = ImageView(context).apply {
            setImageResource(R.mipmap.ic_launcher)
            val inset = (4 * context.resources.displayMetrics.density).toInt()
            setPadding(inset, inset, inset, inset)
            contentDescription = "Open Pickus Rider. Long press to hide floating logo."
            setOnClickListener {
                tone.stop()
                context.startActivity(Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                })
            }
            setOnLongClickListener { setEnabled(false); true }
        }
        view.addView(image, FrameLayout.LayoutParams((60 * density).toInt(), (60 * density).toInt(), Gravity.BOTTOM or Gravity.LEFT))
        val close = TextView(context).apply {
            text = "×"
            textSize = 22f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            contentDescription = "Hide floating rider logo"
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(Color.rgb(31, 41, 55)) }
            setOnClickListener { setEnabled(false) }
        }
        view.addView(close, FrameLayout.LayoutParams((32 * density).toInt(), (32 * density).toInt(), Gravity.TOP or Gravity.RIGHT))
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false
        val slop = ViewConfiguration.get(context).scaledTouchSlop
        image.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX; downY = event.rawY
                    startX = params.x; startY = params.y; dragged = false
                    false
                }
                MotionEvent.ACTION_MOVE -> {
                    if (abs(event.rawX - downX) > slop || abs(event.rawY - downY) > slop) dragged = true
                    if (dragged && bubble != null) {
                        image.cancelLongPress()
                        params.x = (startX + event.rawX - downX).toInt().coerceIn(0, (context.resources.displayMetrics.widthPixels - size).coerceAtLeast(0))
                        params.y = (startY + event.rawY - downY).toInt().coerceIn(0, (context.resources.displayMetrics.heightPixels - size).coerceAtLeast(0))
                        try { windows.updateViewLayout(view, params) } catch (_: RuntimeException) { hide() }
                    }
                    dragged
                }
                MotionEvent.ACTION_UP -> dragged
                else -> false
            }
        }
        try { windows.addView(view, params); bubble = view; logo = image } catch (_: RuntimeException) { bubble = null; logo = null }
        applyIdleBorder()
    }

    fun hide() {
        clearAlert()
        val view = bubble ?: return
        bubble = null
        logo = null
        try { windows.removeView(view) } catch (_: RuntimeException) { }
    }
}
