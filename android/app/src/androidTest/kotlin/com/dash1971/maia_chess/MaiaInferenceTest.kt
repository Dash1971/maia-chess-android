package com.dash1971.maia_chess

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import java.nio.FloatBuffer
import java.nio.LongBuffer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class MaiaInferenceTest {
    @Test
    fun packagedModelReturnsPolicyVector() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val durable = MaiaEngine.cachedModel(context) {}
        assertEquals(context.noBackupFilesDir, durable.parentFile)
        val legacy = File(context.cacheDir, BuildConfig.MAIA_MODEL_FILE)
        // Recreate the pre-update location with a rename, never a second copy.
        assertTrue(durable.renameTo(legacy))
        val phases = mutableListOf<String>()
        val model = MaiaEngine.cachedModel(context) { phases.add(it) }
        assertEquals(durable, model)
        assertFalse(legacy.exists())
        assertFalse(phases.contains("maia-model-copy"))
        assertEquals(BuildConfig.MAIA_MODEL_BYTES, model.length())
        assertEquals(BuildConfig.MAIA_MODEL_BYTES, MaiaEngine.modelCacheBytes(context))
        assertTrue(MaiaEngine.modelCacheValid(context))
        // Reuse no longer depends on an entry in Android's evictable cache.
        phases.clear()
        assertEquals(model, MaiaEngine.cachedModel(context) { phases.add(it) })
        assertEquals(listOf("maia-model-cache-hit"), phases)

        val environment = OrtEnvironment.getEnvironment()
        environment.createSession(model.absolutePath).use { session ->
            OnnxTensor.createTensor(
                environment,
                FloatBuffer.wrap(FloatArray(64 * 97)),
                longArrayOf(1, 64, 97),
            ).use { tokens ->
                OnnxTensor.createTensor(
                    environment,
                    LongBuffer.wrap(longArrayOf(1500)),
                    longArrayOf(1),
                ).use { elo ->
                    session.run(
                        mapOf("tokens" to tokens, "self_elo" to elo, "opponent_elo" to elo)
                    ).use { output ->
                        @Suppress("UNCHECKED_CAST")
                        val logits = output.get("move_logits").get().value as Array<FloatArray>
                        assertEquals(1, logits.size)
                        assertEquals(4352, logits[0].size)
                        assertTrue(logits[0].all { it.isFinite() })
                    }
                }
            }
        }
    }

    @Test
    fun packagedModelUsesRequestedElo() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val model = MaiaEngine.cachedModel(context) {}
        val environment = OrtEnvironment.getEnvironment()
        environment.createSession(model.absolutePath).use { session ->
            fun logitsAt(eloValue: Long): FloatArray {
                OnnxTensor.createTensor(
                    environment,
                    FloatBuffer.wrap(FloatArray(64 * 97)),
                    longArrayOf(1, 64, 97),
                ).use { tokens ->
                    OnnxTensor.createTensor(
                        environment,
                        LongBuffer.wrap(longArrayOf(eloValue)),
                        longArrayOf(1),
                    ).use { elo ->
                        session.run(
                            mapOf("tokens" to tokens, "self_elo" to elo, "opponent_elo" to elo)
                        ).use { output ->
                            @Suppress("UNCHECKED_CAST")
                            return (output.get("move_logits").get().value as Array<FloatArray>)[0].copyOf()
                        }
                    }
                }
            }
            val at500 = logitsAt(500)
            val at1500 = logitsAt(1500)
            val maximumDifference = at500.indices.maxOf { index ->
                kotlin.math.abs(at500[index] - at1500[index])
            }
            assertTrue(maximumDifference > 0.01f)
        }
    }
}
