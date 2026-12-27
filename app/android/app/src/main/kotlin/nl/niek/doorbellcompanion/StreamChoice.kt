package nl.niek.doorbellcompanion

/** One of a doorbell's camera entities that plays live video, with a rough quality rank. */
/** The stream shown first and, when there is a sharper one, the stream that takes over once it plays. */
data class StreamPlan(val first: String, val upgrade: String?)

data class StreamCamera(val entityId: String, val rank: Int)

/** Which stream the user wants: chosen by network, or always the best or lightest one. */
enum class VideoQuality(val key: String) {
    AUTO("auto"), HIGH("high"), LIGHT("light");

    companion object {
        fun of(key: String?) = entries.firstOrNull { it.key == key } ?: AUTO
    }
}

/**
 * Picks the camera entity to stream for a doorbell. Integrations often expose a doorbell as
 * several cameras: UniFi Protect as high, medium and low channels, Reolink as clear, balanced
 * and fluent streams, the SwitchBot integration as a light and an HD one.
 */
object StreamChoice {
    const val HIGH = 3
    const val MEDIUM = 2
    const val LOW = 1

    // Words integrations put in stream names: UniFi Protect, Reolink, ONVIF profiles (Dahua,
    // Hikvision, Amcrest), Tapo and others. Resolutions such as 1080p count too.
    private val highWords = setOf(
        "high", "main", "mainstream", "clear", "hd", "fhd", "qhd", "uhd", "hq", "2k", "4k", "5k", "8k",
    )
    private val lowWords = setOf("low", "sub", "substream", "minor", "fluent", "sd", "lq", "lowres")
    private val ignored = setOf("package", "snapshot", "snapshots")
    private val resolution = Regex("^(\\d{3,4})p$")
    private val separators = Regex("[^a-z0-9]+")

    private fun tokens(vararg names: String): Set<String> =
        names.flatMap { it.lowercase().split(separators) }.filter { it.isNotEmpty() }.toSet()

    /**
     * A quality rank from the words that tell a camera apart, higher for sharper video. Null for
     * cameras that aren't the doorbell's live view, such as a package camera or a snapshot entity.
     * UniFi Protect numbers its channels in the unique ID: 0 high, 1 medium, 2 low, 3 package.
     */
    private fun rank(words: Set<String>, uniqueId: String): Int? {
        val uid = uniqueId.lowercase()
        if (words.any { it in ignored } || uid.endsWith("_3")) return null
        val lines = words.mapNotNull { resolution.find(it)?.groupValues?.get(1)?.toIntOrNull() }
        return when {
            uid.endsWith("_0") || words.any { it in highWords } || lines.any { it >= 1000 } -> HIGH
            uid.endsWith("_2") || words.any { it in lowWords } || lines.any { it < 600 } -> LOW
            else -> MEDIUM
        }
    }

    /** The rank of a camera on its own, from all of its names. */
    fun rank(entityId: String, uniqueId: String, translationKey: String = ""): Int? =
        rank(tokens(entityId, uniqueId, translationKey), uniqueId)

    /**
     * The live cameras of one device, as (entity ID, unique ID, translation key). Words every camera
     * shares, such as the device name in "Main door", say nothing about quality and are ignored.
     * The doorbell's own [camera] always stays, even when its name looks like a package camera.
     */
    fun streams(cameras: List<Triple<String, String, String>>, camera: String): List<StreamCamera> {
        val words = cameras.map { (id, uniqueId, translationKey) -> tokens(id, uniqueId, translationKey) }
        val shared = if (words.size > 1) words.reduce { a, b -> a intersect b } else emptySet()
        return cameras.mapIndexedNotNull { index, (id, uniqueId, _) ->
            val rank = rank(words[index] - shared, uniqueId) ?: if (id == camera) MEDIUM else null
            rank?.let { StreamCamera(id, it) }
        }
    }

    /**
     * The stream to open. Cameras with two-way audio come first, so the visitor can be answered
     * even when only a lighter stream can talk. Among the rest, [light] false gets the sharpest
     * stream and true the lightest; null, when nothing is known about the network, keeps
     * [fallback], the camera discovery picked for the doorbell.
     */
    fun pick(
        streams: List<StreamCamera>,
        fallback: String,
        twoWay: Set<String>,
        light: Boolean?,
        quality: VideoQuality,
    ): String {
        val talking = streams.filter { it.entityId in twoWay }
        val candidates = talking.ifEmpty { streams }
        if (candidates.isEmpty()) return fallback
        val light = when (quality) {
            VideoQuality.HIGH -> false
            VideoQuality.LIGHT -> true
            VideoQuality.AUTO -> light ?: return candidates.firstOrNull { it.entityId == fallback }?.entityId
                ?: candidates.maxBy { it.rank }.entityId
        }
        val rank = if (light) candidates.minOf { it.rank } else candidates.maxOf { it.rank }
        val best = candidates.filter { it.rank == rank }
        // Among equals keep the doorbell's own camera, then discovery order.
        return (best.firstOrNull { it.entityId == fallback } ?: best.first()).entityId
    }
}
