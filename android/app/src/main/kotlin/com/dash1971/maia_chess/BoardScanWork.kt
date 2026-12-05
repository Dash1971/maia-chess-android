package com.dash1971.maia_chess

/** Boundary for image preparation and JNI inference. Release ownership before
 * returning to Flutter, including after memory exhaustion or native-link errors.
 * A dying/corrupt VM is not a recoverable scan failure.
 */
internal object BoardScanWork {
    /** Content-free, monotonic timings. No image, token, placement or exception text. */
    class Progress(private val clock: () -> Long = System::nanoTime) {
        private val started = clock()
        private var changed = started
        private var stopped: Long? = null
        private var stage = "preparing_photo"
        private val timings = linkedMapOf<String, Long>()

        @Synchronized fun enter(next: String) {
            require(next in STAGES)
            if (stopped != null || next == stage) return
            require(STAGES.indexOf(next) > STAGES.indexOf(stage))
            val now = clock()
            timings[stage] = (now - changed) / 1_000_000
            stage = next; changed = now
        }

        @Synchronized fun finish() { if (stopped == null) stopped = clock() }

        @Synchronized fun snapshot(failure: Throwable? = null): Map<String, Any> {
            val now = stopped ?: clock()
            return mapOf(
                "stage" to stage,
                "durationMs" to (now - started) / 1_000_000,
                "timings" to (timings + (stage to (now - changed) / 1_000_000)),
                "failure" to when (failure) {
                    null -> "none"
                    is OutOfMemoryError -> "memory"
                    is LinkageError -> "native"
                    is IllegalArgumentException -> "input"
                    else -> "other"
                })
        }

        companion object {
            private val STAGES = listOf("preparing_photo", "loading_scanner", "finding_board",
                "preparing_board", "reading_pieces")
        }
    }

    fun <T> run(work: () -> T, release: (Throwable?) -> Unit,
                complete: (T?, Throwable?) -> Unit) {
        var value: T? = null
        var failure: Throwable? = null
        try { value = work() }
        catch (error: Throwable) { failure = error; recoverable(error) }
        finally {
            try { release(failure) }
            catch (error: Throwable) { recoverable(error); if (failure == null) failure = error }
        }
        complete(value, failure)
    }

    @Suppress("DEPRECATION") // Android can still terminate a worker this way.
    private fun recoverable(error: Throwable) {
        if (error is ThreadDeath || (error is VirtualMachineError && error !is OutOfMemoryError)) throw error
    }

    fun errorCode(error: Throwable): String = when (error.message) {
        "no_board" -> "scan_no_board"
        "scan_too_large" -> "scan_too_large"
        else -> "scan_read_failed"
    }
}
