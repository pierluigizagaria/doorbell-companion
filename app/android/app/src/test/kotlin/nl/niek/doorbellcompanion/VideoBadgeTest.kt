package nl.niek.doorbellcompanion

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class VideoBadgeTest {
    @Test
    fun `labels common camera resolutions`() {
        assertEquals("SD", VideoBadge.label(640, 360))
        assertEquals("SD", VideoBadge.label(704, 576))
        assertEquals("HD", VideoBadge.label(1280, 720))
        assertEquals("HD", VideoBadge.label(1920, 1080))
        assertEquals("2K", VideoBadge.label(2304, 1296))
        assertEquals("2K", VideoBadge.label(2560, 1440))
        assertEquals("4K", VideoBadge.label(3840, 2160))
    }

    @Test
    fun `portrait streams get the same label and unknown sizes none`() {
        assertEquals("HD", VideoBadge.label(1080, 1920))
        assertNull(VideoBadge.label(0, 0))
    }
}
