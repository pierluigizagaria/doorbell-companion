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
    track: VideoTrack,
    private val video: VideoTextureView,
    manual: Boolean = false,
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
    private val focus = floatArrayOf(0.5f, 0.5f, 0f)
    private var subject = false
    /**
     * True once the user moved the crop by hand: it stays where they left it until, after the
     * hold, there is a subject to follow. Nothing eases it back to the center on a timer.
     */
    var manual = manual
        private set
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
        if (closed || !subject) return@Runnable
        followAgain()
    }

    /** Glides from wherever the finger left the frame to the subject. */
    private fun followAgain() {
        manual = false
        val (px, py) = video.pan
        pan[0] = px
        pan[1] = py
        pan[2] = 0f
        pan[3] = 0f
        lastFrame = 0L
        position(animate = true)
    }

    var track = track
        private set

    init {
        track.addSink(this)
    }

    /**
     * Follows [next] instead, such as a sharper stream of the same camera taking over. The crop,
     * the subject and a position the user chose all carry over, so the picture doesn't jump.
     */
    fun moveTo(next: VideoTrack) {
        if (closed || next === track) return
        track.removeSink(this)
        track = next
        next.addSink(this)
    }

    /** Stops following; [recenter] glides an automatically placed crop back to the middle. */
    fun close(recenter: Boolean = !manual) {
        closed = true
        track.removeSink(this)
        clock.removeFrameCallback(this)
        main.removeCallbacks(resume)
        if (recenter) video.recenter()
    }

    /**
     * Stops following while the user pans by hand. [ms] after the last drag it follows again if
     * there is a subject; otherwise the crop stays put until one appears.
     */
    fun hold(ms: Long) {
        manual = true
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
                val fs = focus[2] > 0f
                video.post {
                    if (closed || (aspect == ratio && x == fx && y == fy && subject == fs)) return@post
                    val animate = aspect == ratio
                    aspect = ratio
                    x = fx
                    y = fy
                    subject = fs
                    if (manual) {
                        if (subject && SystemClock.uptimeMillis() >= heldUntil) followAgain()
                        return@post
                    }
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
