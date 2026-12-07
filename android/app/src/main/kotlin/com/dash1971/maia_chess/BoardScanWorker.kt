package com.dash1971.maia_chess

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.util.UUID
import java.util.concurrent.Executors

/** Bounded preparation and offline inference. Photo acquisition belongs to image_picker. */
class BoardScanWorker(private val activity: Activity) {
    companion object {
        private const val MAX_BYTES = 16 * 1024 * 1024
        private const val MAX_SIDE = 1600
        private const val FINDER_SHA = "92df98ca72bf8c9c67196a134188b3cc005681d35262724172ba61f705625f4f"
        private const val READER_SHA = "b33235d84673b3f35e75edf8a307a073926d57e971b46785cc4fd0435f55139d"
    }
    private val io = Executors.newSingleThreadExecutor()
    private val directory = File(activity.cacheDir, "board-scan").apply { mkdirs() }
    @Volatile private var closed = false
    private var preparing = false
    @Volatile private var current: File? = null
    @Volatile private var reading = false
    @Volatile private var progress: BoardScanWork.Progress? = null

    init { directory.listFiles()?.forEach { it.delete() } }

    fun busy(): Boolean = closed || preparing || reading || current != null

    fun prepare(path: String?, reply: MethodChannel.Result) {
        // image_picker returns app-private cache copies, never gallery originals.
        val source = try { path?.let { File(it).canonicalFile } } catch (_: java.io.IOException) { null }
        if (source == null || !source.isFile || !source.path.startsWith(activity.cacheDir.canonicalPath + File.separator)
            || source.parentFile == directory.canonicalFile) {
            reply.error("scan_read_failed", "Invalid image source", null); return
        }
        if (busy()) {
            source.delete(); reply.error("scan_busy", "Scanner is busy", null); return
        }
        preparing = true
        io.execute {
            var target: File? = null
            val started = System.nanoTime()
            BoardScanWork.run(work = {
                require(source.length() in 1..MAX_BYTES.toLong()) { "scan_too_large" }
                val file = File(directory, "${UUID.randomUUID()}.jpg")
                target = file
                require(source.renameTo(file)) { "scan_read_failed" }
                val bitmap = decode(file)
                val preview = try {
                    val thumb = Bitmap.createScaledBitmap(bitmap,
                        maxOf(1, bitmap.width * 240 / maxOf(bitmap.width, bitmap.height)),
                        maxOf(1, bitmap.height * 240 / maxOf(bitmap.width, bitmap.height)), true)
                    try { ByteArrayOutputStream().use { out -> thumb.compress(Bitmap.CompressFormat.JPEG, 80, out); out.toByteArray() } }
                    finally { if (thumb !== bitmap) thumb.recycle() }
                } finally { bitmap.recycle() }
                Pair(file, preview)
            }, release = { failure ->
                source.delete()
                if (failure != null) target?.delete()
            }, complete = { prepared, failure ->
                activity.runOnUiThread {
                    preparing = false
                    if (failure != null) reply.error(BoardScanWork.errorCode(failure), "Could not read image", null)
                    else {
                        val (file, preview) = requireNotNull(prepared)
                        if (closed) { file.delete(); reply.success(null) }
                        else { current = file; reply.success(mapOf("token" to file.name, "preview" to preview,
                            "preparationMs" to (System.nanoTime() - started) / 1_000_000)) }
                    }
                }
            })
        }
    }

    fun recognize(token: String?, reply: MethodChannel.Result) {
        val file = current
        if (closed || reading || file == null || token != file.name) {
            reply.error("scan_stale", "Image is no longer available", null); return
        }
        reading = true
        val status = BoardScanWork.Progress()
        progress = status
        io.execute {
            BoardScanWork.run(work = {
                val image = decode(file)
                val rgb = try {
                    val pixels = IntArray(image.width * image.height)
                    image.getPixels(pixels, 0, image.width, 0, 0, image.width, image.height)
                    BoardScanCore.Image(image.width, image.height, pixels)
                } finally { image.recycle() }
                status.enter("loading_scanner")
                val result = BoardScanCore.scan(rgb,
                    model("boardfinder-v1-int8.onnx", 1428260, FINDER_SHA),
                    model("boardnet-v7-int8.onnx", 2030975, READER_SHA), status::enter)
                Pair(result.placement, result.whiteAtBottom)
            }, release = {
                try { file.delete() }
                finally { status.finish(); if (current == file) current = null; reading = false; progress = null }
            }, complete = { reading, failure ->
                // Finalize ownership before replying: immediate retry must not see
                // the previous job as busy or delete the next job's file.
                activity.runOnUiThread {
                    val diagnostics = status.snapshot(failure)
                    if (closed) reply.error("scan_stale", "Scanner closed", diagnostics)
                    else if (failure != null) reply.error(BoardScanWork.errorCode(failure), "Could not read board", diagnostics)
                    else {
                        val (placement, whiteAtBottom) = requireNotNull(reading)
                        reply.success(mapOf("placement" to placement, "whiteAtBottom" to whiteAtBottom,
                            "diagnostics" to diagnostics))
                    }
                }
            })
        }
    }
    fun progress(token: String?): Map<String, Any>? =
        if (!closed && reading && token != null && token == current?.name) progress?.snapshot() else null

    fun discard(token: String?) {
        val file = current ?: return
        if (token != file.name || reading) return
        file.delete(); current = null
    }
    fun close() {
        closed = true
        if (!reading) { current?.delete(); current = null }
        io.shutdown() // In-flight inference releases its sessions and image in finally.
    }
    private fun model(name: String, size: Int, hash: String): ByteArray {
        val bytes = activity.assets.open("flutter_assets/assets/board_scanner/$name").use { it.readBytes() }
        require(bytes.size == size && MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(it) } == hash) { "scan_model_invalid" }
        return bytes
    }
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
