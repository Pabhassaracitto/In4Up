package com.in4up.tts.nano

import org.junit.Assert.*
import org.junit.Test

class NanoSynthesizerTest {
    private class FakeGraphs : NanoGraphs {
        var velocities = 0
        var decoded = false
        var closed = false
        val ids = mutableListOf<LongArray>()
        class C : NanoGraphs.Conditioning { override fun close() {} }
        override fun encode(ids: LongArray, speaker: FloatArray, style: FloatArray): NanoGraphs.Conditioning {
            this.ids.add(ids)
            return C()
        }
        override fun logDuration(cond: NanoGraphs.Conditioning) = 0f
        override fun velocity(x: FloatArray, frames: Int, t: Float, cond: NanoGraphs.Conditioning): FloatArray {
            velocities++
            return FloatArray(x.size)
        }
        override fun decode(x: FloatArray, frames: Int): FloatArray {
            decoded = true
            return FloatArray(24_000) { 0.2f }
        }
        override fun close() { closed = true }
    }
    private fun config() = NanoConfig(mapOf("a" to 7L, "b" to 8L), 1, 2, 24000.0 / 256 / 6,
        emptyMap(), FloatArray(192), FloatArray(50 * 256))
    private fun voice() = NanoVoice("Adam", FloatArray(192), FloatArray(50 * 256))

    @Test fun highRuns16StepsAndKeeps24khz() {
        val graphs = FakeGraphs()
        NanoSynthesizer(config(), graphs).use { synth ->
            assertArrayEquals(longArrayOf(1, 7, 8, 2), synth.encodePhonemes("a?b"))
            val samples = synth.synthesize("ab", voice(), noise = { it.fill(0f) })!!
            assertTrue(samples.isNotEmpty())
            assertEquals(32, graphs.velocities)
            assertEquals(24000, NanoSynthesizer.SAMPLE_RATE)
            assertTrue(graphs.decoded)
        }
        assertTrue(graphs.closed)
    }

    @Test fun cancellationDoesNotDecode() {
        val graphs = FakeGraphs()
        NanoSynthesizer(config(), graphs).use { synth ->
            assertNull(synth.synthesize("ab", voice(), cancelled = { true }))
            assertFalse(graphs.decoded)
            assertEquals(0, graphs.velocities)
        }
    }

    @Test fun fastRuns8Steps() {
        val graphs = FakeGraphs()
        NanoSynthesizer(config(), graphs).use { synth ->
            assertNotNull(synth.synthesize("ab", voice(), quality = NanoSynthesizer.Quality.FAST))
            assertEquals(16, graphs.velocities)
        }
    }
}
