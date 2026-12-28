package nl.niek.doorbellcompanion

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.util.Log
import org.webrtc.VideoFrame
import org.webrtc.VideoSink
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Pictures taken from the live video itself. A doorbell's camera snapshot in Home Assistant is
 * often old or half loaded; a frame that just played is what was really at the door.
 */
internal object LiveFrame {
    private const val MAX_WIDTH = 1280

    /** The last frame saved for [doorbellCamera], from any earlier view or ring. */
    fun load(context: Context, doorbellCamera: String): Bitmap? {
        val file = file(context, doorbellCamera)
        if (!file.isFile) return null
        return try {
            BitmapFactory.decodeFile(file.path)
        } catch (error: RuntimeException) {
            null
        }
    }

    /** The saved JPEG for [doorbellCamera] and when it was taken, or null when there is none. */
    fun saved(context: Context, doorbellCamera: String): Pair<ByteArray, Long>? {
        val file = file(context, doorbellCamera)
        if (!file.isFile) return null
        return try {
            file.readBytes() to file.lastModified()
        } catch (error: Exception) {
            null
        }
    }

    fun save(context: Context, doorbellCamera: String, bitmap: Bitmap) {
        val file = file(context, doorbellCamera)
        try {
            file.parentFile?.mkdirs()
            val temporary = File(file.path + ".tmp")
            temporary.outputStream().use { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }
            if (!temporary.renameTo(file)) temporary.delete()
        } catch (error: Exception) {
            Log.w("DoorbellCompanion", "Unable to save the last frame: ${error.javaClass.simpleName}")
        }
    }

    private fun file(context: Context, doorbellCamera: String): File {
        val name = doorbellCamera.replace(Regex("[^A-Za-z0-9_.-]"), "_")
        return File(File(context.noBackupFilesDir, "frames"), "$name.jpg")
    }

    /** Converts [frame], upright and at most [MAX_WIDTH] wide. Runs off the decoder thread. */
    fun bitmap(frame: VideoFrame): Bitmap? {
        val buffer = frame.buffer
        val scale = min(1f, MAX_WIDTH.toFloat() / buffer.width)
        val width = ((buffer.width * scale).roundToInt() / 2 * 2).coerceAtLeast(2)
        val height = ((buffer.height * scale).roundToInt() / 2 * 2).coerceAtLeast(2)
        val scaled = buffer.cropAndScale(0, 0, buffer.width, buffer.height, width, height)
        val i420 = try { scaled.toI420() } finally { scaled.release() } ?: return null
        val pixels = IntArray(width * height)
        try {
            val dataY = i420.dataY
            val dataU = i420.dataU
            val dataV = i420.dataV
            for (row in 0 until height) {
                val yRow = row * i420.strideY
                val uvRow = (row / 2) * i420.strideU
                val vRow = (row / 2) * i420.strideV
                for (col in 0 until width) {
                    val y = (dataY.get(yRow + col).toInt() and 0xFF) - 16
                    val u = (dataU.get(uvRow + col / 2).toInt() and 0xFF) - 128
                    val v = (dataV.get(vRow + col / 2).toInt() and 0xFF) - 128
                    val c = 1192 * y.coerceAtLeast(0)
                    val r = ((c + 1634 * v) shr 10).coerceIn(0, 255)
                    val g = ((c - 833 * v - 400 * u) shr 10).coerceIn(0, 255)
                    val b = ((c + 2066 * u) shr 10).coerceIn(0, 255)
                    pixels[row * width + col] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
                }
            }
        } finally {
            i420.release()
        }
        val bitmap = Bitmap.createBitmap(pixels, width, height, Bitmap.Config.ARGB_8888)
        if (frame.rotation % 360 == 0) return bitmap
        val upright = Bitmap.createBitmap(
            bitmap, 0, 0, width, height, Matrix().apply { postRotate(frame.rotation.toFloat()) }, true,
        )
        if (upright !== bitmap) bitmap.recycle()
        return upright
    }
}

/**
 * Takes one picture from a video track once it plays steadily, skipping the first frames, which can
 * still be grey or half drawn while the decoder settles.
 */
internal class FrameGrab(
    private val skipFrames: Int = 5,
    private val onBitmap: (Bitmap) -> Unit,
) : VideoSink {
    private val seen = AtomicInteger()
    private val taken = AtomicBoolean()

    override fun onFrame(frame: VideoFrame) {
        if (seen.incrementAndGet() <= skipFrames || !taken.compareAndSet(false, true)) return
        frame.retain()
        HomeAssistantAuth.ioExecutor.execute {
            try {
                LiveFrame.bitmap(frame)?.let(onBitmap)
            } catch (error: RuntimeException) {
                // A texture can become unavailable as a call disconnects.
                Log.w("DoorbellCompanion", "Skipping live frame: ${error.javaClass.simpleName}")
            } finally {
                frame.release()
            }
        }
    }
}
