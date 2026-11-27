package com.fretpulse.app.domain

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin

class FretPulseDomainTest {
    @Test
    fun pitchDetectorTracksStandardGuitarStrings() {
        val std = TuningPreset.ALL.first()
        val sr = 44100.0
        for (spec in std.strings) {
            val hz = spec.frequency()
            val signal = FloatArray(4096) { i ->
                val t = i / sr
                (0.55 * sin(2.0 * PI * hz * t) + 0.18 * sin(4.0 * PI * hz * t)).toFloat()
            }
            val reading = PitchAndSynth.detectPitch(signal, sr)
            assertNotNull("Expected reading for ${spec.fullLabel}", reading)
            val err = abs(MusicMath.centsDiff(reading!!.frequency, hz))
            assertTrue("Expected < 2 cents error, got $err", err < 2.0)

            val matched = PitchAndSynth.matchString(reading.frequency, std)
            assertEquals(spec.index, matched?.spec?.index)
        }
    }

    @Test
    fun chordFinderAndKarplusStrongWorkCorrectly() {
        val detected = ChordLibrary.identifyChords(intArrayOf(-1, 3, 2, 0, 1, 0))
        assertTrue(detected.isNotEmpty())
        assertEquals("C", detected.first())

        val pluck = PitchAndSynth.guitarPluckPcm16(110.0, 0.4)
        assertTrue(pluck.any { abs(it.toInt()) > 1500 })
    }
}
