package nl.niek.doorbellcompanion

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import org.json.JSONObject

/**
 * What the app has learnt about video on one network: how fast a snapshot downloaded from Home
 * Assistant, and when the sharpest stream last played smoothly or stalled. The download covers the
 * whole path a call takes, so away from home it includes the home connection's upload.
 */
internal data class NetworkHistory(
    val probeKbps: Int? = null,
    val probeAt: Long = 0L,
    val smoothAt: Long = 0L,
    val stalledAt: Long = 0L,
)

/** Picks between a doorbell's sharpest and lightest stream from measured speed and past calls. */
internal object StreamSpeed {
    /** A stall makes this network use the light stream for a while, then the sharp one is tried again. */
    const val STALL_MEMORY_MS = 30 * 60_000L
    /** How long smooth sharp video on a network keeps counting as proof that it can carry it. */
    const val SMOOTH_MEMORY_MS = 7 * 24 * 3_600_000L
    /** How long a snapshot download speaks for the network's current speed. */
    const val PROBE_MEMORY_MS = 15 * 60_000L
    /** Assumed bitrate of a sharp stream until one has been measured. */
    const val DEFAULT_SHARP_KBPS = 4_000
    /** Headroom asked for above the sharp stream's bitrate. */
    const val MARGIN = 1.5
    /** Smaller downloads say more about latency than speed. */
    const val MIN_PROBE_BYTES = 16 * 1024

    /**
     * True for the sharpest stream, false for the lightest, null when nothing is known.
     *
     * A snapshot download is a lower bound on speed (a short transfer never reaches full speed),
     * so it can prove a network fast enough but never too slow. Playing the sharp stream is the
     * real test: a stall sends this network to the light stream for a while, smooth playback
     * keeps it on the sharp one.
     */
    fun wantsSharp(history: NetworkHistory?, sharpKbps: Int?, now: Long): Boolean? {
        if (history == null) return null
        if (history.stalledAt > 0 && now - history.stalledAt < STALL_MEMORY_MS) return false
        val probe = history.probeKbps?.takeIf { now - history.probeAt < PROBE_MEMORY_MS }
        if (probe != null && probe >= (sharpKbps ?: DEFAULT_SHARP_KBPS) * MARGIN) return true
        if (history.smoothAt > 0 && now - history.smoothAt < SMOOTH_MEMORY_MS) return true
        return null
    }

    /** Download speed of [bytes] read in [millis] after the response headers, or null if too small to tell. */
    fun probeKbps(bytes: Int, millis: Long): Int? {
        if (bytes < MIN_PROBE_BYTES) return null
        return (bytes * 8L / millis.coerceAtLeast(1L)).coerceAtMost(1_000_000L).toInt()
    }

    /**
     * Names the network the phone uses now, so speeds learnt at home don't apply to a café. Wi-Fi
     * and Ethernet are told apart by their gateway; mobile data counts as one network.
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

    private const val PREF_NETWORKS = "stream_networks"
    private const val PREF_BITRATES = "stream_bitrates"
    private const val MAX_NETWORKS = 20
    private val lock = Any()

    fun history(context: Context, key: String): NetworkHistory? = synchronized(lock) {
        networks(context).optJSONObject(key)?.let {
            NetworkHistory(
                probeKbps = it.optInt("probe_kbps").takeIf { kbps -> kbps > 0 },
                probeAt = it.optLong("probe_at"),
                smoothAt = it.optLong("smooth_at"),
                stalledAt = it.optLong("stalled_at"),
            )
        }
    }

    fun recordProbe(context: Context, kbps: Int) = update(context) { entry, now ->
        // Keep the faster of two downloads close together; both are lower bounds.
        val recent = now - entry.optLong("probe_at") < PROBE_MEMORY_MS
        val kept = if (recent) maxOf(kbps, entry.optInt("probe_kbps")) else kbps
        entry.put("probe_kbps", kept).put("probe_at", now)
    }

    fun recordSmooth(context: Context) = update(context) { entry, now -> entry.put("smooth_at", now) }

    fun recordStall(context: Context) = update(context) { entry, now ->
        entry.put("stalled_at", now).remove("smooth_at")
    }

    /** Typical bitrate of [camera]'s stream, measured while it played. */
    fun bitrate(context: Context, camera: String): Int? = synchronized(lock) {
        bitrates(context).optInt(camera).takeIf { it > 0 }
    }

    fun recordBitrate(context: Context, camera: String, kbps: Int) = synchronized(lock) {
        val all = bitrates(context)
        val previous = all.optInt(camera)
        // Smooth over scenes that compress well or badly.
        all.put(camera, if (previous > 0) (previous * 3 + kbps) / 4 else kbps)
        HomeAssistantAuth.prefs(context).edit().putString(PREF_BITRATES, all.toString()).apply()
    }

    private fun update(context: Context, change: (JSONObject, Long) -> Unit) {
        val key = networkKey(context) ?: return
        synchronized(lock) {
            val all = networks(context)
            val entry = all.optJSONObject(key) ?: JSONObject()
            val now = System.currentTimeMillis()
            change(entry, now)
            all.put(key, entry.put("seen_at", now))
            // Forget the networks seen longest ago.
            val keys = all.keys().asSequence().toList()
            if (keys.size > MAX_NETWORKS) {
                keys.sortedBy { all.optJSONObject(it)?.optLong("seen_at") ?: 0L }
                    .take(keys.size - MAX_NETWORKS)
                    .forEach(all::remove)
            }
            HomeAssistantAuth.prefs(context).edit().putString(PREF_NETWORKS, all.toString()).apply()
        }
    }

    private fun networks(context: Context): JSONObject =
        parse(HomeAssistantAuth.prefs(context).getString(PREF_NETWORKS, null))

    private fun bitrates(context: Context): JSONObject =
        parse(HomeAssistantAuth.prefs(context).getString(PREF_BITRATES, null))

    private fun parse(json: String?): JSONObject = try {
        JSONObject(json ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }
}

/**
 * Follows a playing stream from receiver stats sampled every few seconds: its bitrate, whether it
 * played smoothly for a while, and whether frames stopped arriving although the call is connected.
 */
internal class VideoHealth(
    private val stallMs: Long = 4_000,
    private val smoothMs: Long = 20_000,
    private val bitrateMs: Long = 10_000,
) {
    enum class Event { BITRATE, SMOOTH, STALL }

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
        if (Event.STALL !in reported && playingSince > 0L && now - playingSince >= smoothMs &&
            progressAt == now && reported.add(Event.SMOOTH)
        ) {
            events += Event.SMOOTH
        }
        return events
    }
}
