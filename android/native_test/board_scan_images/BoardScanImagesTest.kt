@file:Suppress("UNUSED_PARAMETER")
package com.dash1971.maia_chess
import android.app.Activity
import android.content.Intent
import android.content.res.AssetManager
import android.graphics.ScanFaults
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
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
    for ((sdk, expected) in listOf(35 to "get-content", 36 to "photo-picker", 37 to "photo-picker")) {
        Build.VERSION.SDK_INT = sdk
        val activity = Activity(cache, AssetManager(assets))
        val picker = BoardScanImages(activity, null)
        try {
            picker.pick(false, Reply())
            check(activity.launched.single().action == expected)
            check(activity.launched.single().type == "image/*")
            picker.onResult(2302, 0, null)
            checks++
        } finally { picker.close() }
    }
    val fallbackActivity = Activity(cache, AssetManager(assets)).apply { failPhotoPicker = true }
    val fallbackPicker = BoardScanImages(fallbackActivity, null)
    try {
        fallbackPicker.pick(false, Reply())
        check(fallbackActivity.launched.map { it.action } == listOf("photo-picker", "get-content"))
        fallbackPicker.onResult(2302, 0, null)
        checks++
    } finally { fallbackPicker.close() }
    fun token(images: BoardScanImages): String {
        val reply = Reply()
        images.pick(false, reply)
        check(images.onResult(2302, Activity.RESULT_OK, Intent().apply { data = Uri("selected") }))
        reply.await()
        check(reply.error == null) { "Retry failed: ${reply.error}" }
        return (reply.value as Map<*, *>)["token"] as String
    }
    for (stage in listOf("decode", "exif", "matrix", "transform", "thumbnail", "preview", "pixels", "inference")) {
        for (failure in listOf(OutOfMemoryError("allocation"), UnsatisfiedLinkError("native"))) {
            val images = BoardScanImages(Activity(cache, AssetManager(assets)), null)
            try {
                val recognition = stage in listOf("pixels", "inference")
                ExifInterface.orientation = if (stage == "transform") 3 else 1
                val existing = if (recognition) token(images) else null
                ScanFaults.hook = { if (it == stage) throw failure }
                val reply = Reply()
                if (recognition) images.recognize(existing, reply)
                else {
                    images.pick(false, reply)
                    images.onResult(2302, Activity.RESULT_OK, Intent().apply { data = Uri("selected") })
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
    // Restored activity has no Dart picker callback: discard its stale capture.
    val directory = File(cache, "board-scan")
    val stale = File(directory, "abcdef-123.jpg").apply { writeText("old camera photo") }
    val restored = BoardScanImages(Activity(cache, AssetManager(assets)), stale.name)
    try {
        check(restored.onResult(2301, Activity.RESULT_OK, null))
        check(!stale.exists())
        val next = token(restored)
        restored.discard(next)
        check(directory.listFiles()!!.isEmpty())
        checks++
    } finally { restored.close() }
    val images = BoardScanImages(Activity(cache, AssetManager(assets)), null)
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
    println("$checks production BoardScanImages failure/retry/lifecycle checks passed (JVM platform doubles; no Android build)")
}
