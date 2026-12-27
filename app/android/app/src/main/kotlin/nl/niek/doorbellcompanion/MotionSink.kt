package nl.niek.doorbellcompanion

import android.os.SystemClock
import android.util.Log
import android.view.Choreographer
import org.webrtc.VideoFrame
import org.webrtc.VideoSink
import org.webrtc.VideoTrack
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean

/** A second sink only while filling the screen. Playback never waits for the detector. */
internal class MotionSink(
    val track: VideoTrack,
    private val video: VideoTextureView,
) : VideoSink, Choreographer.FrameCallback {
    companion object {
        init { System.loadLibrary("motion") }
    }

    private external fun stateSize(): Int
    private external fun step(state: FloatArray, x: Float, y: Float, seconds: Float): Boolean
    private external fun sample(
        state: ByteBuffer, y: ByteBuffer, stride: Int, width: Int, height: Int,
        rotation: Int, ms: Long, focus: FloatArray,
    )

    private val tracker = ByteBuffer.allocateDirect(stateSize())
    private val focus = floatArrayOf(0.5f, 0.5f)
    private val busy = AtomicBoolean()
    private var nextSample = 0L
    private var closed = false
    private var aspect = 0f
    private var x = 0.5f
    private var y = 0.5f
    private val clock = Choreographer.getInstance()
    private val pan = FloatArray(4) // x, y and their velocities
    private var targetX = 0f
    private var targetY = 0f
    private var lastFrame = 0L
    private val main = android.os.Handler(android.os.Looper.getMainLooper())
    private var heldUntil = 0L
    private val resume = Runnable {
        if (closed) return@Runnable
        // Glide from wherever the finger left the frame back to the subject.
        val (px, py) = video.pan
        pan[0] = px
        pan[1] = py
        pan[2] = 0f
        pan[3] = 0f
        lastFrame = 0L
        position(animate = true)
    }

    init {
        track.addSink(this)
    }

    fun close() {
        closed = true
        track.removeSink(this)
        clock.removeFrameCallback(this)
        main.removeCallbacks(resume)
        video.recenter()
    }

    /** Stops following while the user pans by hand, and resumes [ms] after the last drag. */
    fun hold(ms: Long) {
        heldUntil = SystemClock.uptimeMillis() + ms
        clock.removeFrameCallback(this)
        lastFrame = 0L
        main.removeCallbacks(resume)
        main.postDelayed(resume, ms)
    }

    override fun onFrame(frame: VideoFrame) {
        val now = SystemClock.elapsedRealtime()
        if (now < nextSample || !busy.compareAndSet(false, true)) return
        nextSample = now + 190
        frame.retain()
        HomeAssistantAuth.ioExecutor.execute {
            try {
                val buffer = frame.buffer
                // Scale textures before GPU readback. CPU-backed frames already have a Y plane.
                val small = if (buffer is VideoFrame.TextureBuffer) {
                    val rotated = frame.rotation % 180 != 0
                    buffer.cropAndScale(0, 0, buffer.width, buffer.height,
                        if (rotated) 120 else 160, if (rotated) 160 else 120)
                } else null
                val pixels = try { (small ?: buffer).toI420() } finally { small?.release() }
                    ?: return@execute
                try {
                    sample(tracker, pixels.dataY, pixels.strideY, pixels.width, pixels.height,
                        frame.rotation, now, focus)
                } finally {
                    pixels.release()
                }
                val ratio = frame.rotatedWidth.toFloat() / frame.rotatedHeight
                val fx = focus[0]
                val fy = focus[1]
                video.post {
                    if (closed || (aspect == ratio && x == fx && y == fy)) return@post
                    val animate = aspect == ratio
                    aspect = ratio
                    x = fx
                    y = fy
                    position(animate)
                }
            } catch (error: RuntimeException) {
                // A texture can become unavailable as a call disconnects.
                Log.w("DoorbellCompanion", "Skipping motion sample: ${error.javaClass.simpleName}")
            } finally {
                frame.release()
                busy.set(false)
            }
        }
    }

    // Offsets are fractions of the scaled frame. Only the part that overflows the screen can move.
    private fun position(animate: Boolean) {
        if (SystemClock.uptimeMillis() < heldUntil) return
        val (limitX, limitY) = video.panLimits()
        targetX = (0.5f - x).coerceIn(-limitX, limitX)
        targetY = (0.5f - y).coerceIn(-limitY, limitY)
        if (!animate) {
            clock.removeFrameCallback(this)
            lastFrame = 0L
            pan[0] = targetX
            pan[1] = targetY
            pan[2] = 0f
            pan[3] = 0f
            video.setPan(targetX, targetY)
        } else if (lastFrame == 0L && (targetX != pan[0] || targetY != pan[1])) {
            lastFrame = System.nanoTime()
            clock.postFrameCallback(this)
        }
    }

    override fun doFrame(frameTimeNanos: Long) {
        if (closed || SystemClock.uptimeMillis() < heldUntil) return
        val seconds = (frameTimeNanos - lastFrame).coerceAtLeast(0L) / 1e9f
        val moving = step(pan, targetX, targetY, seconds)
        video.setPan(pan[0], pan[1])
        lastFrame = if (moving) frameTimeNanos else 0L
        if (moving) clock.postFrameCallback(this)
    }
}
