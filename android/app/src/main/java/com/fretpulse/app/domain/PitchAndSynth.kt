package com.fretpulse.app.domain

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tanh

data class PitchReading(
    val frequency: Double,
    val confidence: Double,
    val rms: Double,
    val nearestMidi: Int,
    val note: NoteName,
    val octave: Int,
    val chromaticCents: Double
)

data class StringMatch(
    val spec: GuitarStringSpec,
    val targetHz: Double,
    val cents: Double
) {
    val isInTune: Boolean get() = abs(cents) <= 3.5
    val instruction: String
        get() = when {
            isInTune -> "In Tune ✓"
            cents < 0 -> "Tune Up ▲"
            else -> "Tune Down ▼"
        }
}

object PitchAndSynth {
    fun detectPitch(samples: FloatArray, sampleRate: Double, a4Hz: Double = 440.0): PitchReading? {
        val n = samples.size
        if (n < 1024 || sampleRate < 8000.0) return null

        var sumSq = 0.0
        for (s in samples) sumSq += s * s
        val rms = sqrt(sumSq / n)
        if (rms < 0.006) return null

        val minFreq = 35.0
        val maxFreq = 1100.0
        val minTau = (sampleRate / maxFreq).toInt().coerceAtLeast(2)
        val maxTau = (sampleRate / minFreq).toInt().coerceAtMost(n / 2 - 1)
        if (maxTau <= minTau + 4) return null

        val win = (n / 2).coerceAtMost(2048)
        val cmndf = DoubleArray(maxTau + 1) { 1.0 }
        var runningSum = 0.0

        for (tau in 1..maxTau) {
            var acc = 0.0
            for (i in 0 until win) {
                val d = (samples[i] - samples[i + tau]).toDouble()
                acc += d * d
            }
            runningSum += acc
            cmndf[tau] = if (runningSum > 0.0) acc * tau / runningSum else 1.0
        }

        var chosenTau = -1
        var tau = minTau
        while (tau < maxTau) {
            if (cmndf[tau] < 0.14) {
                while (tau + 1 < maxTau && cmndf[tau + 1] < cmndf[tau]) tau++
                chosenTau = tau
                break
            }
            tau++
        }
        if (chosenTau < 0) {
            var best = 1.0
            for (t in minTau until maxTau) {
                if (cmndf[t] < best) {
                    best = cmndf[t]
                    chosenTau = t
                }
            }
            if (best > 0.35 || chosenTau < 0) return null
        }

        val t0 = (chosenTau - 1).coerceAtLeast(1)
        val t2 = (chosenTau + 1).coerceAtMost(maxTau)
        val s0 = cmndf[t0]
        val s1 = cmndf[chosenTau]
        val s2 = cmndf[t2]
        val denom = 2.0 * (2.0 * s1 - s2 - s0)
        val refinedTau = if (abs(denom) > 1e-9) {
            chosenTau + ((s2 - s0) / denom).coerceIn(-0.99, 0.99)
        } else {
            chosenTau.toDouble()
        }

        val freq = sampleRate / refinedTau
        if (freq !in minFreq..maxFreq) return null

        val midi = MusicMath.midiFloatForFreq(freq, a4Hz).roundToInt()
        val target = MusicMath.frequencyForMidi(midi.toDouble(), a4Hz)
        val cents = MusicMath.centsDiff(freq, target).coerceIn(-50.0, 50.0)

        return PitchReading(
            frequency = freq,
            confidence = (1.0 - s1).coerceIn(0.0, 1.0),
            rms = (rms * 6.0).coerceAtMost(1.0),
            nearestMidi = midi,
            note = NoteName.fromMidi(midi),
            octave = MusicMath.octave(midi),
            chromaticCents = cents
        )
    }

    fun matchString(freq: Double, tuning: TuningPreset, a4Hz: Double = 440.0): StringMatch? {
        if (tuning.strings.isEmpty() || freq <= 20.0) return null
        var best = tuning.strings.first()
        var bestAbs = Double.MAX_VALUE
        var bestSigned = 0.0
        var bestTarget = best.frequency(a4Hz)

        for (spec in tuning.strings) {
            val t = spec.frequency(a4Hz)
            val c = MusicMath.centsDiff(freq, t)
            if (abs(c) < bestAbs) {
                bestAbs = abs(c)
                bestSigned = c
                best = spec
                bestTarget = t
            }
        }
        return StringMatch(best, bestTarget, bestSigned.coerceIn(-99.0, 99.0))
    }

    fun guitarPluckPcm16(frequency: Double, durationSec: Double = 1.9, sampleRate: Int = 44100): ShortArray {
        val total = (durationSec * sampleRate).toInt().coerceAtLeast(1)
        val delayLen = (sampleRate / frequency.coerceAtLeast(27.5)).roundToInt().coerceAtLeast(4)
        val ring = DoubleArray(delayLen)
        var rng = (frequency * 1000.0).toLong() xor 0x6A09E667F3BCC909L

        for (i in 0 until delayLen) {
            rng = rng * 6364136223846793005L + 1442695040888963407L
            val noise = rng.toDouble() / Long.MAX_VALUE.toDouble()
            val ph = i.toDouble() / delayLen
            ring[i] = noise * 0.45 + (sin(2.0 * PI * ph) * 0.65 + sin(4.0 * PI * ph) * 0.22) * 0.55
        }

        val out = ShortArray(total)
        var idx = 0
        var prev = ring[0]
        val fadeStart = (total * 0.82).toInt()

        for (n in 0 until total) {
            val cur = ring[idx]
            val next = (idx + 1) % delayLen
            ring[idx] = 0.5 * (cur + ring[next]) * 0.9962
            idx = next

            val body = 0.72 * cur + 0.28 * prev
            prev = cur
            val env = when {
                n < 48 -> n / 48.0
                n > fadeStart -> (1.0 - (n - fadeStart).toDouble() / (total - fadeStart)).coerceAtLeast(0.0)
                else -> 1.0
            }
            val sample = (body * env * 0.55).coerceIn(-0.95, 0.95)
            out[n] = (sample * 32767.0).toInt().toShort()
        }
        return out
    }

    fun chordStrumPcm16(midis: IntArray, spreadMs: Double = 28.0, sampleRate: Int = 44100, a4Hz: Double = 440.0): ShortArray {
        if (midis.isEmpty()) return ShortArray(0)
        val spread = ((spreadMs / 1000.0) * sampleRate).toInt()
        val durSamples = (1.8 * sampleRate).toInt()
        val total = durSamples + spread * midis.size
        val mix = FloatArray(total)
        val gain = (0.75 / sqrt(midis.size.toDouble())).toFloat()

        for ((i, m) in midis.withIndex()) {
            val pluck = guitarPluckPcm16(MusicMath.frequencyForMidi(m.toDouble(), a4Hz), 1.8, sampleRate)
            val start = i * spread
            val len = minOf(pluck.size, total - start)
            for (s in 0 until len) {
                mix[start + s] += (pluck[s] / 32768.0f) * gain
            }
        }
        return ShortArray(total) { idx ->
            (mix[idx].coerceIn(-0.96f, 0.96f) * 32767.0f).toInt().toShort()
        }
    }

    fun metronomeClickPcm16(accent: Boolean, sampleRate: Int = 44100): ShortArray {
        val count = (0.06 * sampleRate).toInt()
        val f = if (accent) 1180.0 else 860.0
        val gain = if (accent) 0.85 else 0.55
        return ShortArray(count) { i ->
            val t = i.toDouble() / sampleRate
            val v = (sin(2.0 * PI * f * t) + 0.35 * sin(2.0 * PI * f * 2.4 * t)) * exp(-t * 58.0) * gain
            (v.coerceIn(-0.95, 0.95) * 32767.0).toInt().toShort()
        }
    }

    fun drumAndBassStepPcm16(kick: Boolean, snare: Boolean, hiHat: Boolean, bassMidi: Int?, chordMidis: IntArray?, sampleRate: Int = 44100): ShortArray {
        val count = (0.30 * sampleRate).toInt()
        var rng = 0x13579BDF2468ACE0L
        return ShortArray(count) { i ->
            val t = i.toDouble() / sampleRate
            rng = rng * 6364136223846793005L + 1L
            val white = rng.toDouble() / Long.MAX_VALUE.toDouble()
            var mix = 0.0
            if (kick) {
                val f = 52.0 + 115.0 * exp(-t * 38.0)
                mix += sin(2.0 * PI * f * t) * exp(-t * 12.5) * 0.78
            }
            if (snare) {
                mix += sin(2.0 * PI * 195.0 * t) * exp(-t * 24.0) * 0.4 + white * exp(-t * 21.0) * 0.55
            }
            if (hiHat) {
                mix += (sin(2.0 * PI * 4200.0 * t) + white * 1.3) * 0.20 * exp(-t * 58.0)
            }
            if (bassMidi != null) {
                val bf = MusicMath.frequencyForMidi(bassMidi.toDouble())
                mix += (sin(2.0 * PI * bf * t) + 0.35 * sin(4.0 * PI * bf * t)) * exp(-t * 5.8) * 0.34
            }
            if (chordMidis != null && chordMidis.isNotEmpty()) {
                var pad = 0.0
                for (cm in chordMidis) pad += sin(2.0 * PI * MusicMath.frequencyForMidi(cm.toDouble()) * t)
                mix += (pad / chordMidis.size) * exp(-t * 4.5) * 0.30
            }
            (tanh(mix * 0.85).coerceIn(-0.96, 0.96) * 32767.0).toInt().toShort()
        }
    }
}
