package com.dash1971.maia_chess

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.app.ActivityManager
import android.os.Bundle
import android.os.Build
import android.view.WindowManager
import android.system.Os
import android.system.OsConstants
import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.security.MessageDigest
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.util.concurrent.Executors

internal object MaiaEngine {
    private val MODEL_ASSET = BuildConfig.MAIA_MODEL_ASSET
    private val MODEL_FILE = BuildConfig.MAIA_MODEL_FILE
    private val EXPECTED_MODEL_BYTES = BuildConfig.MAIA_MODEL_BYTES
    private val EXPECTED_MODEL_SHA256 = BuildConfig.MAIA_MODEL_SHA256
    private val environment = OrtEnvironment.getEnvironment()
    private val executor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "maia-inference").apply { isDaemon = true }
    }
    private var session: OrtSession? = null

    fun execute(block: () -> Unit) = executor.execute(block)

    fun release() = executor.execute {
        synchronized(this) {
            session?.close()
            session = null
        }
    }

    @Synchronized
    fun session(context: Context, onPhase: (String) -> Unit): OrtSession {
        session?.let {
            onPhase("maia-session-cached")
            return it
        }
        val model = cachedModel(context, onPhase)
        onPhase("maia-session-create")
        val created = OrtSession.SessionOptions().use { options ->
            // Keep peak memory and thread pressure predictable on 6 GB phones.
            options.setIntraOpNumThreads(2)
            options.setInterOpNumThreads(1)
            options.setExecutionMode(OrtSession.SessionOptions.ExecutionMode.SEQUENTIAL)
            options.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.BASIC_OPT)
            options.setMemoryPatternOptimization(false)
            environment.createSession(model.absolutePath, options)
        }
        session = created
        return created
    }

    fun modelCacheBytes(context: Context): Long = File(context.noBackupFilesDir, MODEL_FILE).length()

    fun modelCacheValid(context: Context): Boolean = modelCacheBytes(context) == EXPECTED_MODEL_BYTES

    fun expectedModelBytes(): Long = EXPECTED_MODEL_BYTES

    @Synchronized
    fun cachedModel(context: Context, onPhase: (String) -> Unit): File {
        val target = File(context.noBackupFilesDir, MODEL_FILE)
        val legacy = File(context.cacheDir, MODEL_FILE)
        if (target.length() == EXPECTED_MODEL_BYTES) {
            legacy.delete()
            onPhase("maia-model-cache-hit")
            return target
        }
        // Move the verified cache copy once; upgrading must not need another
        // model's worth of free storage on an already nearly full device.
        if (legacy.length() == EXPECTED_MODEL_BYTES) {
            onPhase("maia-model-checksum")
            val digest = MessageDigest.getInstance("SHA-256")
            legacy.inputStream().use { input ->
                val buffer = ByteArray(1024 * 1024)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    digest.update(buffer, 0, count)
                }
            }
            val sha256 = digest.digest().joinToString("") { "%02x".format(it) }
            if (sha256 == EXPECTED_MODEL_SHA256) {
                if (!legacy.renameTo(target)) {
                    throw IOException("Could not move the verified Maia model")
                }
                onPhase("maia-model-cache-moved")
                return target
            }
        }

        onPhase("maia-model-copy")
        val temporary = File(context.noBackupFilesDir, "$MODEL_FILE.tmp")
        if (temporary.exists() && !temporary.delete()) {
            throw IOException("Could not clear an incomplete Maia model")
        }
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            context.assets.open(MODEL_ASSET).use { input ->
                FileOutputStream(temporary).use { output ->
                    val buffer = ByteArray(1024 * 1024)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        digest.update(buffer, 0, count)
                        output.write(buffer, 0, count)
                    }
                    output.fd.sync()
                }
            }
            if (temporary.length() != EXPECTED_MODEL_BYTES) {
                throw IOException(
                    "Maia model copy has ${temporary.length()} bytes; expected $EXPECTED_MODEL_BYTES"
                )
            }
            onPhase("maia-model-checksum")
            val sha256 = digest.digest().joinToString("") { "%02x".format(it) }
            if (sha256 != EXPECTED_MODEL_SHA256) {
                throw IOException("Maia model checksum mismatch")
            }
            if (target.exists() && !target.delete()) {
                throw IOException("Could not replace an invalid Maia model")
            }
            if (!temporary.renameTo(target)) {
                throw IOException("Could not publish the verified Maia model")
            }
            // Remove older caches only after the SHA-256-verified copy is durable.
            legacy.delete()
            File(context.cacheDir, "maia3-79m-3454b03a.onnx").delete()
            File(context.cacheDir, "maia3-79m.onnx").delete()
            File(context.cacheDir, "maia3-5m.onnx").delete()
            return target
        } finally {
            if (temporary.exists()) temporary.delete()
        }
    }
}

class MainActivity : FlutterActivity() {
    private val devDiagnostics by lazy { if (BuildConfig.FLAVOR == "dev") DevDiagnostics(this) else null }
    private val channelName = "maia_chess/engine"
    private var methodChannel: MethodChannel? = null
    private var chessnutBridge: ChessnutBridge? = null
    private var soundEffectBridge: SoundEffectBridge? = null
    private var restoredSamplingDocument: String? = null
    private var restoredBoardScanCapture: String? = null
    private val boardScanImages by lazy { BoardScanImages(this, restoredBoardScanCapture) }
    private val samplingDocuments by lazy { SamplingDocuments(this, restoredSamplingDocument) }
    private val documents by lazy { PgnDocuments(this) }

    @Volatile
    private var engineAttached = false

    private fun setProcessPhase(phase: String) {
        devDiagnostics?.record("engine.$phase")
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        try {
            val value = phase.take(128).toByteArray(Charsets.UTF_8)
            (getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager)
                .setProcessStateSummary(value)
        } catch (_: RuntimeException) {
            // Process-state summaries are diagnostic hints and may be throttled.
        }
    }

    private fun exitReasonName(reason: Int): String = when (reason) {
        0 -> "unknown"
        1 -> "exit-self"
        2 -> "signaled"
        3 -> "low-memory"
        4 -> "crash"
        5 -> "native-crash"
        6 -> "anr"
        7 -> "initialization-failure"
        8 -> "permission-change"
        9 -> "excessive-resource-usage"
        10 -> "user-requested"
        11 -> "user-stopped"
        12 -> "dependency-died"
        13 -> "other"
        14 -> "freezer"
        15 -> "package-state-change"
        16 -> "package-updated"
        17 -> "anomaly"
        18 -> "memory-limiter"
        else -> "reason-$reason"
    }

    private fun previousExits(activityManager: ActivityManager): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return emptyList()
        return try {
            activityManager.getHistoricalProcessExitReasons(packageName, 0, 3).map { info ->
                buildMap {
                    put("timestampMs", info.timestamp)
                    put("reason", info.reason)
                    put("reasonName", exitReasonName(info.reason))
                    put("status", info.status)
                    put("importance", info.importance)
                    put("pssKb", info.pss)
                    put("rssKb", info.rss)
                    put(
                        "description",
                        (info.description ?: "")
                            .replace('\n', ' ')
                            .replace('\r', ' ')
                            .take(300),
                    )
                    put(
                        "stateSummary",
                        info.processStateSummary
                            ?.toString(Charsets.UTF_8)
                            ?.replace('\n', ' ')
                            ?.replace('\r', ' ')
                            ?.take(128)
                            ?: "",
                    )
                }
            }
        } catch (_: RuntimeException) {
            emptyList()
        }
    }

    private fun systemDiagnostics(): Map<String, Any> {
        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memory = ActivityManager.MemoryInfo().also(activityManager::getMemoryInfo)
        val runtime = Runtime.getRuntime()
        val pageSize = try {
            Os.sysconf(OsConstants._SC_PAGESIZE)
        } catch (_: Exception) {
            -1L
        }
        return buildMap {
            put("manufacturer", Build.MANUFACTURER)
            put("model", Build.MODEL)
            put("device", Build.DEVICE)
            put("product", Build.PRODUCT)
            put("androidRelease", Build.VERSION.RELEASE)
            put("sdkInt", Build.VERSION.SDK_INT)
            put("securityPatch", Build.VERSION.SECURITY_PATCH)
            put("buildId", Build.ID)
            put("buildDisplay", Build.DISPLAY)
            put("supportedAbis", Build.SUPPORTED_ABIS.toList())
            put("pageSizeBytes", pageSize)
            put("processors", runtime.availableProcessors())
            put("ramTotalBytes", memory.totalMem)
            put("ramAvailableBytes", memory.availMem)
            put("ramLowThresholdBytes", memory.threshold)
            put("ramLow", memory.lowMemory)
            put("lowRamDevice", activityManager.isLowRamDevice)
            put("memoryClassMb", activityManager.memoryClass)
            put("largeMemoryClassMb", activityManager.largeMemoryClass)
            put("heapMaxBytes", runtime.maxMemory())
            put("heapTotalBytes", runtime.totalMemory())
            put("heapFreeBytes", runtime.freeMemory())
            put("storageFreeBytes", filesDir.freeSpace)
            put("storageTotalBytes", filesDir.totalSpace)
            put("modelCacheBytes", MaiaEngine.modelCacheBytes(applicationContext))
            put("modelCacheExpectedBytes", MaiaEngine.expectedModelBytes())
            put("modelCacheValid", MaiaEngine.modelCacheValid(applicationContext))
            put("bluetooth", chessnutBridge?.diagnosticsSnapshot() ?: emptyMap<String, Any>())
            put("previousExits", previousExits(activityManager))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                put(
                    "lowMemoryKillReportSupported",
                    ActivityManager.isLowMemoryKillReportSupported(),
                )
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        engineAttached = true
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickBoardScanImage" -> boardScanImages.pick(call.argument<Boolean>("camera") == true, result)
                    "recognizeBoardScanImage" -> boardScanImages.recognize(call.argument<String>("token"), result)
                    "boardScanProgress" -> result.success(boardScanImages.progress(call.argument<String>("token")))
                    "discardBoardScanImage" -> { boardScanImages.discard(call.argument<String>("token")); result.success(null) }
                    "samplingMetadata" -> result.success(mapOf(
                        "appVersion" to BuildConfig.VERSION_NAME,
                        "versionCode" to BuildConfig.VERSION_CODE,
                        "flavor" to BuildConfig.FLAVOR,
                        "model" to BuildConfig.MAIA_MODEL_FILE,
                        "modelSha256" to BuildConfig.MAIA_MODEL_SHA256,
                        "runtime" to "onnxruntime-android",
                        "runtimeVersion" to BuildConfig.MAIA_RUNTIME_VERSION,
                        "provider" to "CPU"
                    ))
                    "saveSamplingData" -> samplingDocuments.save(result,
                        call.argument<Boolean>("readable") == true,
                        call.argument<Boolean>("share") == true,
                        call.argument<String>("shareTitle") ?: "")
                    "dataDirectory" -> result.success(filesDir.absolutePath)
                    "systemDiagnostics" -> result.success(systemDiagnostics())
                    "devTraceContext", "devTraceReport", "saveDevDiagnostics" -> {
                        val trace = devDiagnostics
                        if (trace == null) result.error("unsupported", "Dev only", null) else trace.handle(call, result)
                    }
                    "openPgnFile" -> documents.open(result)
                    "savePgnFile" -> documents.save(call.argument<String>("pgn") ?: "", result)
                    "sharePgn" -> documents.share(call.argument<String>("pgn") ?: "", result, call.argument<String>("shareTitle") ?: "Share PGN")
                    "shareFen" -> {
                        val fen = call.argument<String>("fen")
                        if (fen.isNullOrBlank() || fen.length > 512) {
                            result.error("bad_arguments", "Expected a FEN position", null)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_SEND).apply {
                                    type = "text/plain"
                                    putExtra(Intent.EXTRA_TEXT, fen)
                                }
                                startActivity(Intent.createChooser(intent, call.argument<String>("shareTitle") ?: "FEN"))
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("share_failed", error.javaClass.simpleName, null)
                            }
                        }
                    }
                    "openUrl" -> {
                        val uri = call.argument<String>("url")?.let(Uri::parse)
                        if (uri == null || uri.scheme?.lowercase() !in setOf("http", "https")) {
                            result.error("bad_arguments", "Expected an HTTP or HTTPS URL", null)
                            return@setMethodCallHandler
                        }
                        try {
                            startActivity(
                                Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE)
                            )
                            result.success(null)
                        } catch (error: ActivityNotFoundException) {
                            result.error("url_unavailable", "No app can open this URL", null)
                        } catch (error: SecurityException) {
                            result.error("url_blocked", error.message, null)
                        }
                    }

                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled")
                        if (enabled == null) {
                            result.error("bad_arguments", "Expected enabled", null)
                        } else {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                            result.success(null)
                        }
                    }

                    "release" -> {
                        MaiaEngine.release()
                        result.success(null)
                    }

                    "predict" -> predict(call.argument("tokens"), call.argument("selfElo"), call.argument("opponentElo"), result, call.argument<Boolean>("includeValue") == true)
                    else -> result.notImplemented()
                }
            }
        }
        chessnutBridge = ChessnutBridge(this, flutterEngine.dartExecutor.binaryMessenger, devDiagnostics)
        soundEffectBridge = SoundEffectBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        setProcessPhase("app-ready")
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        restoredSamplingDocument = savedInstanceState?.getString("samplingDocumentSnapshot")
        restoredBoardScanCapture = savedInstanceState?.getString("boardScanCapture")
        super.onCreate(savedInstanceState)
        boardScanImages // Initialize cleanup of abandoned private scanner files.
    }

    override fun onSaveInstanceState(outState: Bundle) {
        samplingDocuments.saveState()?.let { outState.putString("samplingDocumentSnapshot", it) }
        boardScanImages.saveState()?.let { outState.putString("boardScanCapture", it) }
        super.onSaveInstanceState(outState)
    }

    override fun onStart() {
        super.onStart()
        devDiagnostics?.record("activity.start")
        soundEffectBridge?.resume()
    }

    override fun onStop() {
        devDiagnostics?.record("activity.stop")
        soundEffectBridge?.pause()
        super.onStop()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (boardScanImages.onResult(requestCode, resultCode, data)) return
        if (devDiagnostics?.onResult(requestCode, resultCode, data) == true) return
        if (!samplingDocuments.onResult(requestCode, resultCode, data) && !documents.onResult(requestCode, resultCode, data)) super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (chessnutBridge?.onRequestPermissionsResult(requestCode, permissions, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onTrimMemory(level: Int) {
        devDiagnostics?.record("activity.trim-memory", mapOf("level" to level))
        super.onTrimMemory(level)
    }

    override fun onDestroy() {
        devDiagnostics?.record("activity.destroy")
        devDiagnostics?.close()
        samplingDocuments.close()
        documents.close()
        boardScanImages.close()
        super.onDestroy()
    }

    private fun predict(
        tokens: FloatArray?,
        selfElo: Int?,
        opponentElo: Int?,
        result: MethodChannel.Result,
        includeValue: Boolean = false,
    ) {
        if (tokens == null || tokens.size != 64 * 97 || selfElo == null || opponentElo == null) {
            result.error("bad_arguments", "Expected 6208 float tokens and two Elo values", null)
            return
        }
        val appContext = applicationContext
        setProcessPhase("maia-queued")
        MaiaEngine.execute {
            try {
                setProcessPhase("maia-input-tensors")
                OnnxTensor.createTensor(
                    OrtEnvironment.getEnvironment(),
                    FloatBuffer.wrap(tokens),
                    longArrayOf(1, 64, 97),
                ).use { tokenTensor ->
                    OnnxTensor.createTensor(
                        OrtEnvironment.getEnvironment(),
                        LongBuffer.wrap(longArrayOf(selfElo.toLong())),
                        longArrayOf(1),
                    ).use { selfTensor ->
                        OnnxTensor.createTensor(
                            OrtEnvironment.getEnvironment(),
                            LongBuffer.wrap(longArrayOf(opponentElo.toLong())),
                            longArrayOf(1),
                        ).use { opponentTensor ->
                            val session = MaiaEngine.session(appContext, ::setProcessPhase)
                            setProcessPhase("maia-inference")
                            session.run(
                                mapOf(
                                    "tokens" to tokenTensor,
                                    "self_elo" to selfTensor,
                                    "opponent_elo" to opponentTensor,
                                )
                            ).use { outputs ->
                                @Suppress("UNCHECKED_CAST")
                                val logits = outputs.get("move_logits").get().value as Array<FloatArray>
                                val moves = logits[0].copyOf()
                                val payload: Any = if (includeValue) {
                                    @Suppress("UNCHECKED_CAST")
                                    val values = outputs.get("value_logits").get().value as Array<FloatArray>
                                    val outcome = values[0].copyOf()
                                    require(outcome.size == 3 && outcome.all { it.isFinite() }) {
                                        "Expected finite Loss/Draw/Win logits"
                                    }
                                    mapOf("move_logits" to moves, "value_logits" to outcome)
                                } else moves
                                setProcessPhase("app-ready")
                                runOnUiThread {
                                    if (engineAttached) result.success(payload)
                                }
                            }
                        }
                    }
                }
            } catch (error: Throwable) {
                setProcessPhase("maia-error")
                runOnUiThread {
                    if (engineAttached) {
                        result.error("inference_failed", error.message, error.stackTraceToString())
                    }
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        engineAttached = false
        chessnutBridge?.close()
        chessnutBridge = null
        soundEffectBridge?.close()
        soundEffectBridge = null
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
