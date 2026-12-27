package nl.niek.doorbellcompanion

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class CropTest {
    private fun assertCrop(expected: Crop, actual: Crop) {
        assertEquals(expected.left, actual.left, 0.001f)
        assertEquals(expected.top, actual.top, 0.001f)
        assertEquals(expected.width, actual.width, 0.001f)
        assertEquals(expected.height, actual.height, 0.001f)
    }

    @Test
    fun landscapeVideoFillingAPortraitPhoneShowsTheCenter() {
        // 16:9 on a 1080 x 2400 screen scales to 4267 x 2400.
        val crop = Crop.filled(16f / 9f, 1080f, 2400f)
        assertCrop(Crop(0.3734f, 0f, 0.2531f, 1f), crop)
        assertTrue(crop.cropped)
    }

    @Test
    fun panningMovesTheVisiblePartTheOtherWay() {
        // Moving the video right brings its left side into view.
        val left = Crop.of(4267f, 2400f, 1080f, 2400f, translationX = 1000f)
        assertCrop(Crop(0.1391f, 0f, 0.2531f, 1f), left)
        val right = Crop.of(4267f, 2400f, 1080f, 2400f, translationX = -1000f)
        assertCrop(Crop(0.6078f, 0f, 0.2531f, 1f), right)
    }

    @Test
    fun theVisiblePartStaysInsideTheFrame() {
        val crop = Crop.of(4267f, 2400f, 1080f, 2400f, translationX = 5000f)
        assertCrop(Crop(0f, 0f, 0.2531f, 1f), crop)
    }

    @Test
    fun aFittedFrameIsNotCropped() {
        assertFalse(Crop.of(1080f, 608f, 1080f, 2400f).cropped)
        assertFalse(Crop.filled(0f, 1080f, 2400f).cropped)
        assertFalse(Crop.filled(16f / 9f, 1920f, 1080f).cropped)
    }
}
