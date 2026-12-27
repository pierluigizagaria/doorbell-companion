package nl.niek.doorbellcompanion

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import org.json.JSONObject
import org.webrtc.VideoFrame
import org.webrtc.VideoSink

/**
 * Remembers, per network, when a doorbell's sharp stream last stalled, so that network opens only
 * the light stream for a while. Doorbell streams need little bandwidth, so the network type or a
 * speed test says less than how the sharp stream actually played.
 */
internal object StreamSpeed {
    /** A stall makes this network use the light stream for a while, then the sharp one is tried again. */
    const val STALL_MEMORY_MS = 30 * 60_000L

    private const val PREF_STALLS = "stream_stalls"
    private const val MAX_NETWORKS = 20
    private val lock = Any()

    /** True while the sharp stream stalled on this network less than [STALL_MEMORY_MS] ago. */
    fun recentlyStalled(stalledAt: Long?, now: Long): Boolean =
        stalledAt != null && stalledAt > 0 && now - stalledAt < STALL_MEMORY_MS

    fun recentlyStalled(context: Context): Boolean {
        val key = networkKey(context) ?: return false
        val stalledAt = synchronized(lock) { stalls(context).optLong(key) }
        return recentlyStalled(stalledAt, System.currentTimeMillis())
    }

    fun recordStall(context: Context) {
        val key = networkKey(context) ?: return
        synchronized(lock) {
            val all = stalls(context).put(key, System.currentTimeMillis())
            // Forget the networks that stalled longest ago.
            val keys = all.keys().asSequence().toList()
            if (keys.size > MAX_NETWORKS) {
                keys.sortedBy { all.optLong(it) }.take(keys.size - MAX_NETWORKS).forEach(all::remove)
            }
            HomeAssistantAuth.prefs(context).edit().putString(PREF_STALLS, all.toString()).apply()
        }
    }

    /**
     * Names the network the phone uses now, so a stall at a café doesn't affect home. Wi-Fi and
     * Ethernet are told apart by their gateway; mobile data counts as one network.
     */
    fun networkKey(context: Context): String? {
        val connectivity = context.getSystemService(ConnectivityManager::class.java) ?: return null
        val network = connectivity.activeNetwork ?: return null
        val capabilities = connectivity.getNetworkCapabilities(network) ?: return null
        val transport = when {
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> return "cellular"
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
            else -> "other"
        }
        val gateway = connectivity.getLinkProperties(network)?.routes
            ?.firstOrNull { it.isDefaultRoute && it.gateway != null }?.gateway?.hostAddress
        return "$transport:${gateway ?: "?"}"
    }

    private fun stalls(context: Context): JSONObject = try {
        JSONObject(HomeAssistantAuth.prefs(context).getString(PREF_STALLS, null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }
}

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
    private var frames = 0
    private var firstAt = 0L
    private var reported = false

    override fun onFrame(frame: VideoFrame) {
        val width = frame.rotatedWidth
        val height = frame.rotatedHeight
        pixels = width * height
        val now = frame.timestampNs / 1_000_000
        if (frames++ == 0) firstAt = now
        if (!reported && frames >= minFrames && now - firstAt >= stableMs) {
            reported = true
            onStable?.invoke(width, height)
        }
    }
}

/**
 * Follows a playing stream from receiver stats sampled every few seconds: its bitrate, and whether
 * frames stopped arriving although the call is connected.
 */
internal class VideoHealth(
    private val stallMs: Long = 4_000,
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
