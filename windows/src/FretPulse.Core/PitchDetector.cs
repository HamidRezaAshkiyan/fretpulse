namespace FretPulse.Core;

public sealed record PitchReading(
    double Frequency,
    double Confidence,
    double RmsLevel,
    int NearestMidi,
    NoteName NearestNote,
    int Octave,
    double ChromaticCents);

public sealed record StringMatchResult(
    GuitarStringSpec StringSpec,
    double TargetFrequency,
    double CentsOffset)
{
    public bool IsInTune => Math.Abs(CentsOffset) <= 3.5;
    public string Instruction => IsInTune ? "In Tune ✓" : (CentsOffset < 0 ? "Tune Up ▲" : "Tune Down ▼");
}

public static class PitchDetector
{
    /// <summary>
    /// YIN Cumulative Mean Normalized Difference Function + Parabolic Interpolation.
    /// </summary>
    public static PitchReading? Detect(ReadOnlySpan<float> samples, double sampleRate, double a4Hz = 440.0, double noiseFloor = 0.006)
    {
        int n = samples.Length;
        if (n < 1024 || sampleRate < 8000) return null;

        double sumSq = 0;
        for (int i = 0; i < n; i++)
        {
            double s = samples[i];
            sumSq += s * s;
        }
        double rms = Math.Sqrt(sumSq / n);
        if (rms < noiseFloor) return null;

        const double minFreq = 35.0;
        const double maxFreq = 1100.0;
        int minTau = Math.Max(2, (int)(sampleRate / maxFreq));
        int maxTau = Math.Min(n / 2 - 1, (int)(sampleRate / minFreq));
        if (maxTau <= minTau + 4) return null;

        int win = Math.Min(n / 2, 2048);
        var diff = new double[maxTau + 1];
        var cmndf = new double[maxTau + 1];
        cmndf[0] = 1.0;

        double runningSum = 0;
        for (int tau = 1; tau <= maxTau; tau++)
        {
            double acc = 0;
            for (int i = 0; i < win; i++)
            {
                double d = samples[i] - samples[i + tau];
                acc += d * d;
            }
            diff[tau] = acc;
            runningSum += acc;
            cmndf[tau] = runningSum > 0 ? acc * tau / runningSum : 1.0;
        }

        const double threshold = 0.14;
        int chosenTau = -1;
        for (int tau = minTau; tau < maxTau; tau++)
        {
            if (cmndf[tau] < threshold)
            {
                while (tau + 1 < maxTau && cmndf[tau + 1] < cmndf[tau]) tau++;
                chosenTau = tau;
                break;
            }
        }

        if (chosenTau < 0)
        {
            double best = 1.0;
            for (int tau = minTau; tau < maxTau; tau++)
            {
                if (cmndf[tau] < best)
                {
                    best = cmndf[tau];
                    chosenTau = tau;
                }
            }
            if (best > 0.35 || chosenTau < 0) return null;
        }

        int t0 = Math.Max(1, chosenTau - 1);
        int t2 = Math.Min(maxTau, chosenTau + 1);
        double s0 = cmndf[t0], s1 = cmndf[chosenTau], s2 = cmndf[t2];
        double denom = 2.0 * (2.0 * s1 - s2 - s0);
        double refinedTau = Math.Abs(denom) > 1e-9
            ? chosenTau + Math.Clamp((s2 - s0) / denom, -0.99, 0.99)
            : chosenTau;

        double freq = sampleRate / refinedTau;
        if (freq is < minFreq or > maxFreq) return null;

        int nearestMidi = (int)Math.Round(MusicMath.MidiFloatForFrequency(freq, a4Hz));
        double targetChromatic = MusicMath.FrequencyForMidi(nearestMidi, a4Hz);
        double cents = Math.Clamp(MusicMath.CentsDifference(freq, targetChromatic), -50.0, 50.0);

        return new PitchReading(
            freq,
            Math.Clamp(1.0 - s1, 0.0, 1.0),
            Math.Min(1.0, rms * 6.0),
            nearestMidi,
            MusicMath.FromMidi(nearestMidi),
            MusicMath.Octave(nearestMidi),
            cents);
    }

    public static StringMatchResult? MatchString(double frequency, TuningPreset tuning, int? lockedIndex = null, double a4Hz = 440.0)
    {
        if (tuning.Strings.Count == 0 || frequency <= 20) return null;
        if (lockedIndex is int idx && idx >= 0 && idx < tuning.Strings.Count)
        {
            var spec = tuning.Strings[idx];
            double t = spec.Frequency(a4Hz);
            return new StringMatchResult(spec, t, Math.Clamp(MusicMath.CentsDifference(frequency, t), -99, 99));
        }

        GuitarStringSpec best = tuning.Strings[0];
        double bestAbs = double.MaxValue;
        double bestSigned = 0;
        double bestTarget = best.Frequency(a4Hz);

        foreach (var spec in tuning.Strings)
        {
            double t = spec.Frequency(a4Hz);
            double c = MusicMath.CentsDifference(frequency, t);
            if (Math.Abs(c) < bestAbs)
            {
                bestAbs = Math.Abs(c);
                bestSigned = c;
                best = spec;
                bestTarget = t;
            }
        }
        return new StringMatchResult(best, bestTarget, Math.Clamp(bestSigned, -99, 99));
    }
}
