package com.rydo.captain

import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.ImageView
import kotlin.math.abs
import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper

/** Optional shortcut while the rider app remains running in the background. */
class RiderOverlay(private val context: Context) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var bubble: ImageView? = null
    private var blinking: ObjectAnimator? = null
    private var tone: ToneGenerator? = null
    private var offerId: String? = null
    private val handler = Handler(Looper.getMainLooper())
    private val expire = Runnable { clearAlert() }

    fun alert(id: String?, duration: Int) {
        if (id == null || duration <= 0) { clearAlert(); return }
        if (!enabled() || !allowed() || bubble == null || offerId == id) return
        clearAlert()
        offerId = id
        blinking = ObjectAnimator.ofFloat(bubble, "alpha", 1f, .25f, 1f).apply {
            this.duration = 650
            repeatCount = ValueAnimator.INFINITE
            start()
        }
        try {
            tone = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 85)
            tone?.startTone(ToneGenerator.TONE_CDMA_ALERT_CALL_GUARD, duration.coerceAtMost(30000))
        } catch (_: RuntimeException) { }
        handler.postDelayed(expire, duration.coerceAtMost(30000).toLong())
    }

    private fun clearAlert() {
        handler.removeCallbacks(expire)
        blinking?.cancel(); blinking = null
        bubble?.alpha = 1f
        tone?.stopTone(); tone?.release(); tone = null
        offerId = null
    }
    private val preferences = context.getSharedPreferences("rider_overlay", Context.MODE_PRIVATE)

    fun enabled() = preferences.getBoolean("enabled", false)
    fun allowed() = Build.VERSION.SDK_INT >= 23 && Settings.canDrawOverlays(context)
    fun setEnabled(value: Boolean) {
        preferences.edit().putBoolean("enabled", value).apply()
        if (!value) hide()
    }

    fun show() {
        if (!enabled() || !allowed() || bubble != null) return
        val size = (60 * context.resources.displayMetrics.density).toInt()
        @Suppress("DEPRECATION")
        val type = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else WindowManager.LayoutParams.TYPE_PHONE
        val params = WindowManager.LayoutParams(size, size, type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = 16
            y = context.resources.displayMetrics.heightPixels / 3
        }
        val view = ImageView(context).apply {
            setImageResource(R.mipmap.ic_launcher)
            contentDescription = "Open Pickus Rider. Long press to hide floating logo."
            setOnClickListener {
                hide()
                context.startActivity(Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                })
            }
            setOnLongClickListener { setEnabled(false); true }
        }
        var downX = 0f
        var downY = 0f
        var startX = 0
        var startY = 0
        var dragged = false
        val slop = ViewConfiguration.get(context).scaledTouchSlop
        view.setOnTouchListener { _, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downX = event.rawX; downY = event.rawY
                    startX = params.x; startY = params.y; dragged = false
                    false
                }
                MotionEvent.ACTION_MOVE -> {
                    if (abs(event.rawX - downX) > slop || abs(event.rawY - downY) > slop) dragged = true
                    if (dragged && bubble != null) {
                        view.cancelLongPress()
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
        try { windows.addView(view, params); bubble = view } catch (_: RuntimeException) { bubble = null }
    }

    fun hide() {
        clearAlert()
        val view = bubble ?: return
        bubble = null
        try { windows.removeView(view) } catch (_: RuntimeException) { }
    }
}
