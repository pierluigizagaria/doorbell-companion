package nl.niek.doorbellcompanion

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.view.View
import kotlin.math.max

/** The part of the camera frame on screen, as fractions of the whole frame. */
internal data class Crop(val left: Float, val top: Float, val width: Float, val height: Float) {
    /** True when the screen shows less than the whole frame. */
    val cropped get() = width < 0.995f || height < 0.995f

    companion object {
        /**
         * A view of [scaledWidth] x [scaledHeight] centered in a [viewportWidth] x [viewportHeight]
         * viewport and moved by [translationX], [translationY]. A view that fits shows the whole frame.
         */
        fun of(
            scaledWidth: Float, scaledHeight: Float,
            viewportWidth: Float, viewportHeight: Float,
            translationX: Float = 0f, translationY: Float = 0f,
        ): Crop {
            if (scaledWidth <= 0f || scaledHeight <= 0f || viewportWidth <= 0f || viewportHeight <= 0f) {
                return Crop(0f, 0f, 1f, 1f)
            }
            val width = (viewportWidth / scaledWidth).coerceAtMost(1f)
            val height = (viewportHeight / scaledHeight).coerceAtMost(1f)
            val left = ((scaledWidth - viewportWidth) / 2f - translationX) / scaledWidth
            val top = ((scaledHeight - viewportHeight) / 2f - translationY) / scaledHeight
            return Crop(left.coerceIn(0f, 1f - width), top.coerceIn(0f, 1f - height), width, height)
        }

        /** The centered crop an aspect-fill renderer shows. */
        fun filled(frameAspect: Float, viewportWidth: Float, viewportHeight: Float): Crop {
            if (frameAspect <= 0f || viewportWidth <= 0f || viewportHeight <= 0f) return Crop(0f, 0f, 1f, 1f)
            val scaledWidth = max(viewportWidth, viewportHeight * frameAspect)
            val scaledHeight = max(viewportHeight, viewportWidth / frameAspect)
            return of(scaledWidth, scaledHeight, viewportWidth, viewportHeight)
        }
    }
}

/**
 * The whole camera frame with the part on screen outlined, like the minimap Home Assistant's
 * camera player shows while zoomed in: so it is clear the crop is digital and where in the frame
 * it is. It shows whenever the video is cropped and isn't mirrored in right-to-left languages,
 * because the video isn't either.
 */
internal class CropIndicator(context: Context) : View(context) {
    private val density = resources.displayMetrics.density
    private val frame = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = Color.argb(115, 0, 0, 0)
    }
    private val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = density
        color = Color.argb(77, 255, 255, 255)
    }
    private val area = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = Color.argb(51, 255, 255, 255)
    }
    private val areaBorder = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 1.5f * density
        color = Color.WHITE
    }
    private val outer = RectF()
    private val inner = RectF()
    private var aspect = 16f / 9f
    private var crop = Crop(0f, 0f, 1f, 1f)
    private var shown = false

    init {
        alpha = 0f
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    /** Shows [crop] of a frame with [frameAspect], or hides the map when nothing is cropped. */
    fun show(crop: Crop, frameAspect: Float) {
        if (!crop.cropped) {
            hide()
            return
        }
        val reshape = frameAspect > 0f && frameAspect != aspect
        if (reshape) aspect = frameAspect
        if (crop != this.crop || reshape) {
            this.crop = crop
            if (reshape) requestLayout() else invalidate()
        }
        if (!shown) {
            shown = true
            animate().alpha(1f).setDuration(150).start()
        }
    }

    fun hide() {
        if (!shown) return
        shown = false
        animate().alpha(0f).setDuration(150).start()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        // The longer side is 64 dp, as in Home Assistant.
        val long = 64 * density
        val ratio = aspect.coerceIn(0.25f, 4f)
        val width = if (ratio >= 1f) long else long * ratio
        val height = if (ratio >= 1f) long / ratio else long
        setMeasuredDimension(width.toInt(), height.toInt())
    }

    override fun onDraw(canvas: Canvas) {
        val inset = border.strokeWidth / 2f
        outer.set(inset, inset, width - inset, height - inset)
        val radius = 4 * density
        canvas.drawRoundRect(outer, radius, radius, frame)
        canvas.drawRoundRect(outer, radius, radius, border)
        val half = areaBorder.strokeWidth / 2f
        inner.set(
            crop.left * width + half,
            crop.top * height + half,
            (crop.left + crop.width) * width - half,
            (crop.top + crop.height) * height - half,
        )
        canvas.drawRoundRect(inner, 2 * density, 2 * density, area)
        canvas.drawRoundRect(inner, 2 * density, 2 * density, areaBorder)
    }
}
