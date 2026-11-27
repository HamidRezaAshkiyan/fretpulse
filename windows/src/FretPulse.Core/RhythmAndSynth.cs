namespace FretPulse.Core;

public enum BeatAccent { Mute = 0, Ghost = 1, Normal = 2, Accent = 3 }
public enum ClickVoice { Woodblock, StudioClick, DigitalBeep, Rimshot, Cowbell }

public sealed class DrumPattern
{
    public required string Id { get; init; }
    public required string Name { get; init; }
    public required string Genre { get; init; }
    public required int RecommendedBpm { get; init; }
    public required double SwingAmount { get; init; }
    public required bool[] Kick { get; init; }
    public required bool[] Snare { get; init; }
    public required bool[] HiHat { get; init; }
    public required bool[] Perc { get; init; }
    public required string[] StrumGuide { get; init; }

    public static IReadOnlyList<DrumPattern> Presets { get; } =
    [
        Create("rock-backbeat", "Classic Rock Backbeat", "Rock", 112, 0.0,
            "X... ..X. X.X. ....", ".... X... .... X...", "X.X. X.X. X.X. X.X.", "X... .... .... ....",
            ["↓", "·", "↓", "↑", "·", "↑", "↓", "↑"]),
        Create("blues-shuffle", "Texas Blues Shuffle", "Blues", 96, 0.32,
            "X... .... X..X ....", ".... X..X .... X...", "X.X. X.X. X.X. X.X.", ".... .... .... ..X.",
            ["↓", "↑", "↓", "↑", "↓", "↑", "↓", "↑"]),
        Create("funk-pocket", "Tight Funk Pocket", "Funk", 102, 0.08,
            "X..X .... ..X. .X..", ".... X..X .X.. X..X", "XXXX XXXX XXXX XXXX", ".... .... X... ....",
            ["↓", "↑", "✕", "↑", "↓", "✕", "↓", "↑"]),
        Create("pop-acoustic", "Unplugged Pop Groove", "Acoustic", 106, 0.0,
            "X... .... ..X. ....", ".... X... .... X..X", "X.XX X.XX X.XX X.XX", ".... ..X. .... ....",
            ["↓", "·", "↓", "↑", "↑", "↓", "·", "↑"]),
        Create("jazz-swing", "Midnight Jazz Ride", "Jazz", 124, 0.34,
            "X... .... .... ..X.", ".... .... .X.. ....", ".... X... .... X...", "X... X.X. X... X.X.",
            ["↓", "·", "✕", "↑", "·", "↑", "✕", "·"]),
        Create("metal-drive", "Metal Double-Kick", "Metal", 138, 0.0,
            "XXXX ..XX XXXX ..XX", ".... X... .... X...", "X.X. X.X. X.X. X.X.", "X... .... X... ....",
            ["↓", "↓", "↓", "↓", "↓", "↓", "↓", "↓"])
    ];

    private static DrumPattern Create(string id, string name, string genre, int bpm, double swing, string k, string s, string h, string p, string[] strum) => new()
    {
        Id = id, Name = name, Genre = genre, RecommendedBpm = bpm, SwingAmount = swing,
        Kick = Parse(k), Snare = Parse(s), HiHat = Parse(h), Perc = Parse(p), StrumGuide = strum
    };

    private static bool[] Parse(string s) => [.. s.Where(c => c != ' ').Select(c => c == 'X')];
}

public sealed record BackingChordStep(int SemitoneOffset, ChordQuality Quality, string Roman);

public sealed record BackingTrackPreset(string Id, string Name, string DefaultPatternId, IReadOnlyList<BackingChordStep> Bars)
{
    public IReadOnlyList<(int BarIndex, NoteName Root, ChordQuality Quality, string Roman, string Symbol)> Resolve(NoteName key) =>
        [.. Bars.Select((b, idx) =>
        {
            var r = MusicMath.FromMidi((int)key + b.SemitoneOffset);
            return (idx, r, b.Quality, b.Roman, ChordLibrary.Symbol(r, b.Quality));
        })];

    public static IReadOnlyList<BackingTrackPreset> All { get; } =
    [
        new("blues-12bar", "12-Bar Blues Jam", "blues-shuffle",
        [
            new(0, ChordQuality.Dom7, "I7"), new(5, ChordQuality.Dom7, "IV7"), new(0, ChordQuality.Dom7, "I7"), new(0, ChordQuality.Dom7, "I7"),
            new(5, ChordQuality.Dom7, "IV7"), new(5, ChordQuality.Dom7, "IV7"), new(0, ChordQuality.Dom7, "I7"), new(0, ChordQuality.Dom7, "I7"),
            new(7, ChordQuality.Dom7, "V7"), new(5, ChordQuality.Dom7, "IV7"), new(0, ChordQuality.Dom7, "I7"), new(7, ChordQuality.Dom7, "V7")
        ]),
        new("pop-anthem", "Stadium Anthem (I–V–vi–IV)", "rock-backbeat",
        [
            new(0, ChordQuality.Major, "I"), new(7, ChordQuality.Major, "V"), new(9, ChordQuality.Minor, "vi"), new(5, ChordQuality.Major, "IV")
        ]),
        new("neosoul", "Midnight Neo-Soul (im7–IV7–bVIImaj7–V7)", "funk-pocket",
        [
            new(0, ChordQuality.Min7, "im7"), new(5, ChordQuality.Dom7, "IV7"), new(10, ChordQuality.Maj7, "bVIImaj7"), new(7, ChordQuality.Dom7, "V7")
        ]),
        new("andalusian", "Spanish Andalusian (im–bVII–bVI–V7)", "pop-acoustic",
        [
            new(0, ChordQuality.Minor, "im"), new(10, ChordQuality.Major, "bVII"), new(8, ChordQuality.Major, "bVI"), new(7, ChordQuality.Dom7, "V7")
        ])
    ];
}

public static class SynthDsp
{
    public static float[] GuitarPluck(double frequency, double duration = 2.0, int sampleRate = 44100, double damping = 0.9962)
    {
        int total = Math.Max(1, (int)(duration * sampleRate));
        int delayLen = Math.Max(4, (int)Math.Round(sampleRate / Math.Max(frequency, 27.5)));
        var ring = new double[delayLen];
        ulong rng = (ulong)(frequency * 1000.0) ^ 0x9E3779B97F4A7C15UL;

        for (int i = 0; i < delayLen; i++)
        {
            rng = rng * 6364136223846793005UL + 1442695040888963407UL;
            double noise = (long)rng / (double)long.MaxValue;
            double phase = (double)i / delayLen;
            double fund = Math.Sin(2.0 * Math.PI * phase) * 0.65 + Math.Sin(4.0 * Math.PI * phase) * 0.22;
            ring[i] = noise * 0.45 + fund * 0.55;
        }

        var output = new float[total];
        int idx = 0;
        double prev = ring[0];
        int fadeStart = (int)(total * 0.82);

        for (int n = 0; n < total; n++)
        {
            double cur = ring[idx];
            int nextIdx = (idx + 1) % delayLen;
            ring[idx] = 0.5 * (cur + ring[nextIdx]) * damping;
            idx = nextIdx;

            double body = 0.72 * cur + 0.28 * prev;
            prev = cur;

            double env = n < 48 ? n / 48.0 : (n > fadeStart ? Math.Max(0.0, 1.0 - (double)(n - fadeStart) / (total - fadeStart)) : 1.0);
            output[n] = (float)Math.Clamp(body * env * 0.55, -0.95, 0.95);
        }
        return output;
    }

    public static float[] ChordStrum(ReadOnlySpan<int> midis, bool upstroke = false, double spreadMs = 28.0, int sampleRate = 44100, double a4Hz = 440.0)
    {
        if (midis.Length == 0) return [];
        var ordered = midis.ToArray();
        if (upstroke) Array.Reverse(ordered);

        int spread = (int)((spreadMs / 1000.0) * sampleRate);
        int total = (int)(2.1 * sampleRate) + spread * ordered.Length;
        var mix = new float[total];
        float gain = (float)(0.75 / Math.Sqrt(ordered.Length));

        for (int i = 0; i < ordered.Length; i++)
        {
            var pluck = GuitarPluck(MusicMath.FrequencyForMidi(ordered[i], a4Hz), 2.1, sampleRate);
            int start = i * spread;
            int len = Math.Min(pluck.Length, total - start);
            for (int s = 0; s < len; s++) mix[start + s] += pluck[s] * gain;
        }
        for (int i = 0; i < mix.Length; i++) mix[i] = Math.Clamp(mix[i], -0.96f, 0.96f);
        return mix;
    }

    public static float[] MetronomeClick(ClickVoice voice, BeatAccent accent, int sampleRate = 44100)
    {
        if (accent == BeatAccent.Mute) return [];
        int count = (int)(0.065 * sampleRate);
        var output = new float[count];
        double gain = accent switch { BeatAccent.Accent => 0.85, BeatAccent.Normal => 0.55, _ => 0.28 };
        bool hi = accent == BeatAccent.Accent;
        ulong rng = 0x123456789ABCDEFUL;

        for (int i = 0; i < count; i++)
        {
            double t = (double)i / sampleRate;
            rng = rng * 6364136223846793005UL + 1UL;
            double n = (long)rng / (double)long.MaxValue;
            double sig = voice switch
            {
                ClickVoice.Woodblock => (Math.Sin(2 * Math.PI * (hi ? 1180 : 860) * t) + 0.35 * Math.Sin(2 * Math.PI * (hi ? 2850 : 2080) * t)) * Math.Exp(-t * 58),
                ClickVoice.StudioClick => (0.75 * Math.Sin(2 * Math.PI * (hi ? 1950 : 1380) * t) + 0.25 * n * Math.Exp(-t * 180)) * Math.Exp(-t * 78),
                ClickVoice.DigitalBeep => Math.Sin(2 * Math.PI * (hi ? 1760 : 880) * t) * Math.Exp(-t * 42),
                ClickVoice.Rimshot => (0.6 * Math.Sin(2 * Math.PI * (hi ? 560 : 420) * t) + 0.55 * n * Math.Exp(-t * 95)) * Math.Exp(-t * 52),
                _ => 0.55 * (Math.Sin(2 * Math.PI * (hi ? 800 : 540) * t) + Math.Sin(2 * Math.PI * (hi ? 1184 : 800) * t)) * Math.Exp(-t * 36)
            };
            output[i] = (float)Math.Clamp(sig * gain, -0.95, 0.95);
        }
        return output;
    }

    public static float[] DrumAndBackingStep(bool kick, bool snare, bool hiHat, bool perc, int? bassMidi, int[]? chordMidis, int sampleRate = 44100)
    {
        int count = (int)(0.34 * sampleRate);
        var output = new float[count];
        ulong rng = 0xCAFEBABE13572468UL;

        for (int i = 0; i < count; i++)
        {
            double t = (double)i / sampleRate;
            rng = rng * 6364136223846793005UL + 1442695040888963407UL;
            double white = (long)rng / (double)long.MaxValue;
            double mix = 0.0;

            if (kick)
            {
                double f = 52.0 + 115.0 * Math.Exp(-t * 38.0);
                mix += Math.Sin(2 * Math.PI * f * t) * Math.Exp(-t * 12.5) * 0.78 + white * 0.25 * Math.Exp(-t * 140.0);
            }
            if (snare)
            {
                mix += Math.Sin(2 * Math.PI * (185.0 + 60.0 * Math.Exp(-t * 45.0)) * t) * Math.Exp(-t * 24.0) * 0.42 + white * Math.Exp(-t * 21.0) * 0.55;
            }
            if (hiHat)
            {
                mix += (Math.Sin(2 * Math.PI * 4120 * t) + Math.Sin(2 * Math.PI * 5890 * t) + white * 1.4) * 0.22 * Math.Exp(-t * 58.0);
            }
            if (perc)
            {
                mix += (Math.Sin(2 * Math.PI * 920 * t) + 0.6 * Math.Sin(2 * Math.PI * 2780 * t) + 0.25 * white) * Math.Exp(-t * 18.0) * 0.26;
            }
            if (bassMidi is int bMidi)
            {
                double bf = MusicMath.FrequencyForMidi(bMidi);
                mix += (Math.Sin(2 * Math.PI * bf * t) + 0.4 * Math.Sin(4 * Math.PI * bf * t)) * Math.Exp(-t * 5.8) * 0.34;
            }
            if (chordMidis is { Length: > 0 })
            {
                double pad = 0;
                foreach (int cm in chordMidis)
                {
                    double cf = MusicMath.FrequencyForMidi(cm);
                    pad += Math.Sin(2 * Math.PI * cf * t) + 0.25 * Math.Sin(4 * Math.PI * cf * t);
                }
                mix += (pad / chordMidis.Length) * Math.Min(1.0, t / 0.012) * Math.Exp(-t * 4.5) * 0.32;
            }
            output[i] = (float)Math.Clamp(Math.Tanh(mix * 0.85), -0.96, 0.96);
        }
        return output;
    }

    public static short[] ToPcm16(ReadOnlySpan<float> samples)
    {
        var pcm = new short[samples.Length];
        for (int i = 0; i < samples.Length; i++)
            pcm[i] = (short)Math.Clamp(samples[i] * 32767.0f, short.MinValue, short.MaxValue);
        return pcm;
    }
}
