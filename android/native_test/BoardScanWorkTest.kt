@file:Suppress("DEPRECATION")
package com.dash1971.maia_chess

/** Inject failures at the same boundary used by preparation and JNI inference. */
fun main() {
    var checks = 0
    for (phase in listOf("preparation", "inference")) {
        for (failure in listOf(OutOfMemoryError("allocation"), UnsatisfiedLinkError("native"),
                               IllegalArgumentException("no_board"))) {
            val events = mutableListOf<String>()
            var busy = true
            var ownsImage = true
            var replies = 0
            BoardScanWork.run<String>(work = { throw failure }, release = { error ->
                check(error === failure)
                events.add("release"); ownsImage = false; busy = false
            }, complete = { value, error ->
                check(value == null && error === failure)
                check(!busy && !ownsImage) { "$phase must release before reply/retry" }
                check(BoardScanWork.errorCode(error) ==
                    if (failure is IllegalArgumentException) "scan_no_board" else "scan_read_failed")
                events.add("reply"); replies++
                // A callback can immediately start the next operation.
                BoardScanWork.run(work = { "retry" }, release = { check(it == null) },
                    complete = { result, retryError -> check(result == "retry" && retryError == null) })
            })
            check(replies == 1 && events == listOf("release", "reply")); checks++
        }
    }
    var replies = 0
    BoardScanWork.run(work = { "placement" }, release = { check(it == null) }, complete = { value, error ->
        check(value == "placement" && error == null); replies++
    })
    check(replies == 1); checks++
    val cleanupFailure = SecurityException("cleanup")
    BoardScanWork.run(work = { "placement" }, release = { throw cleanupFailure }, complete = { _, error ->
        check(error === cleanupFailure); replies++
    })
    check(replies == 2); checks++
    // Never suppress VM corruption or thread termination as a failed photo.
    for (fatal in listOf(StackOverflowError(), ThreadDeath())) {
        var released = false
        try {
            BoardScanWork.run<String>(work = { throw fatal }, release = { released = true }, complete = { _, _ ->
                error("Fatal errors must propagate")
            })
            error("Fatal error swallowed")
        } catch (error: Throwable) { check(error === fatal && released); checks++ }
    }
    check(BoardScanWork.errorCode(IllegalArgumentException("scan_too_large")) == "scan_too_large"); checks++
    var now = 1_000_000L
    val progress = BoardScanWork.Progress { now }
    now += 4_000_000
    progress.enter("loading_scanner")
    progress.enter("loading_scanner") // The core confirms the same stage; do not reset its timer.
    now += 6_000_000
    progress.enter("finding_board")
    now += 2_000_000
    val active = progress.snapshot()
    check(active["stage"] == "finding_board" && active["durationMs"] == 12L)
    check(active["timings"] == mapOf("preparing_photo" to 4L, "loading_scanner" to 6L,
        "finding_board" to 2L)); checks++
    progress.finish()
    now += 50_000_000
    check(progress.snapshot() == active) { "Final timings must freeze before the reply" }; checks++
    for ((failure, kind) in listOf(OutOfMemoryError("private") to "memory",
        UnsatisfiedLinkError("private") to "native", IllegalArgumentException("private") to "input",
        IllegalStateException("private") to "other")) {
        val diagnostics = progress.snapshot(failure)
        check(diagnostics["failure"] == kind && !diagnostics.toString().contains("private")); checks++
    }
    println("$checks BoardScanWork failure/retry checks passed")
}
