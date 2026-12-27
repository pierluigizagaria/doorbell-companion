package nl.niek.doorbellcompanion

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class StreamChoiceTest {
    private fun streams(vararg cameras: Pair<String, String>) =
        cameras.mapNotNull { (id, uid) -> StreamChoice.rank(id, uid)?.let { StreamCamera(id, it) } }

    private val unifi = streams(
        "camera.front_high" to "aabbcc_0",
        "camera.front_medium" to "aabbcc_1",
        "camera.front_low" to "aabbcc_2",
        "camera.front_package" to "aabbcc_3",
    )
    private val switchbot = streams(
        "camera.front" to "AA:BB:CC:DD:EE:FF_camera",
        "camera.front_video_hd" to "AA:BB:CC:DD:EE:FF_camera_hd",
    )

    @Test
    fun ranksCommonStreamNames() {
        assertEquals(listOf(3, 2, 1), unifi.map { it.rank })
        assertEquals(listOf(2, 3), switchbot.map { it.rank })
        assertEquals(StreamChoice.HIGH, StreamChoice.rank("camera.porch_clear", "x_0_main"))
        assertEquals(StreamChoice.MEDIUM, StreamChoice.rank("camera.porch_balanced", "x_0_ext"))
        assertEquals(StreamChoice.LOW, StreamChoice.rank("camera.porch_fluent", "x_0_sub"))
        assertNull(StreamChoice.rank("camera.porch_snapshots_fluent", "x_0_snapshots_sub"))
        assertNull(StreamChoice.rank("camera.front_package", "aabbcc_3"))
    }

    @Test
    fun wifiGetsTheSharpestStreamAndMobileDataTheLightest() {
        val twoWay = unifi.map { it.entityId }.toSet()
        val fallback = "camera.front_medium"
        assertEquals("camera.front_high", StreamChoice.pick(unifi, fallback, twoWay, false, VideoQuality.AUTO))
        assertEquals("camera.front_low", StreamChoice.pick(unifi, fallback, twoWay, true, VideoQuality.AUTO))
        assertEquals("camera.front_video_hd", StreamChoice.pick(switchbot, "camera.front", emptySet(), false, VideoQuality.AUTO))
        assertEquals("camera.front", StreamChoice.pick(switchbot, "camera.front", emptySet(), true, VideoQuality.AUTO))
    }

    @Test
    fun anUnknownNetworkKeepsTheDoorbellsCamera() {
        assertEquals("camera.front_medium", StreamChoice.pick(unifi, "camera.front_medium", emptySet(), null, VideoQuality.AUTO))
    }

    @Test
    fun theSettingOverridesTheNetwork() {
        assertEquals("camera.front_high", StreamChoice.pick(unifi, "camera.front_medium", emptySet(), true, VideoQuality.HIGH))
        assertEquals("camera.front_low", StreamChoice.pick(unifi, "camera.front_medium", emptySet(), false, VideoQuality.LIGHT))
    }

    @Test
    fun aStreamThatCanTalkWinsOverASharperOne() {
        val twoWay = setOf("camera.front")
        assertEquals("camera.front", StreamChoice.pick(switchbot, "camera.front", twoWay, false, VideoQuality.AUTO))
        assertEquals("camera.front", StreamChoice.pick(switchbot, "camera.front", twoWay, false, VideoQuality.HIGH))
        // With both able to talk, the network decides again.
        val both = setOf("camera.front", "camera.front_video_hd")
        assertEquals("camera.front_video_hd", StreamChoice.pick(switchbot, "camera.front", both, false, VideoQuality.AUTO))
    }

    @Test
    fun aDoorbellWithOneCameraAlwaysUsesIt() {
        val single = listOf(StreamCamera("camera.door", StreamChoice.MEDIUM))
        for (metered in listOf(true, false, null)) {
            assertEquals("camera.door", StreamChoice.pick(single, "camera.door", emptySet(), metered, VideoQuality.AUTO))
        }
        assertEquals("camera.door", StreamChoice.pick(emptyList(), "camera.door", emptySet(), true, VideoQuality.LIGHT))
    }

    @Test
    fun ranksOnlyTheWordsThatTellADevicesCamerasApart() {
        // ONVIF profiles, as Dahua, Hikvision and Amcrest doorbells expose them.
        val onvif = StreamChoice.streams(listOf(
            Triple("camera.main_door_mainstream", "onvif_main_door_profile_000", ""),
            Triple("camera.main_door_substream", "onvif_main_door_profile_001", ""),
        ), "camera.main_door_substream")
        assertEquals(listOf(StreamChoice.HIGH, StreamChoice.LOW), onvif.map { it.rank })
        // "Main" in the device name says nothing about either stream.
        val named = StreamChoice.streams(listOf(
            Triple("camera.main_door", "abc", ""),
            Triple("camera.main_door_sub", "abc_sub", ""),
        ), "camera.main_door")
        assertEquals(listOf(StreamChoice.MEDIUM, StreamChoice.LOW), named.map { it.rank })
        // Resolutions in names.
        val sized = StreamChoice.streams(listOf(
            Triple("camera.gate_1080p", "gate_a", ""),
            Triple("camera.gate_720p", "gate_b", ""),
            Triple("camera.gate_360p", "gate_c", ""),
        ), "camera.gate_720p")
        assertEquals(listOf(StreamChoice.HIGH, StreamChoice.MEDIUM, StreamChoice.LOW), sized.map { it.rank })
        // Unknown names tie, so the choice keeps the doorbell's own camera as before.
        val unknown = StreamChoice.streams(listOf(
            Triple("camera.porch_a", "porch_a", ""),
            Triple("camera.porch_b", "porch_b", ""),
        ), "camera.porch_b")
        assertEquals("camera.porch_b", StreamChoice.pick(unknown, "camera.porch_b", emptySet(), false, VideoQuality.AUTO))
        assertEquals("camera.porch_b", StreamChoice.pick(unknown, "camera.porch_b", emptySet(), true, VideoQuality.AUTO))
    }

    @Test
    fun keepsEveryLiveCameraOfADoorbellDevice() {
        val cameras = listOf(
            Triple("camera.front", "AA:BB_camera", ""),
            Triple("camera.front_video_hd", "AA:BB_camera_hd", "video_hd"),
            Triple("camera.front_package", "AA:BB_3", ""),
        )
        assertEquals(listOf("camera.front", "camera.front_video_hd"),
            StreamChoice.streams(cameras, "camera.front").map { it.entityId })
        // Discovery's own pick is never dropped.
        assertEquals(listOf("camera.front_package"),
            StreamChoice.streams(listOf(Triple("camera.front_package", "AA:BB_3", "")), "camera.front_package").map { it.entityId })
    }
}
