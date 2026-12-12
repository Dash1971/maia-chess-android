package com.dash1971.maia_chess

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/** The caller retains the picked photo until its preview dialog closes. */
class BoardScanWorker(private val activity: Activity, private val stage: (String) -> Unit) {
    companion object { private const val MAX_SIDE = 1600 }
    private val io = Executors.newSingleThreadExecutor()
    @Volatile private var closed = false

    fun scan(path: String?, reply: MethodChannel.Result) {
        io.execute {
            var reading: BoardScanCore.Reading? = null
            var error: String? = null
            try {
                val source = File(requireNotNull(path))
                require(source.length() in 1..16L * 1024 * 1024) { "scan_too_large" }
                stage("preparing_photo")
                val image = decode(source)
                val rgb = try {
                    val pixels = IntArray(image.width * image.height)
                    image.getPixels(pixels, 0, image.width, 0, 0, image.width, image.height)
                    BoardScanCore.Image(image.width, image.height, pixels)
                } finally { image.recycle() }
                stage("loading_scanner")
                fun model(name: String) = activity.assets.open("flutter_assets/assets/board_scanner/$name")
                    .use { it.readBytes() }
                reading = BoardScanCore.scan(rgb, model("boardfinder-v1-int8.onnx"),
                    model("boardnet-v7-int8.onnx"), stage)
            } catch (_: OutOfMemoryError) {
                error = "scan_too_large"
            } catch (failure: Exception) {
                error = if (failure.message == "no_board") "scan_no_board"
                    else if (failure.message == "scan_too_large") "scan_too_large" else "scan_read_failed"
            }
            activity.runOnUiThread {
                val result = reading
                if (closed || error != null || result == null) {
                    reply.error(error ?: "scan_read_failed", "Could not read board", null)
                } else reply.success(mapOf("placement" to result.placement, "whiteAtBottom" to result.whiteAtBottom))
            }
        }
    }

    fun close() { closed = true; io.shutdown() }
    private fun decode(file: File): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        require(bounds.outWidth in 1..32768 && bounds.outHeight in 1..32768) { "scan_read_failed" }
        var sample = 1
        while ((maxOf(bounds.outWidth, bounds.outHeight) + sample - 1) / sample > MAX_SIDE) sample *= 2
        val bitmap = requireNotNull(BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply {
            inSampleSize = sample; inPreferredConfig = Bitmap.Config.ARGB_8888
        })) { "scan_read_failed" }
        try {
            // Some older Android ExifInterface versions do not support PNG/WebP.
            // A successfully decoded screenshot does not need EXIF to be usable.
            val orientation = try {
                ExifInterface(file.path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            } catch (_: java.io.IOException) { ExifInterface.ORIENTATION_NORMAL }
            val matrix = Matrix()
            when (orientation) {
                ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.setScale(-1f, 1f)
                ExifInterface.ORIENTATION_ROTATE_180 -> matrix.setRotate(180f)
                ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.setScale(1f, -1f)
                ExifInterface.ORIENTATION_TRANSPOSE -> { matrix.setRotate(90f); matrix.postScale(-1f, 1f) }
                ExifInterface.ORIENTATION_ROTATE_90 -> matrix.setRotate(90f)
                ExifInterface.ORIENTATION_TRANSVERSE -> { matrix.setRotate(270f); matrix.postScale(-1f, 1f) }
                ExifInterface.ORIENTATION_ROTATE_270 -> matrix.setRotate(270f)
            }
            if (matrix.isIdentity) return bitmap
            val transformed = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
            if (transformed !== bitmap) bitmap.recycle()
            return transformed
        } catch (error: Throwable) {
            bitmap.recycle()
            throw error
        }
    }
}
