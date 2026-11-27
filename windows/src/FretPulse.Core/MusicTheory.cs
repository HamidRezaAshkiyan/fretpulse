namespace FretPulse.Core;

public enum NoteName
{
    C = 0, CSharp = 1, D = 2, DSharp = 3, E = 4, F = 5,
    FSharp = 6, G = 7, GSharp = 8, A = 9, ASharp = 10, B = 11
}

public static class MusicMath
{
    private static readonly string[] SharpNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"];

    public static string Label(this NoteName note) => SharpNames[(int)note];

    public static NoteName FromMidi(int midi) => (NoteName)(((midi % 12) + 12) % 12);

    public static int Octave(int midi) => (midi / 12) - 1;

    public static string NoteWithOctave(int midi) => $"{FromMidi(midi).Label()}{Octave(midi)}";

    public static double FrequencyForMidi(double midi, double a4Hz = 440.0) =>
        a4Hz * Math.Pow(2.0, (midi - 69.0) / 12.0);

    public static double MidiFloatForFrequency(double freq, double a4Hz = 440.0) =>
        69.0 + 12.0 * Math.Log2(Math.Max(freq, 1.0) / a4Hz);

    public static double CentsDifference(double freq, double targetFreq) =>
        (freq > 0 && targetFreq > 0) ? 1200.0 * Math.Log2(freq / targetFreq) : 0.0;
}

public enum HeadstockStyle { ThreeByThree, SixInLine }
public enum TunerMode { Auto, Manual, ProStrobe }

public sealed record GuitarStringSpec(int Index, int StringNumber, int Midi, double Gauge)
{
    public string NoteLabel => MusicMath.FromMidi(Midi).Label();
    public string FullLabel => MusicMath.NoteWithOctave(Midi);
    public double Frequency(double a4Hz = 440.0) => MusicMath.FrequencyForMidi(Midi, a4Hz);
}

public sealed record TuningPreset(
    string Id,
    string Name,
    string Category,
    string Subtitle,
    HeadstockStyle DefaultHeadstock,
    IReadOnlyList<GuitarStringSpec> Strings)
{
    public static IReadOnlyList<TuningPreset> All { get; } =
    [
        Make("standard", "Standard", "6-String Guitar", "E2 · A2 · D3 · G3 · B3 · E4", HeadstockStyle.ThreeByThree, [40, 45, 50, 55, 59, 64]),
        Make("drop-d", "Drop D", "6-String Guitar", "D2 · A2 · D3 · G3 · B3 · E4", HeadstockStyle.SixInLine, [38, 45, 50, 55, 59, 64]),
        Make("eb", "Half-Step Down (Eb)", "6-String Guitar", "Eb2 · Ab2 · Db3 · Gb3 · Bb3 · Eb4", HeadstockStyle.SixInLine, [39, 44, 49, 54, 58, 63]),
        Make("d-std", "Full-Step Down (D)", "6-String Guitar", "D2 · G2 · C3 · F3 · A3 · D4", HeadstockStyle.ThreeByThree, [38, 43, 48, 53, 57, 62]),
        Make("dadgad", "DADGAD", "Celtic / Fingerstyle", "D2 · A2 · D3 · G3 · A3 · D4", HeadstockStyle.ThreeByThree, [38, 45, 50, 55, 57, 62]),
        Make("open-g", "Open G", "Slide / Blues", "D2 · G2 · D3 · G3 · B3 · D4", HeadstockStyle.ThreeByThree, [38, 43, 50, 55, 59, 62]),
        Make("open-d", "Open D", "Slide / Folk", "D2 · A2 · D3 · F#3 · A3 · D4", HeadstockStyle.ThreeByThree, [38, 45, 50, 54, 57, 62]),
        Make("open-e", "Open E", "Slide / Blues", "E2 · B2 · E3 · G#3 · B3 · E4", HeadstockStyle.SixInLine, [40, 47, 52, 56, 59, 64]),
        Make("bass-4", "Bass Standard", "4-String Bass", "E1 · A1 · D2 · G2", HeadstockStyle.SixInLine, [28, 33, 38, 43]),
        Make("ukulele", "Ukulele Standard", "Soprano / Tenor", "G4 · C4 · E4 · A4", HeadstockStyle.ThreeByThree, [67, 60, 64, 69])
    ];

    private static TuningPreset Make(string id, string name, string cat, string sub, HeadstockStyle hs, int[] midis)
    {
        var list = new List<GuitarStringSpec>(midis.Length);
        for (int i = 0; i < midis.Length; i++)
        {
            double frac = midis.Length > 1 ? (double)i / (midis.Length - 1) : 0.5;
            list.Add(new GuitarStringSpec(i, midis.Length - i, midis[i], 1.0 - frac * 0.62));
        }
        return new TuningPreset(id, name, cat, sub, hs, list);
    }
}

public enum ChordQuality
{
    Major, Minor, Dom7, Maj7, Min7, Sus2, Sus4, Add9, Dim, Aug, Sixth, Min6, Ninth, Power5
}

public sealed record BarreSpan(int Fret, int StartString, int EndString, int Finger);

public sealed record ChordVoicing(
    string Id,
    string PositionTitle,
    int[] Frets,
    int[] Fingers,
    BarreSpan? Barre)
{
    public int BaseFret
    {
        get
        {
            var fretted = Frets.Where(f => f > 0).ToArray();
            if (fretted.Length == 0) return 1;
            return fretted.Max() <= 4 ? 1 : fretted.Min();
        }
    }

    public int[] MidiNotes()
    {
        ReadOnlySpan<int> std = [40, 45, 50, 55, 59, 64];
        var notes = new List<int>(6);
        for (int i = 0; i < 6 && i < Frets.Length; i++)
        {
            if (Frets[i] >= 0) notes.Add(std[i] + Frets[i]);
        }
        return [.. notes];
    }
}

public sealed record DetectedChord(string Symbol, string Subtitle, int Score);

public static class ChordLibrary
{
    public static string Suffix(ChordQuality q) => q switch
    {
        ChordQuality.Major => "",
        ChordQuality.Minor => "m",
        ChordQuality.Dom7 => "7",
        ChordQuality.Maj7 => "maj7",
        ChordQuality.Min7 => "m7",
        ChordQuality.Sus2 => "sus2",
        ChordQuality.Sus4 => "sus4",
        ChordQuality.Add9 => "add9",
        ChordQuality.Dim => "dim",
        ChordQuality.Aug => "aug",
        ChordQuality.Sixth => "6",
        ChordQuality.Min6 => "m6",
        ChordQuality.Ninth => "9",
        ChordQuality.Power5 => "5",
        _ => ""
    };

    public static string FullTitle(ChordQuality q) => q switch
    {
        ChordQuality.Major => "Major",
        ChordQuality.Minor => "Minor",
        ChordQuality.Dom7 => "Dominant 7th",
        ChordQuality.Maj7 => "Major 7th",
        ChordQuality.Min7 => "Minor 7th",
        ChordQuality.Sus2 => "Suspended 2nd",
        ChordQuality.Sus4 => "Suspended 4th",
        ChordQuality.Add9 => "Add 9",
        ChordQuality.Dim => "Diminished",
        ChordQuality.Aug => "Augmented",
        ChordQuality.Sixth => "Major 6th",
        ChordQuality.Min6 => "Minor 6th",
        ChordQuality.Ninth => "Dominant 9th",
        ChordQuality.Power5 => "Power Chord (5)",
        _ => "Major"
    };

    public static int[] Intervals(ChordQuality q) => q switch
    {
        ChordQuality.Major => [0, 4, 7],
        ChordQuality.Minor => [0, 3, 7],
        ChordQuality.Dom7 => [0, 4, 7, 10],
        ChordQuality.Maj7 => [0, 4, 7, 11],
        ChordQuality.Min7 => [0, 3, 7, 10],
        ChordQuality.Sus2 => [0, 2, 7],
        ChordQuality.Sus4 => [0, 5, 7],
        ChordQuality.Add9 => [0, 2, 4, 7],
        ChordQuality.Dim => [0, 3, 6],
        ChordQuality.Aug => [0, 4, 8],
        ChordQuality.Sixth => [0, 4, 7, 9],
        ChordQuality.Min6 => [0, 3, 7, 9],
        ChordQuality.Ninth => [0, 2, 4, 7, 10],
        ChordQuality.Power5 => [0, 7],
        _ => [0, 4, 7]
    };

    public static string Symbol(NoteName root, ChordQuality q) => $"{root.Label()}{Suffix(q)}";

    public static IReadOnlyList<ChordVoicing> Voicings(NoteName root, ChordQuality q)
    {
        var list = new List<ChordVoicing>();
        if (TryCuratedOpen(root, q, out var open) && open is not null)
            list.Add(open);

        int f6 = (((int)root - (int)NoteName.E) + 12) % 12;
        if (f6 == 0) f6 = 12;
        list.Add(MakeEShape(f6, q));

        int f5 = (((int)root - (int)NoteName.A) + 12) % 12;
        if (f5 == 0) f5 = 12;
        list.Add(MakeAShape(f5, q));

        return list;
    }

    private static bool TryCuratedOpen(NoteName root, ChordQuality q, out ChordVoicing? v)
    {
        v = (root, q) switch
        {
            (NoteName.C, ChordQuality.Major) => new("C-open", "Open Position", [-1, 3, 2, 0, 1, 0], [0, 3, 2, 0, 1, 0], null),
            (NoteName.D, ChordQuality.Major) => new("D-open", "Open Position", [-1, -1, 0, 2, 3, 2], [0, 0, 0, 1, 3, 2], null),
            (NoteName.D, ChordQuality.Minor) => new("Dm-open", "Open Position", [-1, -1, 0, 2, 3, 1], [0, 0, 0, 2, 3, 1], null),
            (NoteName.E, ChordQuality.Major) => new("E-open", "Open Position", [0, 2, 2, 1, 0, 0], [0, 2, 3, 1, 0, 0], null),
            (NoteName.E, ChordQuality.Minor) => new("Em-open", "Open Position", [0, 2, 2, 0, 0, 0], [0, 2, 3, 0, 0, 0], null),
            (NoteName.G, ChordQuality.Major) => new("G-open", "Open Position", [3, 2, 0, 0, 0, 3], [2, 1, 0, 0, 0, 3], null),
            (NoteName.A, ChordQuality.Major) => new("A-open", "Open Position", [-1, 0, 2, 2, 2, 0], [0, 0, 1, 2, 3, 0], null),
            (NoteName.A, ChordQuality.Minor) => new("Am-open", "Open Position", [-1, 0, 2, 2, 1, 0], [0, 0, 2, 3, 1, 0], null),
            _ => null
        };
        return v is not null;
    }

    private static ChordVoicing MakeEShape(int f, ChordQuality q) => q switch
    {
        ChordQuality.Minor => new($"E-{f}-m", $"6th-String Barre (Fret {f})", [f, f + 2, f + 2, f, f, f], [1, 3, 4, 1, 1, 1], new(f, 0, 5, 1)),
        ChordQuality.Dom7 => new($"E-{f}-7", $"6th-String Barre (Fret {f})", [f, f + 2, f, f + 1, f, f], [1, 3, 1, 2, 1, 1], new(f, 0, 5, 1)),
        ChordQuality.Min7 => new($"E-{f}-m7", $"6th-String Barre (Fret {f})", [f, f + 2, f, f, f, f], [1, 3, 1, 1, 1, 1], new(f, 0, 5, 1)),
        ChordQuality.Maj7 => new($"E-{f}-maj7", $"Jazz Voicing (Fret {f})", [f, -1, f + 1, f + 1, f, -1], [1, 0, 3, 4, 2, 0], null),
        ChordQuality.Power5 => new($"E-{f}-5", $"Power Chord (Fret {f})", [f, f + 2, f + 2, -1, -1, -1], [1, 3, 4, 0, 0, 0], null),
        _ => new($"E-{f}-maj", $"6th-String Barre (Fret {f})", [f, f + 2, f + 2, f + 1, f, f], [1, 3, 4, 2, 1, 1], new(f, 0, 5, 1))
    };

    private static ChordVoicing MakeAShape(int f, ChordQuality q) => q switch
    {
        ChordQuality.Minor => new($"A-{f}-m", $"5th-String Barre (Fret {f})", [-1, f, f + 2, f + 2, f + 1, f], [0, 1, 3, 4, 2, 1], new(f, 1, 5, 1)),
        ChordQuality.Dom7 => new($"A-{f}-7", $"5th-String Barre (Fret {f})", [-1, f, f + 2, f, f + 2, f], [0, 1, 3, 1, 4, 1], new(f, 1, 5, 1)),
        ChordQuality.Maj7 => new($"A-{f}-maj7", $"5th-String Barre (Fret {f})", [-1, f, f + 2, f + 1, f + 2, f], [0, 1, 3, 2, 4, 1], new(f, 1, 5, 1)),
        ChordQuality.Min7 => new($"A-{f}-m7", $"5th-String Barre (Fret {f})", [-1, f, f + 2, f, f + 1, f], [0, 1, 3, 1, 2, 1], new(f, 1, 5, 1)),
        _ => new($"A-{f}-maj", $"5th-String Barre (Fret {f})", [-1, f, f + 2, f + 2, f + 2, f], [0, 1, 3, 3, 3, 1], new(f, 1, 5, 1))
    };

    public static IReadOnlyList<DetectedChord> IdentifyChords(ReadOnlySpan<int> frets)
    {
        ReadOnlySpan<int> tuning = [40, 45, 50, 55, 59, 64];
        var midis = new List<int>();
        for (int i = 0; i < Math.Min(frets.Length, 6); i++)
        {
            if (frets[i] >= 0) midis.Add(tuning[i] + frets[i]);
        }
        if (midis.Count < 2) return [];

        int bassPc = ((midis.Min() % 12) + 12) % 12;
        var pcs = midis.Select(m => ((m % 12) + 12) % 12).ToHashSet();
        if (pcs.Count < 2) return [];

        var matches = new List<DetectedChord>();
        foreach (var root in Enum.GetValues<NoteName>())
        {
            foreach (var q in Enum.GetValues<ChordQuality>())
            {
                var ivs = Intervals(q);
                var template = ivs.Select(iv => ((int)root + iv) % 12).ToHashSet();
                var noFifth = new HashSet<int>(template);
                noFifth.Remove(((int)root + 7) % 12);

                bool exact = pcs.SetEquals(template);
                bool fifthOmitted = ivs.Length >= 4 && pcs.SetEquals(noFifth);
                if (exact || fifthOmitted)
                {
                    bool slash = bassPc != (int)root;
                    string sym = slash ? $"{Symbol(root, q)}/{MusicMath.FromMidi(bassPc).Label()}" : Symbol(root, q);
                    int score = (exact ? 100 : 84) + (slash ? 0 : 25) + (q is ChordQuality.Major or ChordQuality.Minor ? 6 : 0);
                    matches.Add(new DetectedChord(sym, $"{root.Label()} {FullTitle(q)}", score));
                }
            }
        }
        return [.. matches.OrderByDescending(m => m.Score)];
    }
}

public sealed record ScaleType(string Id, string Name, string Mood, int[] Intervals, string[] Degrees)
{
    public static IReadOnlyList<ScaleType> All { get; } =
    [
        new("major", "Major (Ionian)", "Bright, uplifting", [0, 2, 4, 5, 7, 9, 11], ["R", "2", "3", "4", "5", "6", "7"]),
        new("minor", "Natural Minor (Aeolian)", "Expressive, rock/pop", [0, 2, 3, 5, 7, 8, 10], ["R", "2", "b3", "4", "5", "b6", "b7"]),
        new("minor-pentatonic", "Minor Pentatonic", "Essential rock & blues lead", [0, 3, 5, 7, 10], ["R", "b3", "4", "5", "b7"]),
        new("major-pentatonic", "Major Pentatonic", "Warm soul & country", [0, 2, 4, 7, 9], ["R", "2", "3", "5", "6"]),
        new("blues", "Blues Scale", "Gritty soulful bends with b5", [0, 3, 5, 6, 7, 10], ["R", "b3", "4", "b5", "5", "b7"]),
        new("dorian", "Dorian Mode", "Funk, Santana & jazz minor", [0, 2, 3, 5, 7, 9, 10], ["R", "2", "b3", "4", "5", "6", "b7"]),
        new("mixolydian", "Mixolydian Mode", "Classic rock & dominant V7", [0, 2, 4, 5, 7, 9, 10], ["R", "2", "3", "4", "5", "6", "b7"]),
        new("phrygian", "Phrygian Mode", "Spanish & metal exotic tension", [0, 1, 3, 5, 7, 8, 10], ["R", "b2", "b3", "4", "5", "b6", "b7"]),
        new("lydian", "Lydian Mode", "Dreamy cinematic #4", [0, 2, 4, 6, 7, 9, 11], ["R", "2", "3", "#4", "5", "6", "7"]),
        new("harmonic-minor", "Harmonic Minor", "Neoclassical & dramatic", [0, 2, 3, 5, 7, 8, 11], ["R", "2", "b3", "4", "5", "b6", "7"]),
        new("phrygian-dominant", "Phrygian Dominant", "Flamenco & Middle Eastern", [0, 1, 4, 5, 7, 8, 10], ["R", "b2", "3", "4", "5", "b6", "b7"])
    ];
}

public static class ScaleLibrary
{
    public static string? DegreeLabel(int midi, NoteName root, ScaleType scale)
    {
        int rel = (((midi % 12) + 12) % 12 - (int)root + 12) % 12;
        int idx = Array.IndexOf(scale.Intervals, rel);
        return idx >= 0 ? scale.Degrees[idx] : null;
    }

    public static IReadOnlyList<(NoteName Root, ScaleType Scale, int CoveragePercent)> FindScales(IReadOnlySet<int> notes)
    {
        if (notes.Count == 0) return [];
        var list = new List<(NoteName, ScaleType, int)>();
        foreach (var root in Enum.GetValues<NoteName>())
        {
            foreach (var scale in ScaleType.All)
            {
                var pcs = scale.Intervals.Select(i => ((int)root + i) % 12).ToHashSet();
                int hits = notes.Count(pcs.Contains);
                int pct = (int)Math.Round(100.0 * hits / notes.Count);
                if (pct >= 75) list.Add((root, scale, pct));
            }
        }
        return [.. list.OrderByDescending(x => x.Item3).ThenBy(x => x.Item2.Intervals.Length)];
    }
}
