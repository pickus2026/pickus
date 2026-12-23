package com.rydo.captain

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper

/** Order ringtone with bounded playback and explicit resource cleanup. */
class OrderSound(private val context: Context) {
    private var player: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private val expiry = Runnable { stop() }

    fun start(duration: Int, loop: Boolean): Boolean {
        stop()
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            context.resources.openRawResourceFd(R.raw.order_alert).use { asset ->
                next.setDataSource(asset.fileDescriptor, asset.startOffset, asset.length)
            }
            next.isLooping = loop
            next.setOnCompletionListener { if (player === it) stop() }
            next.setOnErrorListener { current, _, _ ->
                if (player === current) stop()
                true
            }
            next.prepare()
            player = next
            next.start()
            handler.postDelayed(expiry, duration.coerceIn(1, 1800000).toLong())
            return true
        } catch (_: Exception) {
            if (player === next) player = null
            next.release()
            return false
        }
    }

    fun stop() {
        handler.removeCallbacks(expiry)
        val current = player
        player = null
        current?.release()
    }
}
