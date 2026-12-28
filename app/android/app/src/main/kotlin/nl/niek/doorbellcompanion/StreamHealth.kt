package nl.niek.doorbellcompanion

import org.webrtc.VideoFrame
import org.webrtc.VideoSink

/**
 * Watches a video track without drawing it: its frame size, and once frames have kept arriving for
 * [stableMs] ([minFrames] or more), calls [onStable] once on the decoder thread.
 */
internal class FrameWatch(
    private val minFrames: Int = 8,
    private val stableMs: Long = 600,
    private val onStable: ((width: Int, height: Int) -> Unit)? = null,
) : VideoSink {
    @Volatile var pixels = 0
        private set
    /** Whether the track has played steadily, as [onStable] reports. */
    @Volatile var stable = false
        private set
    /** When the last frame arrived, in [android.os.SystemClock.elapsedRealtime] milliseconds. */
    @Volatile var lastFrameAt = 0L
        private set
    private var frames = 0
    private var firstAt = 0L
    private var reported = false

    override fun onFrame(frame: VideoFrame) {
        val width = frame.rotatedWidth
        val height = frame.rotatedHeight
        pixels = width * height
        lastFrameAt = android.os.SystemClock.elapsedRealtime()
        val now = frame.timestampNs / 1_000_000
        if (frames++ == 0) firstAt = now
        if (!reported && frames >= minFrames && now - firstAt >= stableMs) {
            reported = true
            stable = true
            onStable?.invoke(width, height)
        }
    }
}

/**
 * Follows a playing stream from receiver stats sampled every few seconds: its bitrate, and whether
 * frames stopped arriving although the call is connected.
 */
internal class VideoHealth(
    // A lost packet can freeze the picture until the next keyframe, which comes within seconds.
    private val stallMs: Long = 5_000,
    private val bitrateMs: Long = 10_000,
) {
    enum class Event { BITRATE, STALL }

    /** Average bitrate while frames were arriving, once [Event.BITRATE] was reported. */
    var kbps: Int = 0
        private set

    private var lastBytes = 0L
    private var lastFrames = 0L
    private var lastAt = 0L
    private var progressAt = 0L
    private var playingSince = 0L
    private var playedBytes = 0L
    private var playedMs = 0L
    private val reported = mutableSetOf<Event>()

    fun sample(bytes: Long, frames: Long, now: Long): List<Event> {
        if (lastAt == 0L) {
            lastBytes = bytes
            lastFrames = frames
            lastAt = now
            return emptyList()
        }
        val elapsed = now - lastAt
        if (frames > lastFrames) {
            // Playing again, so a later freeze counts as a new stall.
            reported.remove(Event.STALL)
            if (playingSince == 0L) playingSince = now
            progressAt = now
            playedBytes += (bytes - lastBytes).coerceAtLeast(0L)
            playedMs += elapsed
        }
        lastBytes = bytes
        lastFrames = frames
        lastAt = now
        val events = mutableListOf<Event>()
        if (playingSince > 0L && now - progressAt >= stallMs && reported.add(Event.STALL)) {
            events += Event.STALL
        }
        if (playedMs >= bitrateMs && Event.BITRATE !in reported) {
            kbps = (playedBytes * 8 / playedMs).toInt()
            reported += Event.BITRATE
            events += Event.BITRATE
        }
        return events
    }
}
