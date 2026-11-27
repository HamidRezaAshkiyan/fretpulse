import Foundation

public struct PitchReading: Sendable, Equatable {
    public let frequency: Double
    public let confidence: Double
    public let rmsLevel: Double
    public let nearestMidi: Int
    public let nearestNote: NoteName
    public let octave: Int
    public let chromaticCents: Double

    public init(
        frequency: Double,
        confidence: Double,
        rmsLevel: Double,
        nearestMidi: Int,
        nearestNote: NoteName,
        octave: Int,
        chromaticCents: Double
    ) {
        self.frequency = frequency
        self.confidence = confidence
        self.rmsLevel = rmsLevel
        self.nearestMidi = nearestMidi
        self.nearestNote = nearestNote
        self.octave = octave
        self.chromaticCents = chromaticCents
    }
}

public struct StringMatchResult: Sendable, Equatable {
    public let string: GuitarStringSpec
    public let targetFrequency: Double
    public let centsOffset: Double
    public let isInTune: Bool
    public let instruction: String

    public init(string: GuitarStringSpec, targetFrequency: Double, centsOffset: Double) {
        self.string = string
        self.targetFrequency = targetFrequency
        self.centsOffset = centsOffset
        let absCents = abs(centsOffset)
        self.isInTune = absCents <= 3.5
        if absCents <= 3.5 {
            self.instruction = "In Tune ✓"
        } else if centsOffset < 0 {
            self.instruction = "Tune Up ▲"
        } else {
            self.instruction = "Tune Down ▼"
        }
    }
}

public enum PitchDetector {
    /// YIN Cumulative Mean Normalized Difference Function (CMNDF) + Parabolic Interpolation
    /// Accurately tracks guitar & bass fundamentals from 35 Hz to 1100 Hz.
    public static func detect(
        samples: [Float],
        sampleRate: Double,
        a4Hz: Double = 440.0,
        noiseFloorRms: Double = 0.006
    ) -> PitchReading? {
        let n = samples.count
        guard n >= 1024, sampleRate > 8000 else { return nil }

        // Compute RMS energy for signal gate
        var sumSq: Double = 0
        for s in samples {
            let d = Double(s)
            sumSq += d * d
        }
        let rms = sqrt(sumSq / Double(n))
        guard rms >= noiseFloorRms else { return nil }

        let minFreq = 35.0
        let maxFreq = 1100.0
        let minTau = max(2, Int(sampleRate / maxFreq))
        let maxTau = min(n / 2 - 1, Int(sampleRate / minFreq))
        guard maxTau > minTau + 4 else { return nil }

        let windowSize = min(n / 2, 2048)
        var diff = [Double](repeating: 0.0, count: maxTau + 1)

        for tau in 1...maxTau {
            var acc: Double = 0
            for i in 0..<windowSize {
                let delta = Double(samples[i]) - Double(samples[i + tau])
                acc += delta * delta
            }
            diff[tau] = acc
        }

        // Cumulative Mean Normalized Difference Function
        var cmndf = [Double](repeating: 1.0, count: maxTau + 1)
        var runningSum: Double = 0
        for tau in 1...maxTau {
            runningSum += diff[tau]
            if runningSum > 0 {
                cmndf[tau] = diff[tau] * Double(tau) / runningSum
            } else {
                cmndf[tau] = 1.0
            }
        }

        let threshold = 0.14
        var chosenTau = -1
        var tau = minTau
        while tau < maxTau {
            if cmndf[tau] < threshold {
                while tau + 1 < maxTau && cmndf[tau + 1] < cmndf[tau] {
                    tau += 1
                }
                chosenTau = tau
                break
            }
            tau += 1
        }

        if chosenTau < 0 {
            var bestVal = 1.0
            for t in minTau..<maxTau where cmndf[t] < bestVal {
                bestVal = cmndf[t]
                chosenTau = t
            }
            if bestVal > 0.35 || chosenTau < 0 {
                return nil
            }
        }

        // Parabolic interpolation around chosenTau for sub-sample precision
        let t0 = max(1, chosenTau - 1)
        let t1 = chosenTau
        let t2 = min(maxTau, chosenTau + 1)
        let s0 = cmndf[t0]
        let s1 = cmndf[t1]
        let s2 = cmndf[t2]
        let denom = 2.0 * (2.0 * s1 - s2 - s0)
        let refinedTau: Double
        if abs(denom) > 1e-9 {
            let shift = (s2 - s0) / denom
            refinedTau = Double(t1) + max(-0.99, min(0.99, shift))
        } else {
            refinedTau = Double(t1)
        }

        let freq = sampleRate / refinedTau
        guard freq >= minFreq, freq <= maxFreq else { return nil }

        let confidence = max(0.0, min(1.0, 1.0 - s1))
        let midiFloat = MusicMath.midiFloat(forFrequency: freq, a4Hz: a4Hz)
        let nearestMidi = Int(midiFloat.rounded())
        let targetChromaticFreq = MusicMath.frequency(forMidi: Double(nearestMidi), a4Hz: a4Hz)
        let cents = MusicMath.centsDifference(frequency: freq, targetFrequency: targetChromaticFreq)

        return PitchReading(
            frequency: freq,
            confidence: confidence,
            rmsLevel: min(1.0, rms * 6.0),
            nearestMidi: nearestMidi,
            nearestNote: NoteName.from(midi: nearestMidi),
            octave: MusicMath.octave(forMidi: nearestMidi),
            chromaticCents: max(-50.0, min(50.0, cents))
        )
    }

    /// Automatically chooses which string of the active tuning the player is plucking,
    /// or measures against a manually locked string.
    public static func matchString(
        frequency: Double,
        tuning: TuningPreset,
        lockedStringIndex: Int? = nil,
        a4Hz: Double = 440.0
    ) -> StringMatchResult? {
        guard !tuning.strings.isEmpty, frequency > 20 else { return nil }

        if let idx = lockedStringIndex, tuning.strings.indices.contains(idx) {
            let spec = tuning.strings[idx]
            let target = spec.frequency(a4Hz: a4Hz)
            let cents = MusicMath.centsDifference(frequency: frequency, targetFrequency: target)
            return StringMatchResult(string: spec, targetFrequency: target, centsOffset: max(-99, min(99, cents)))
        }

        var bestString = tuning.strings[0]
        var bestAbsCents = Double.greatestFiniteMagnitude
        var bestSignedCents = 0.0
        var bestTarget = bestString.frequency(a4Hz: a4Hz)

        for spec in tuning.strings {
            let target = spec.frequency(a4Hz: a4Hz)
            let cents = MusicMath.centsDifference(frequency: frequency, targetFrequency: target)
            if abs(cents) < bestAbsCents {
                bestAbsCents = abs(cents)
                bestSignedCents = cents
                bestString = spec
                bestTarget = target
            }
        }

        return StringMatchResult(
            string: bestString,
            targetFrequency: bestTarget,
            centsOffset: max(-99, min(99, bestSignedCents))
        )
    }
}
