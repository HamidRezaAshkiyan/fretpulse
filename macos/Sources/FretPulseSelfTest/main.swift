import Foundation
import FretPulseCore

@main
struct FretPulseSelfTest {
    static func main() {
        print("==> Running FretPulseCore Self-Test Suite...")

        // 1. Pitch Detection Verification (Standard Guitar Strings E2..E4)
        let sr = 44100.0
        let standard = TuningPreset.all[0]
        for spec in standard.strings {
            let expectedHz = spec.frequency(a4Hz: 440.0)
            let count = 4096
            var signal = [Float](repeating: 0, count: count)
            for i in 0..<count {
                let t = Double(i) / sr
                signal[i] = Float(0.55 * sin(2 * .pi * expectedHz * t) + 0.18 * sin(4 * .pi * expectedHz * t))
            }
            guard let reading = PitchDetector.detect(samples: signal, sampleRate: sr) else {
                fatalError("PitchDetector failed to detect string \(spec.fullLabel) (\(expectedHz) Hz)")
            }
            let errCents = abs(MusicMath.centsDifference(frequency: reading.frequency, targetFrequency: expectedHz))
            assert(errCents < 1.8, "Expected < 1.8 cents error for \(spec.fullLabel), got \(errCents)")

            guard let match = PitchDetector.matchString(frequency: reading.frequency, tuning: standard) else {
                fatalError("matchString returned nil")
            }
            assert(match.string.index == spec.index, "Auto string detector picked wrong string: \(match.string.fullLabel) vs \(spec.fullLabel)")
            assert(match.isInTune, "Expected \(spec.fullLabel) to be marked In Tune")
        }
        print("  ✓ YIN PitchDetector & Auto String Matcher verified across all 6 strings (< 1.8¢ error)")

        // 2. Reverse Chord Finder Verification
        let cMajMatches = ChordLibrary.identifyChords(frets: [-1, 3, 2, 0, 1, 0])
        assert(cMajMatches.first?.symbol == "C", "Expected C major top match, got \(String(describing: cMajMatches.first?.symbol))")

        let aMinMatches = ChordLibrary.identifyChords(frets: [-1, 0, 2, 2, 1, 0])
        assert(aMinMatches.first?.symbol == "Am", "Expected Am top match, got \(String(describing: aMinMatches.first?.symbol))")
        print("  ✓ Chord Library (\(NoteName.allCases.count * ChordQuality.allCases.count) chord sets) & Reverse Chord Finder verified")

        // 3. Scale Library & Scale Finder Verification
        let aMinPent = ScaleType.all.first { $0.id == "minor-pentatonic" }!
        let pcs = ScaleLibrary.pitchClasses(root: .a, scale: aMinPent)
        assert(pcs == Set([9, 0, 2, 4, 7]), "Unexpected A Minor Pentatonic pitch classes: \(pcs)")
        let found = ScaleLibrary.findScales(matching: pcs)
        assert(!found.isEmpty && found[0].coveragePercent == 100, "Scale Finder failed on A Minor Pentatonic")
        print("  ✓ Scale Library (\(NoteName.allCases.count * ScaleType.all.count) scale maps) & Scale Finder verified")

        // 4. SynthDSP & Drum/Backing Engine Verification
        let pluck = SynthDSP.guitarPluck(frequency: 110.0, duration: 0.5, sampleRate: sr)
        assert(pluck.count == 22050 && pluck.contains { abs($0) > 0.05 }, "Karplus-Strong pluck silent")
        let drumStep = SynthDSP.drumAndBackingStep(kick: true, snare: true, hiHat: true, perc: false, bassMidi: 45, chordMidis: [57, 60, 64])
        assert(!drumStep.isEmpty && drumStep.contains { abs($0) > 0.1 }, "Drum & Backing step silent")
        print("  ✓ Karplus-Strong Guitar Synth, Metronome Voices & Drum/Backing DSP verified")

        print("==> ALL FRETPULSE SELF-TESTS PASSED!")
    }
}
