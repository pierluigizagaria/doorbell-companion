package nl.niek.doorbellcompanion

/** The short quality label shown on live video, from the decoded resolution. */
internal object VideoBadge {
    /**
     * Uses the shorter side, so a portrait stream gets the same label as its landscape twin.
     * Cameras sold as 2K send 2304x1296 or 2560x1440, so 2K starts at 1296 lines.
     */
    fun label(width: Int, height: Int): String? {
        val lines = minOf(width, height)
        return when {
            lines <= 0 -> null
            lines >= 2160 -> "4K"
            lines >= 1296 -> "2K"
            lines >= 720 -> "HD"
            else -> "SD"
        }
    }
}
