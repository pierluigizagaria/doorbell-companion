package nl.niek.doorbellcompanion

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class StreamHealthTest {
    @Test
    fun `video health reports the bitrate and a stall`() {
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
        assertEquals(listOf(VideoHealth.Event.BITRATE), events.map { it.second })
        assertEquals(2_000, health.kbps)
        events.clear()
        repeat(3) { tick(playing = false) }
        assertEquals(listOf(VideoHealth.Event.STALL), events.map { it.second })
        assertTrue(events.single().first - 24_000 >= 5_000)
        // Playing again and freezing again is a new stall.
        events.clear()
        repeat(2) { tick(playing = true) }
        repeat(3) { tick(playing = false) }
        assertEquals(listOf(VideoHealth.Event.STALL), events.map { it.second })
    }

    @Test
    fun `waiting for the first frame is not a stall`() {
        val health = VideoHealth()
        val events = (1..10).flatMap { health.sample(0, 0, it * 2_000L) }
        assertEquals(emptyList<VideoHealth.Event>(), events)
    }
}
