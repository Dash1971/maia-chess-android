@file:Suppress("UNUSED_PARAMETER")
package com.dash1971.maia_chess
import android.app.Activity
import android.content.res.AssetManager
import android.graphics.ScanFaults
import android.media.ExifInterface
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

private class Reply : MethodChannel.Result {
    val done = CountDownLatch(1)
    var value: Any? = null
    var error: String? = null
    var details: Any? = null
    var count = 0
    override fun success(result: Any?) { value = result; count++; done.countDown() }
    override fun error(code: String, message: String?, details: Any?) { error = code; this.details = details; count++; done.countDown() }
    override fun notImplemented() { error("Unexpected method") }
    fun await(): Reply { check(done.await(10, TimeUnit.SECONDS)) { "MethodChannel never replied" }; check(count == 1); return this }
}

fun main(args: Array<String>) {
    val cache = File(args[0], "image-adapter-cache").apply { mkdirs() }
    val assets = File(args[1])
    var checks = 0
    fun token(images: BoardScanWorker): String {
        val source = File(cache, "plugin-photo.jpg").apply { writeBytes(byteArrayOf(1, 2, 3)) }
        val reply = Reply()
        images.prepare(source.path, reply)
        reply.await()
        check(!source.exists()) { "Plugin cache copy leaked" }
        check(reply.error == null) { "Retry failed: ${reply.error}" }
        return (reply.value as Map<*, *>)["token"] as String
    }
    for (stage in listOf("decode", "exif", "matrix", "transform", "thumbnail", "preview", "pixels", "inference")) {
        for (failure in listOf(OutOfMemoryError("allocation"), UnsatisfiedLinkError("native"))) {
            val images = BoardScanWorker(Activity(cache, AssetManager(assets)))
            try {
                val recognition = stage in listOf("pixels", "inference")
                ExifInterface.orientation = if (stage == "transform") 3 else 1
                val existing = if (recognition) token(images) else null
                ScanFaults.hook = { if (it == stage) throw failure }
                val reply = Reply()
                if (recognition) images.recognize(existing, reply)
                else {
                    val source = File(cache, "plugin-photo.jpg").apply { writeBytes(byteArrayOf(1, 2, 3)) }
                    images.prepare(source.path, reply)
                }
                reply.await()
                check(reply.error == "scan_read_failed") { "$stage did not return an error" }
                if (recognition) {
                    val diagnostic = reply.details as Map<*, *>
                    check(diagnostic["failure"] == if (failure is OutOfMemoryError) "memory" else "native")
                    check(!diagnostic.toString().contains(requireNotNull(existing)))
                    check(images.progress(existing) == null)
                }
                check(File(cache, "board-scan").listFiles()!!.isEmpty()) { "$stage leaked image ownership" }
                if (stage !in listOf("decode", "inference")) check(ScanFaults.decoded!!.recycled) { "$stage leaked decoded bitmap" }
                ScanFaults.hook = {}
                ExifInterface.orientation = 1
                val next = token(images)
                val retried = Reply()
                images.recognize(next, retried)
                retried.await()
                check(retried.error == null && (retried.value as Map<*, *>)["placement"] == "6r1/3k4/8/3KP3/8/8/7R/8")
                check((retried.value as Map<*, *>)["whiteAtBottom"] == false) { "Photo orientation must reach Dart" }
                val diagnostic = (retried.value as Map<*, *>)["diagnostics"] as Map<*, *>
                check(diagnostic["stage"] == "reading_pieces" && diagnostic["failure"] == "none")
                check(images.progress(next) == null)
                check(File(cache, "board-scan").listFiles()!!.isEmpty())
                checks++
            } finally { ScanFaults.hook = {}; images.close() }
        }
    }
    // A failed cache rename reports once, cleans the source and allows retry.
    val renameWorker = BoardScanWorker(Activity(cache, AssetManager(assets)))
    val blocked = File(cache, "board-scan")
    try {
        check(blocked.delete())
        blocked.writeText("block rename destination")
        val source = File(cache, "plugin-photo.jpg").apply { writeBytes(byteArrayOf(1, 2, 3)) }
        val reply = Reply()
        renameWorker.prepare(source.path, reply)
        check(reply.await().error == "scan_read_failed")
        check(!source.exists())
        check(blocked.delete() && blocked.mkdir())
        renameWorker.discard(token(renameWorker))
        check(blocked.listFiles()!!.isEmpty())
        checks++
    } finally { renameWorker.close() }
    val directory = File(cache, "board-scan")
    val stale = File(directory, "abcdef-123.jpg").apply { writeText("old scanner photo") }
    val restored = BoardScanWorker(Activity(cache, AssetManager(assets)))
    try {
        check(!stale.exists())
        val next = token(restored)
        restored.discard(next)
        check(directory.listFiles()!!.isEmpty())
        // The worker must neither read nor delete files outside app cache.
        val outside = File(args[0], "outside-photo.jpg").apply { writeText("untouched") }
        try {
            val rejected = Reply()
            restored.prepare(outside.path, rejected)
            check(rejected.await().error == "scan_read_failed" && outside.readText() == "untouched")
        } finally { outside.delete() }
        checks++
    } finally { restored.close() }
    val images = BoardScanWorker(Activity(cache, AssetManager(assets)))
    val release = CountDownLatch(1)
    try {
        val current = token(images)
        val reached = CountDownLatch(1)
        ScanFaults.hook = { if (it == "inference") { reached.countDown(); check(release.await(10, TimeUnit.SECONDS)) } }
        val reply = Reply()
        images.recognize(current, reply)
        check(reached.await(10, TimeUnit.SECONDS))
        check(images.progress("wrong-token") == null)
        check(images.progress(current)?.get("stage") == "reading_pieces")
        release.countDown(); reply.await()
        check(images.progress(current) == null)
        checks++
    } finally { release.countDown(); ScanFaults.hook = {}; images.close() }
    println("$checks production BoardScanWorker failure/retry/lifecycle checks passed (JVM platform doubles; no Android build)")
}
