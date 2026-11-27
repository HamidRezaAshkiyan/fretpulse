import Foundation

public enum SynthDSP {
    /// Physical-modeling Karplus-Strong guitar string synthesizer with warm body resonance.
    public static func guitarPluck(
        frequency: Double,
        duration: Double = 2.1,
        sampleRate: Double = 44100.0,
        damping: Double = 0.9962
    ) -> [Float] {
        let totalSamples = max(1, Int(duration * sampleRate))
        let delayLen = max(4, Int((sampleRate / max(frequency, 27.5)).rounded()))
        var ring = [Double](repeating: 0.0, count: delayLen)

        // Deterministic rich pick burst (warm fundamental + crisp pick transient)
        var rng: UInt64 = UInt64(frequency * 1000) ^ 0x9E3779B97F4A7C15
        for i in 0..<delayLen {
            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            let noise = Double(Int64(bitPattern: rng)) / Double(Int64.max)
            let phase = Double(i) / Double(delayLen)
            let fundamental = sin(2.0 * .pi * phase) * 0.65 + sin(4.0 * .pi * phase) * 0.22
            ring[i] = noise * 0.45 + fundamental * 0.55
        }

        var output = [Float](repeating: 0, count: totalSamples)
        var idx = 0
        var prev = ring[0]
        let fadeStart = Int(Double(totalSamples) * 0.82)

        for n in 0..<totalSamples {
            let cur = ring[idx]
            let nextIdx = (idx + 1) % delayLen
            let filtered = 0.5 * (cur + ring[nextIdx]) * damping
            ring[idx] = filtered
            idx = nextIdx

            // Subtle warm body low-shelf blend
            let body = 0.72 * cur + 0.28 * prev
            prev = cur

            var env = 1.0
            if n < 48 {
                env = Double(n) / 48.0
            } else if n > fadeStart {
                env = max(0.0, 1.0 - Double(n - fadeStart) / Double(totalSamples - fadeStart))
            }
            output[n] = Float(max(-0.95, min(0.95, body * env * 0.55)))
        }
        return output
    }

    /// Synthesizes an arpeggiated multi-string guitar strum.
    public static func chordStrum(
        midiNotes: [Int],
        upstroke: Bool = false,
        spreadMs: Double = 28.0,
        duration: Double = 2.3,
        sampleRate: Double = 44100.0,
        a4Hz: Double = 440.0
    ) -> [Float] {
        let ordered = upstroke ? Array(midiNotes.reversed()) : midiNotes
        guard !ordered.isEmpty else { return [] }

        let spreadSamples = Int((spreadMs / 1000.0) * sampleRate)
        let totalSamples = Int(duration * sampleRate) + spreadSamples * ordered.count
        var mix = [Float](repeating: 0, count: totalSamples)
        let perStringGain = Float(0.75 / sqrt(Double(ordered.count)))

        for (i, midi) in ordered.enumerated() {
            let freq = MusicMath.frequency(forMidi: Double(midi), a4Hz: a4Hz)
            let pluck = guitarPluck(frequency: freq, duration: duration, sampleRate: sampleRate)
            let start = i * spreadSamples
            let limit = min(pluck.count, totalSamples - start)
            for s in 0..<limit {
                mix[start + s] += pluck[s] * perStringGain
            }
        }
        for i in 0..<mix.count {
            mix[i] = max(-0.96, min(0.96, mix[i]))
        }
        return mix
    }

    /// Synthesizes crisp metronome ticks across 5 selectable studio voices.
    public static func metronomeClick(
        voice: ClickVoice,
        accent: BeatAccent,
        sampleRate: Double = 44100.0
    ) -> [Float] {
        guard accent != .mute else { return [] }
        let dur = 0.065
        let count = Int(dur * sampleRate)
        var out = [Float](repeating: 0, count: count)

        let gain: Double = switch accent {
        case .accent: 0.85
        case .normal: 0.56
        case .ghost: 0.28
        case .mute: 0.0
        }

        let isAccent = accent == .accent
        var rng: UInt64 = 0x123456789ABCDEF

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let sample: Double
            switch voice {
            case .woodblock:
                let f = isAccent ? 1180.0 : 860.0
                sample = (sin(2 * .pi * f * t) + 0.35 * sin(2 * .pi * f * 2.42 * t)) * exp(-t * 58.0)
            case .studioClick:
                rng = rng &* 6364136223846793005 &+ 1
                let n = Double(Int64(bitPattern: rng)) / Double(Int64.max)
                let f = isAccent ? 1950.0 : 1380.0
                sample = (0.75 * sin(2 * .pi * f * t) + 0.25 * n * exp(-t * 180.0)) * exp(-t * 78.0)
            case .digitalBeep:
                let f = isAccent ? 1760.0 : 880.0
                sample = sin(2 * .pi * f * t) * exp(-t * 42.0)
            case .rimshot:
                rng = rng &* 6364136223846793005 &+ 1
                let n = Double(Int64(bitPattern: rng)) / Double(Int64.max)
                let f = isAccent ? 560.0 : 420.0
                sample = (0.6 * sin(2 * .pi * f * t) + 0.55 * n * exp(-t * 95.0)) * exp(-t * 52.0)
            case .cowbell:
                let f1 = isAccent ? 800.0 : 540.0
                let f2 = f1 * 1.48
                sample = 0.55 * (sin(2 * .pi * f1 * t) + sin(2 * .pi * f2 * t)) * exp(-t * 36.0)
            }
            out[i] = Float(max(-0.95, min(0.95, sample * gain)))
        }
        return out
    }

    /// Synthesizes one 16th-note step of drums + optional bass & chord comping for Rhythm & Jam mode.
    public static func drumAndBackingStep(
        kick: Bool,
        snare: Bool,
        hiHat: Bool,
        perc: Bool,
        bassMidi: Int?,
        chordMidis: [Int]?,
        sampleRate: Double = 44100.0
    ) -> [Float] {
        let dur = 0.34
        let count = Int(dur * sampleRate)
        var out = [Float](repeating: 0, count: count)
        var rng: UInt64 = 0xCAFEBABE13572468

        for i in 0..<count {
            let t = Double(i) / sampleRate
            var mix = 0.0

            rng = rng &* 6364136223846793005 &+ 1442695040888963407
            let white = Double(Int64(bitPattern: rng)) / Double(Int64.max)

            if kick {
                let fSweep = 52.0 + 115.0 * exp(-t * 38.0)
                let punch = sin(2 * .pi * fSweep * t) * exp(-t * 12.5)
                let click = white * 0.25 * exp(-t * 140.0)
                mix += (punch * 0.78 + click)
            }
            if snare {
                let body = sin(2 * .pi * (185.0 + 60.0 * exp(-t * 45.0)) * t) * exp(-t * 24.0)
                let wires = white * exp(-t * 21.0) * 0.55
                mix += body * 0.42 + wires
            }
            if hiHat {
                let metal = (sin(2 * .pi * 4120 * t) + sin(2 * .pi * 5890 * t) + white * 1.4) * 0.22
                mix += metal * exp(-t * 58.0)
            }
            if perc {
                let ride = (sin(2 * .pi * 920 * t) + 0.6 * sin(2 * .pi * 2780 * t) + 0.25 * white) * exp(-t * 18.0)
                mix += ride * 0.26
            }
            if let bMidi = bassMidi {
                let bf = MusicMath.frequency(forMidi: Double(bMidi))
                let bassSig = (sin(2 * .pi * bf * t) + 0.4 * sin(4 * .pi * bf * t) + 0.15 * sin(6 * .pi * bf * t)) * exp(-t * 5.8)
                mix += bassSig * 0.34
            }
            if let cMidis = chordMidis, !cMidis.isEmpty {
                var pad = 0.0
                for m in cMidis {
                    let cf = MusicMath.frequency(forMidi: Double(m))
                    pad += sin(2 * .pi * cf * t) + 0.25 * sin(4 * .pi * cf * t)
                }
                let env = min(1.0, t / 0.012) * exp(-t * 4.5)
                mix += (pad / Double(cMidis.count)) * env * 0.32
            }

            out[i] = Float(max(-0.96, min(0.96, tanh(mix * 0.85))))
        }
        return out
    }
}
