using FretPulse.Core;
using Xunit;

namespace FretPulse.Core.Tests;

public sealed class FretPulseCoreTests
{
    [Fact]
    public void PitchDetector_TracksAllSixStandardStrings_WithinTwoCents()
    {
        var std = TuningPreset.All[0];
        const double sr = 44100.0;
        var buf = new float[4096];

        foreach (var spec in std.Strings)
        {
            double hz = spec.Frequency();
            for (int i = 0; i < buf.Length; i++)
            {
                double t = i / sr;
                buf[i] = (float)(0.55 * Math.Sin(2 * Math.PI * hz * t) + 0.18 * Math.Sin(4 * Math.PI * hz * t));
            }

            var reading = PitchDetector.Detect(buf, sr);
            Assert.NotNull(reading);
            Assert.True(Math.Abs(MusicMath.CentsDifference(reading!.Frequency, hz)) < 2.0);

            var match = PitchDetector.MatchString(reading.Frequency, std);
            Assert.NotNull(match);
            Assert.Equal(spec.Index, match!.StringSpec.Index);
            Assert.True(match.IsInTune);
        }
    }

    [Fact]
    public void ChordLibrary_IdentifiesOpenChords_AndGeneratesVoicings()
    {
        var cMaj = ChordLibrary.IdentifyChords([-1, 3, 2, 0, 1, 0]);
        Assert.NotEmpty(cMaj);
        Assert.Equal("C", cMaj[0].Symbol);

        var aMin = ChordLibrary.IdentifyChords([-1, 0, 2, 2, 1, 0]);
        Assert.NotEmpty(aMin);
        Assert.Equal("Am", aMin[0].Symbol);

        var voicings = ChordLibrary.Voicings(NoteName.G, ChordQuality.Major);
        Assert.True(voicings.Count >= 2);
    }

    [Fact]
    public void ScaleFinder_AndSynthDsp_ProduceValidResults()
    {
        var pcs = new HashSet<int> { 9, 0, 2, 4, 7 }; // A Minor Pentatonic
        var found = ScaleLibrary.FindScales(pcs);
        Assert.NotEmpty(found);
        Assert.Equal(100, found[0].CoveragePercent);

        var pluck = SynthDsp.GuitarPluck(110.0, 0.4);
        Assert.Contains(pluck, s => Math.Abs(s) > 0.05f);

        var drum = SynthDsp.DrumAndBackingStep(true, true, true, false, 45, [57, 60, 64]);
        Assert.Contains(drum, s => Math.Abs(s) > 0.1f);
    }
}
