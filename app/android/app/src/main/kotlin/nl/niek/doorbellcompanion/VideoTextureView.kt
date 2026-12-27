package nl.niek.doorbellcompanion

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Matrix
import android.graphics.SurfaceTexture
import android.view.TextureView
import android.view.animation.PathInterpolator
import org.webrtc.EglBase
import org.webrtc.EglRenderer
import org.webrtc.GlRectDrawer
import org.webrtc.VideoFrame
import org.webrtc.VideoSink
import java.util.concurrent.CountDownLatch
import kotlin.math.max
import kotlin.math.min

/**
 * Remote video that zooms and pans with a transform instead of resizing a surface, so switching
 * between fit and fill, a stream changing resolution and Follow motion never reallocate the
 * buffer the frames are drawn into (a resized SurfaceView shows a black frame in between).
 *
 * The buffer holds the whole frame at its own resolution and the view always fills its parent.
 * [fill] animates between fitting the frame and filling the screen; [setPan] moves a filled frame.
 */
internal class VideoTextureView(context: Context) : TextureView(context), VideoSink, TextureView.SurfaceTextureListener {
    private val renderer = EglRenderer("call")
    private var initialized = false
    // Rotated frame size, written by the decoder thread.
    @Volatile private var frameWidth = 0
    @Volatile private var frameHeight = 0
    private var bufferWidth = 0
    private var bufferHeight = 0
    private var fillProgress = 1f
    private var animator: ValueAnimator? = null
    private var panX = 0f
    private var panY = 0f
    private var panAnimator: ValueAnimator? = null
    private val transformMatrix = Matrix()

    /** The part of the frame on screen and the frame's aspect ratio, after every change. */
    var onCrop: ((Crop, Float) -> Unit)? = null

    /** Called on the main thread when the rotated frame size changes. */
    var onResolution: ((Int, Int) -> Unit)? = null

    /** Whether the frame fills the screen (cropping it) rather than fitting inside it. */
    var fill = true
        private set

    val frameAspect: Float
        get() = if (frameWidth > 0 && frameHeight > 0) frameWidth.toFloat() / frameHeight else 0f

    init {
        surfaceTextureListener = this
        isOpaque = false
    }

    fun init(eglContext: EglBase.Context) {
        if (initialized) return
        renderer.init(eglContext, EglBase.CONFIG_PLAIN, GlRectDrawer())
        initialized = true
        surfaceTexture?.let { texture ->
            applyBufferSize(texture)
            renderer.createEglSurface(texture)
        }
    }

    fun release() {
        if (!initialized) return
        initialized = false
        renderer.release()
        frameWidth = 0
        frameHeight = 0
    }

    fun addFrameListener(listener: EglRenderer.FrameListener, scale: Float) = renderer.addFrameListener(listener, scale)

    override fun onFrame(frame: VideoFrame) {
        val width = frame.rotatedWidth
        val height = frame.rotatedHeight
        if (width != frameWidth || height != frameHeight) {
            frameWidth = width
            frameHeight = height
            post {
                surfaceTexture?.let(::applyBufferSize)
                updateTransform()
                onResolution?.invoke(width, height)
            }
        }
        renderer.onFrame(frame)
    }

    /** Fits or fills the frame, zooming smoothly when [animate] is true. */
    fun setFill(fill: Boolean, animate: Boolean) {
        if (fill == this.fill && animator == null) return
        this.fill = fill
        animator?.cancel()
        animator = null
        val target = if (fill) 1f else 0f
        if (!animate || frameAspect <= 0f || width == 0) {
            fillProgress = target
            updateTransform()
            return
        }
        animator = ValueAnimator.ofFloat(fillProgress, target).apply {
            duration = 250
            interpolator = PathInterpolator(0.2f, 0f, 0f, 1f)
            addUpdateListener {
                fillProgress = it.animatedValue as Float
                updateTransform()
            }
            addListener(object : android.animation.AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: android.animation.Animator) {
                    if (animator === animation) animator = null
                }
            })
            start()
        }
    }

    /**
     * Moves the frame from the center by fractions of its scaled size. Only the part that overflows
     * the screen can move, so a fitted frame stays centered.
     */
    fun setPan(x: Float, y: Float) {
        panAnimator?.cancel()
        panAnimator = null
        movePan(x, y)
    }

    /** Glides the frame back to the center, for example when Follow motion stops. */
    fun recenter() {
        panAnimator?.cancel()
        panAnimator = null
        if (panX == 0f && panY == 0f) return
        val startX = panX
        val startY = panY
        panAnimator = ValueAnimator.ofFloat(1f, 0f).apply {
            duration = 250
            interpolator = PathInterpolator(0.2f, 0f, 0f, 1f)
            addUpdateListener {
                val left = it.animatedValue as Float
                movePan(startX * left, startY * left)
            }
            start()
        }
    }

    private fun movePan(x: Float, y: Float) {
        if (x == panX && y == panY) return
        panX = x
        panY = y
        updateTransform()
    }

    /** Moves the frame by a finger drag of [dx] and [dy] pixels, within what overflows the screen. */
    fun panBy(dx: Float, dy: Float) {
        val (scaledWidth, scaledHeight) = scaledSize(fillProgress)
        if (scaledWidth <= 0f || scaledHeight <= 0f) return
        val (limitX, limitY) = panLimits()
        setPan(
            (panX + dx / scaledWidth).coerceIn(-limitX, limitX),
            (panY + dy / scaledHeight).coerceIn(-limitY, limitY),
        )
    }

    /** The current offset from the center, as fractions of the scaled frame. */
    val pan: Pair<Float, Float> get() = panX to panY

    /** Reports the current crop again, for example once the first frame shows. */
    fun refresh() = updateTransform()

    /** How far [setPan] can move the frame now, as fractions of its scaled size. */
    fun panLimits(): Pair<Float, Float> {
        val (scaledWidth, scaledHeight) = scaledSize(1f)
        if (scaledWidth <= 0f) return 0f to 0f
        return max(0f, (scaledWidth - width) / 2f / scaledWidth) to max(0f, (scaledHeight - height) / 2f / scaledHeight)
    }

    /** The frame's size on screen when [progress] goes from 0 (fit) to 1 (fill). */
    private fun scaledSize(progress: Float): Pair<Float, Float> {
        val aspect = frameAspect
        val w = width.toFloat()
        val h = height.toFloat()
        if (aspect <= 0f || w <= 0f || h <= 0f) return w to h
        val fitWidth = min(w, h * aspect)
        val fillWidth = max(w, h * aspect)
        val scaledWidth = fitWidth + (fillWidth - fitWidth) * progress
        return scaledWidth to scaledWidth / aspect
    }

    private fun updateTransform() {
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        val (scaledWidth, scaledHeight) = scaledSize(fillProgress)
        val overflowX = max(0f, (scaledWidth - w) / 2f)
        val overflowY = max(0f, (scaledHeight - h) / 2f)
        val dx = (panX * scaledWidth).coerceIn(-overflowX, overflowX)
        val dy = (panY * scaledHeight).coerceIn(-overflowY, overflowY)
        // The buffer is stretched over the view's bounds; scale it back to the frame's shape.
        transformMatrix.setScale(scaledWidth / w, scaledHeight / h, w / 2f, h / 2f)
        transformMatrix.postTranslate(dx, dy)
        setTransform(transformMatrix)
        invalidate()
        onCrop?.invoke(Crop.of(scaledWidth, scaledHeight, w, h, dx, dy), frameAspect)
    }

    private fun applyBufferSize(texture: SurfaceTexture) {
        // Draw at the frame's own resolution so a cropped frame stays sharp. Until the first frame
        // arrives the view's size will do.
        val width = frameWidth.takeIf { it > 0 } ?: this.width
        val height = frameHeight.takeIf { it > 0 } ?: this.height
        if (width <= 0 || height <= 0 || (width == bufferWidth && height == bufferHeight)) return
        bufferWidth = width
        bufferHeight = height
        texture.setDefaultBufferSize(width, height)
    }

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        updateTransform()
    }

    override fun onSurfaceTextureAvailable(texture: SurfaceTexture, width: Int, height: Int) {
        bufferWidth = 0
        bufferHeight = 0
        applyBufferSize(texture)
        if (initialized) renderer.createEglSurface(texture)
        updateTransform()
    }

    override fun onSurfaceTextureSizeChanged(texture: SurfaceTexture, width: Int, height: Int) {
        // TextureView resets the buffer to the view's size whenever the view resizes.
        bufferWidth = 0
        bufferHeight = 0
        applyBufferSize(texture)
        updateTransform()
    }

    override fun onSurfaceTextureDestroyed(texture: SurfaceTexture): Boolean {
        if (initialized) {
            val released = CountDownLatch(1)
            renderer.releaseEglSurface(released::countDown)
            released.await()
        }
        return true
    }

    override fun onSurfaceTextureUpdated(texture: SurfaceTexture) = Unit
}
