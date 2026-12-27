package nl.niek.doorbellcompanion

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class StreamSpeedTest {
    private val now = 1_000_000_000L

    @Test
    fun `nothing learnt keeps the default rule`() {
        assertNull(StreamSpeed.wantsSharp(null, null, now))
        assertNull(StreamSpeed.wantsSharp(NetworkHistory(), 2_000, now))
    }

    @Test
    fun `a fast download proves the network can carry the sharp stream`() {
        val fast = NetworkHistory(probeKbps = 6_000, probeAt = now - 60_000)
        assertEquals(true, StreamSpeed.wantsSharp(fast, 2_000, now))
        // Without a measured bitrate the sharp stream is assumed to need 4 Mbps, plus headroom.
        assertNull(StreamSpeed.wantsSharp(fast.copy(probeKbps = 5_000), null, now))
    }

    @Test
    fun `a slow download proves nothing, because short downloads underrate speed`() {
        val slow = NetworkHistory(probeKbps = 500, probeAt = now - 60_000)
        assertNull(StreamSpeed.wantsSharp(slow, 2_000, now))
    }

    @Test
    fun `an old download no longer counts`() {
        val old = NetworkHistory(probeKbps = 50_000, probeAt = now - StreamSpeed.PROBE_MEMORY_MS - 1)
        assertNull(StreamSpeed.wantsSharp(old, 2_000, now))
    }

    @Test
    fun `smooth sharp video keeps the network on the sharp stream`() {
        val smooth = NetworkHistory(smoothAt = now - 3_600_000)
        assertEquals(true, StreamSpeed.wantsSharp(smooth, 2_000, now))
    }

    @Test
    fun `a recent stall uses the light stream, then the sharp one is tried again`() {
        val stalled = NetworkHistory(probeKbps = 50_000, probeAt = now - 1_000, stalledAt = now - 60_000)
        assertEquals(false, StreamSpeed.wantsSharp(stalled, 2_000, now))
        val later = now + StreamSpeed.STALL_MEMORY_MS
        assertEquals(true, StreamSpeed.wantsSharp(stalled.copy(probeAt = later - 1_000), 2_000, later))
    }

    @Test
    fun `download speed needs enough bytes`() {
        assertNull(StreamSpeed.probeKbps(4_000, 10))
        assertEquals(8_000, StreamSpeed.probeKbps(100_000, 100))
        assertEquals(1_000_000, StreamSpeed.probeKbps(200_000, 0))
    }

    @Test
    fun `video health reports bitrate, smooth playback and stalls`() {
        val health = VideoHealth()
        var t = 0L
        var bytes = 0L
        var frames = 0L
        val events = mutableListOf<Pair<Long, VideoHealth.Event>>()
        fun tick(playing: Boolean) {
            t += 2_000
            if (playing) {
                bytes += 500_000 // 2 Mbps over 2 s
                frames += 26
            }
            health.sample(bytes, frames, t).forEach { events += t to it }
        }
        repeat(12) { tick(playing = true) }
        assertEquals(VideoHealth.Event.BITRATE, events.first().second)
        assertEquals(2_000, health.kbps)
        assertEquals(true, events.any { it.second == VideoHealth.Event.SMOOTH })
        events.clear()
        repeat(3) { tick(playing = false) }
        assertEquals(listOf(VideoHealth.Event.STALL), events.map { it.second })
        assertEquals(true, events.single().first - 24_000 >= 4_000)
    }

    @Test
    fun `waiting for the first frame is not a stall`() {
        val health = VideoHealth()
        val events = (1..10).flatMap { health.sample(0, 0, it * 2_000L) }
        assertEquals(emptyList<VideoHealth.Event>(), events)
    }
}
