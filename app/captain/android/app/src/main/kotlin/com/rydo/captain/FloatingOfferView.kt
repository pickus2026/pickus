package com.rydo.captain

import android.content.Context
import android.graphics.*
import android.view.View

/** Scalable native artwork for the offer shown above other Android apps. */
class FloatingOfferView(context: Context) : View(context) {
    var distance = "— km"
        set(value) { field = value; invalidate() }
    var earnings = "₹—"
        set(value) { field = value; invalidate() }
    var action = "Accept"
        set(value) { field = value; invalidate() }
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val teal = Color.rgb(0, 112, 128)

    init { importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        canvas.save()
        canvas.scale(width / 1116f, height / 177f)
        fun fill(color: Int) { paint.reset(); paint.isAntiAlias = true; paint.color = color }
        fun rounded(rect: RectF, radius: Float, colors: IntArray) {
            fill(colors[0])
            paint.shader = LinearGradient(0f, rect.top, 0f, rect.bottom, colors, null, Shader.TileMode.CLAMP)
            canvas.drawRoundRect(rect, radius, radius, paint)
            paint.shader = null
        }
        fun border(rect: RectF, radius: Float, color: Int, stroke: Float) {
            fill(color); paint.style = Paint.Style.STROKE; paint.strokeWidth = stroke
            canvas.drawRoundRect(rect, radius, radius, paint)
        }
        fun text(value: String, x: Float, y: Float, size: Float, color: Int, maxWidth: Float, bold: Boolean = true) {
            fill(color); paint.textSize = size
            paint.typeface = Typeface.create("sans-serif", if (bold) Typeface.BOLD else Typeface.NORMAL)
            val measured = paint.measureText(value)
            if (measured > maxWidth) paint.textSize *= maxWidth / measured
            canvas.drawText(value, x, y, paint)
        }
        val outer = RectF(5f, 3f, 1111f, 172f)
        rounded(outer, 80f, intArrayOf(Color.WHITE, Color.rgb(238, 250, 253)))
        canvas.save()
        canvas.clipPath(Path().apply { addRoundRect(outer, 80f, 80f, Path.Direction.CW) })
        fill(Color.rgb(67, 210, 218))
        canvas.drawPath(Path().apply {
            moveTo(4f, 83f); cubicTo(53f, 161f, 154f, 122f, 252f, 166f)
            lineTo(4f, 177f); close()
        }, paint)
        fill(Color.rgb(0, 162, 176))
        canvas.drawPath(Path().apply {
            moveTo(3f, 105f); cubicTo(69f, 162f, 121f, 135f, 226f, 175f)
            lineTo(3f, 177f); close()
        }, paint)
        canvas.restore()
        border(outer, 80f, Color.rgb(245, 178, 21), 3f)
        border(RectF(9f, 6f, 1107f, 168f), 78f, Color.WHITE, 2f)
        text("pickus", 49f, 103f, 61f, teal, 160f)
        fill(Color.rgb(255, 153, 0))
        canvas.drawPath(Path().apply {
            moveTo(94f, 68f); cubicTo(72f, 48f, 83f, 37f, 94f, 37f)
            cubicTo(109f, 37f, 114f, 49f, 94f, 68f); close()
        }, paint)
        fill(Color.WHITE); canvas.drawCircle(94f, 49f, 5f, paint)
        fill(Color.rgb(160, 231, 237)); paint.strokeWidth = 3f
        canvas.drawLine(230f, 36f, 230f, 126f, paint)
        fill(teal)
        canvas.drawPath(Path().apply {
            moveTo(287f, 78f); cubicTo(259f, 52f, 273f, 35f, 288f, 35f)
            cubicTo(309f, 35f, 310f, 55f, 287f, 78f); close()
        }, paint)
        fill(Color.WHITE); canvas.drawCircle(288f, 50f, 6f, paint)
        text(distance, 319f, 68f, 39f, teal, 170f)
        fill(Color.rgb(57, 209, 219)); paint.style = Paint.Style.STROKE; paint.strokeWidth = 4f
        paint.strokeCap = Paint.Cap.ROUND; paint.pathEffect = DashPathEffect(floatArrayOf(8f, 10f), 0f)
        canvas.drawPath(Path().apply { moveTo(261f, 103f); cubicTo(320f, 77f, 352f, 147f, 419f, 115f) }, paint)
        fill(Color.rgb(174, 234, 238)); canvas.drawOval(RectF(426f, 122f, 500f, 132f), paint)
        fill(teal); paint.style = Paint.Style.STROKE; paint.strokeWidth = 6f
        paint.strokeCap = Paint.Cap.ROUND; paint.strokeJoin = Paint.Join.ROUND
        canvas.drawCircle(441f, 118f, 8f, paint); canvas.drawCircle(484f, 118f, 8f, paint)
        canvas.drawPath(Path().apply {
            moveTo(442f, 109f); lineTo(449f, 98f); lineTo(462f, 98f); lineTo(458f, 115f)
            lineTo(473f, 115f); lineTo(478f, 96f); lineTo(472f, 94f)
        }, paint)
        fill(Color.rgb(0, 163, 176)); canvas.drawCircle(463f, 83f, 6f, paint)
        paint.style = Paint.Style.STROKE; paint.strokeWidth = 7f; paint.strokeCap = Paint.Cap.ROUND
        canvas.drawPath(Path().apply {
            moveTo(459f, 93f); lineTo(455f, 102f); lineTo(466f, 107f); lineTo(465f, 116f)
            moveTo(459f, 93f); lineTo(469f, 99f); lineTo(476f, 99f)
        }, paint)
        paint.strokeWidth = 3f; canvas.drawRect(RectF(433f, 92f, 446f, 104f), paint)
        // Layered gold rim, highlight, and dark lower edge.
        rounded(RectF(509f, 30f, 778f, 139f), 55f, intArrayOf(0x22FFC600, 0x55E5A900))
        rounded(RectF(512f, 31f, 775f, 133f), 52f, intArrayOf(0xFFFFF4A0.toInt(), 0xFFFFC000.toInt(), 0xFFB86600.toInt()))
        rounded(RectF(519f, 38f, 768f, 125f), 45f, intArrayOf(0xFFFFFFAC.toInt(), 0xFFFFD927.toInt(), 0xFFF3AE00.toInt()))
        border(RectF(514f, 33f, 773f, 131f), 50f, Color.WHITE, 2f)
        border(RectF(520f, 39f, 767f, 124f), 44f, 0xFFC58500.toInt(), 2f)
        text(earnings, 551f, 103f, 63f, 0xFF351500.toInt(), 192f)
        rounded(RectF(790f, 24f, 1100f, 150f), 63f, intArrayOf(0x5500B8B8, 0x44006171))
        rounded(RectF(790f, 21f, 1100f, 144f), 61f, intArrayOf(0xFF00CED0.toInt(), 0xFF008F9F.toInt(), 0xFF006471.toInt()))
        border(RectF(792f, 23f, 1098f, 143f), 60f, 0xFF83F3ED.toInt(), 3f)
        border(RectF(788f, 19f, 1104f, 148f), 65f, Color.WHITE, 2f)
        fill(Color.WHITE); canvas.drawCircle(880f, 81f, 26f, paint)
        fill(teal); paint.style = Paint.Style.STROKE; paint.strokeWidth = 7f; paint.strokeCap = Paint.Cap.ROUND; paint.strokeJoin = Paint.Join.ROUND
        canvas.drawPath(Path().apply { moveTo(869f, 81f); lineTo(878f, 90f); lineTo(891f, 75f) }, paint)
        text(action, 929f, 96f, 43f, Color.WHITE, 150f)
        canvas.restore()
    }
}
