using FretPulse.App.Services;
using FretPulse.Core;
using Microsoft.UI;
using Microsoft.UI.Composition.SystemBackdrops;
using Microsoft.UI.Dispatching;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Controls.Primitives;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Windows.Foundation;
using Windows.Graphics;
using Windows.UI;

namespace FretPulse.App;

public sealed partial class MainWindow : Window
{
    private static readonly SolidColorBrush BrushEmerald = new(Color.FromArgb(255, 28, 239, 165));
    private static readonly SolidColorBrush BrushCyan = new(Color.FromArgb(255, 46, 216, 250));
    private static readonly SolidColorBrush BrushAmber = new(Color.FromArgb(255, 250, 191, 72));
    private static readonly SolidColorBrush BrushCoral = new(Color.FromArgb(255, 250, 100, 112));
    private static readonly SolidColorBrush BrushCard = new(Color.FromArgb(255, 29, 36, 56));
    private static readonly SolidColorBrush BrushWood = new(Color.FromArgb(255, 58, 39, 31));
    private static readonly SolidColorBrush BrushNut = new(Color.FromArgb(255, 242, 232, 209));
    private static readonly SolidColorBrush BrushText = new(Color.FromArgb(255, 242, 246, 255));
    private static readonly SolidColorBrush BrushMuted = new(Color.FromArgb(255, 148, 163, 196));
    private static readonly SolidColorBrush BrushDark = new(Color.FromArgb(255, 8, 12, 22));

    private readonly Win32AudioEngine _audio = new();
    private readonly DispatcherQueueTimer _animTimer;
    private readonly DispatcherQueueTimer _transportTimer;
    private readonly DispatcherQueueTimer _demoTimer;

    private TuningPreset _tuning = TuningPreset.All[0];
    private HeadstockStyle _headstock = HeadstockStyle.ThreeByThree;
    private TunerMode _tunerMode = TunerMode.Auto;
    private double _a4Hz = 440.0;
    private PitchReading? _liveReading;
    private StringMatchResult? _matchedString;
    private double _smoothedCents;
    private double _strobePhase;
    private int? _vibratingString;
    private double _vibrationEnergy;
    private double _animClock;

    // Demo state
    private int _demoStep;
    private int _demoStringIdx;
    private double _demoStartCents;

    // Metronome & Rhythm state
    private int _bpm = 110;
    private int _beatsPerBar = 4;
    private BeatAccent[] _beatAccents = [BeatAccent.Accent, BeatAccent.Normal, BeatAccent.Normal, BeatAccent.Normal];
    private ClickVoice _clickVoice = ClickVoice.Woodblock;
    private bool _isMetronomeRunning;
    private bool _isRhythmRunning;
    private int _currentBeat;
    private int _completedBars;
    private double _pendulumPhase;
    private readonly List<long> _tapTicks = [];

    private DrumPattern _drumPattern = DrumPattern.Presets[0];
    private BackingTrackPreset _backingTrack = BackingTrackPreset.All[0];
    private NoteName _jamKey = NoteName.A;
    private int _step16;
    private int _backingBar;

    // Chords & Scales state
    private NoteName _chordRoot = NoteName.C;
    private ChordQuality _chordQuality = ChordQuality.Major;
    private readonly int[] _finderFrets = [-1, 3, 2, 0, 1, 0];
    private NoteName _scaleRoot = NoteName.A;
    private ScaleType _scaleType = ScaleType.All[2];
    private bool _showIntervals;
    private bool _isInitializing = true;

    public MainWindow()
    {
        InitializeComponent();
        SystemBackdrop = new MicaBackdrop { Kind = MicaKind.BaseAlt };
        AppWindow.Resize(new SizeInt32(1240, 820));
        string icoPath = System.IO.Path.Combine(AppContext.BaseDirectory, "Assets", "AppIcon.ico");
        if (System.IO.File.Exists(icoPath))
            AppWindow.SetIcon(icoPath);

        Closed += (_, _) => _audio.Dispose();
        _audio.AudioFrameCaptured += OnAudioFrameCaptured;

        PopulateCombos();

        _animTimer = DispatcherQueue.CreateTimer();
        _animTimer.Interval = TimeSpan.FromMilliseconds(16);
        _animTimer.Tick += (_, _) => StepVisualFrame();
        _animTimer.Start();

        _transportTimer = DispatcherQueue.CreateTimer();
        _transportTimer.Tick += (_, _) => OnTransportTick();

        _demoTimer = DispatcherQueue.CreateTimer();
        _demoTimer.Interval = TimeSpan.FromMilliseconds(35);
        _demoTimer.Tick += (_, _) => OnDemoStep();

        _isInitializing = false;
        RebuildStringButtons();
        RebuildBeatOrbs();
        RebuildRhythmUI();
        RebuildReverseFinderUI();
        DrawChordVoicings();
        DrawScaleFretboard();
        SelectStudioTab(0);
    }

    private void PopulateCombos()
    {
        foreach (var p in TuningPreset.All) TuningPresetCombo.Items.Add($"{p.Name} ({p.Subtitle})");
        TuningPresetCombo.SelectedIndex = 0;

        foreach (var d in DrumPattern.Presets) DrumPatternCombo.Items.Add($"{d.Name} ({d.Genre})");
        DrumPatternCombo.SelectedIndex = 0;

        foreach (var b in BackingTrackPreset.All) BackingTrackCombo.Items.Add(b.Name);
        BackingTrackCombo.SelectedIndex = 0;

        foreach (var n in Enum.GetValues<NoteName>())
        {
            JamKeyCombo.Items.Add($"Key of {n.Label()}");
            ChordRootCombo.Items.Add(n.Label());
            ScaleRootCombo.Items.Add(n.Label());
        }
        JamKeyCombo.SelectedIndex = (int)NoteName.A;
        ChordRootCombo.SelectedIndex = (int)NoteName.C;
        ScaleRootCombo.SelectedIndex = (int)NoteName.A;

        foreach (var q in Enum.GetValues<ChordQuality>())
            ChordQualityCombo.Items.Add(ChordLibrary.FullTitle(q));
        ChordQualityCombo.SelectedIndex = 0;

        foreach (var s in ScaleType.All)
            ScaleTypeCombo.Items.Add(s.Name);
        ScaleTypeCombo.SelectedIndex = 2;
    }

    private void SelectStudioTab(int idx)
    {
        TunerPanel.Visibility = idx == 0 ? Visibility.Visible : Visibility.Collapsed;
        MetronomePanel.Visibility = idx == 1 ? Visibility.Visible : Visibility.Collapsed;
        RhythmPanel.Visibility = idx == 2 ? Visibility.Visible : Visibility.Collapsed;
        ChordsPanel.Visibility = idx == 3 ? Visibility.Visible : Visibility.Collapsed;
        ScalesPanel.Visibility = idx == 4 ? Visibility.Visible : Visibility.Collapsed;

        Button[] tabs = [TabTunerBtn, TabMetronomeBtn, TabRhythmBtn, TabChordsBtn, TabScalesBtn];
        for (int i = 0; i < tabs.Length; i++)
        {
            tabs[i].Background = i == idx ? BrushEmerald : BrushCard;
            tabs[i].Foreground = i == idx ? BrushDark : BrushText;
        }
    }

    private void OnTabTunerClick(object s, RoutedEventArgs e) => SelectStudioTab(0);
    private void OnTabMetronomeClick(object s, RoutedEventArgs e) => SelectStudioTab(1);
    private void OnTabRhythmClick(object s, RoutedEventArgs e) => SelectStudioTab(2);
    private void OnTabChordsClick(object s, RoutedEventArgs e) => SelectStudioTab(3);
    private void OnTabScalesClick(object s, RoutedEventArgs e) => SelectStudioTab(4);

    private void OnMicToggleClick(object sender, RoutedEventArgs e)
    {
        if (_audio.IsMicListening)
        {
            _audio.StopMicrophone();
            MicToggleBtn.Content = "🎙 Start Live Mic";
            MicStatusText.Text = "Microphone Paused";
        }
        else if (_audio.StartMicrophone())
        {
            MicToggleBtn.Content = "⏹ Stop Live Mic";
            MicStatusText.Text = "Listening Live @ 44.1 kHz";
        }
        else
        {
            MicStatusText.Text = "No Input Mic Found — Use Demo or Peg Pluck";
        }
    }

    private void OnAudioFrameCaptured(float[] frame)
    {
        var reading = PitchDetector.Detect(frame, Win32AudioEngine.SampleRate, _a4Hz);
        if (reading is null) return;
        DispatcherQueue.TryEnqueue(() => IngestPitch(reading));
    }

    private void IngestPitch(PitchReading reading)
    {
        _liveReading = reading;
        _matchedString = PitchDetector.MatchString(reading.Frequency, _tuning, null, _a4Hz);
        if (_matchedString is not null)
        {
            _vibratingString = _matchedString.StringSpec.Index;
            _vibrationEnergy = Math.Max(_vibrationEnergy, Math.Min(1.0, reading.RmsLevel + 0.35));
            AutoTargetBanner.Text = $"Auto-Detected String {_matchedString.StringSpec.StringNumber} ({_matchedString.StringSpec.FullLabel}) — {_matchedString.Instruction}";
            TuningStatusPillText.Text = _matchedString.IsInTune ? "PERFECT PITCH ✓" : _matchedString.Instruction;
        }
    }

    private void PluckTuningString(int index)
    {
        if (index < 0 || index >= _tuning.Strings.Count) return;
        var spec = _tuning.Strings[index];
        double hz = spec.Frequency(_a4Hz);
        _audio.PlaySamples(SynthDsp.GuitarPluck(hz, 2.1));
        _vibratingString = index;
        _vibrationEnergy = 1.0;
        var r = new PitchReading(hz, 0.99, 0.85, spec.Midi, MusicMath.FromMidi(spec.Midi), MusicMath.Octave(spec.Midi), 0.0);
        IngestPitch(r);
    }

    private void OnRunDemoClick(object sender, RoutedEventArgs e)
    {
        _demoStringIdx = Random.Shared.Next(0, _tuning.Strings.Count);
        _demoStartCents = Random.Shared.Next(0, 2) == 0 ? -25.0 : 24.0;
        _demoStep = 0;
        double targetHz = _tuning.Strings[_demoStringIdx].Frequency(_a4Hz);
        _audio.PlaySamples(SynthDsp.GuitarPluck(targetHz * Math.Pow(2.0, _demoStartCents / 1200.0), 1.6));
        _demoTimer.Start();
    }

    private void OnDemoStep()
    {
        _demoStep++;
        const int total = 80;
        double p = Math.Min(1.0, (double)_demoStep / total);
        double eased = 1.0 - Math.Pow(1.0 - p, 3.0);
        double cents = _demoStartCents * (1.0 - eased);
        var spec = _tuning.Strings[_demoStringIdx];
        double hz = spec.Frequency(_a4Hz) * Math.Pow(2.0, cents / 1200.0);
        IngestPitch(new PitchReading(hz, 0.98, 0.8, spec.Midi, MusicMath.FromMidi(spec.Midi), MusicMath.Octave(spec.Midi), cents));

        if (_demoStep == total - 5)
            _audio.PlaySamples(SynthDsp.GuitarPluck(spec.Frequency(_a4Hz), 2.0));
        if (_demoStep >= total)
            _demoTimer.Stop();
    }

    private void StepVisualFrame()
    {
        _animClock += 0.016;
        if (_vibrationEnergy > 0.005) _vibrationEnergy *= 0.945; else _vibrationEnergy = 0;
        if (BeatFlashOverlay.Opacity > 0.01) BeatFlashOverlay.Opacity *= 0.86; else BeatFlashOverlay.Opacity = 0;

        double targetCents = _tunerMode == TunerMode.ProStrobe
            ? (_liveReading?.ChromaticCents ?? 0.0)
            : (_matchedString?.CentsOffset ?? 0.0);
        _smoothedCents += (targetCents - _smoothedCents) * 0.22;
        if (_liveReading is not null) _strobePhase += _smoothedCents * 0.016 * 0.35;

        if (TunerPanel.Visibility == Visibility.Visible)
        {
            DrawHeadstockCanvas();
            DrawGaugeAndStrobe();
        }
        else if (MetronomePanel.Visibility == Visibility.Visible)
        {
            if (_isMetronomeRunning)
                _pendulumPhase += (Math.PI * _bpm / 60.0) * 0.016;
            DrawPendulumCanvas();
        }
    }

    private void DrawHeadstockCanvas()
    {
        HeadstockCanvas.Children.Clear();
        const double w = 410, h = 390, nutY = 250;

        // Headstock polygon
        var body = new Polygon { Fill = BrushWood, Stroke = BrushAmber, StrokeThickness = 1.6 };
        if (_headstock == HeadstockStyle.ThreeByThree)
        {
            body.Points = [new(145, nutY), new(115, 200), new(122, 48), new(205, 22), new(288, 48), new(295, 200), new(265, nutY)];
        }
        else
        {
            body.Points = [new(145, nutY), new(112, 205), new(138, 34), new(268, 28), new(290, 118), new(265, nutY)];
        }
        HeadstockCanvas.Children.Add(body);

        // Neck & Nut
        var neck = new Polygon
        {
            Fill = new SolidColorBrush(Color.FromArgb(255, 36, 25, 22)),
            Points = [new(145, nutY), new(265, nutY), new(276, h), new(134, h)]
        };
        HeadstockCanvas.Children.Add(neck);

        var nut = new Rectangle { Width = 124, Height = 9, RadiusX = 4, RadiusY = 4, Fill = BrushNut };
        Canvas.SetLeft(nut, 143);
        Canvas.SetTop(nut, nutY - 4);
        HeadstockCanvas.Children.Add(nut);

        int count = _tuning.Strings.Count;
        int half = count / 2;
        for (int i = 0; i < count; i++)
        {
            var spec = _tuning.Strings[i];
            double frac = count > 1 ? (double)i / (count - 1) : 0.5;
            double nutX = 152 + 106 * frac;
            double botX = 144 + 122 * frac;
            double postX, postY, knobX;

            if (_headstock == HeadstockStyle.ThreeByThree)
            {
                if (i < half)
                {
                    double row = half > 1 ? (double)i / (half - 1) : 0.5;
                    postY = 190 - row * 115;
                    postX = 156 + row * 18;
                    knobX = 72;
                }
                else
                {
                    int rIdx = i - half;
                    int rCnt = count - half;
                    double row = rCnt > 1 ? (double)(rCnt - 1 - rIdx) / (rCnt - 1) : 0.5;
                    postY = 190 - row * 115;
                    postX = 254 - row * 18;
                    knobX = 338;
                }
            }
            else
            {
                postY = 200 - frac * 150;
                postX = nutX - 6;
                knobX = 76 + frac * 24;
            }

            bool matched = _matchedString?.StringSpec.Index == i;
            bool inTune = matched && (_matchedString?.IsInTune ?? false);
            var activeBrush = inTune ? BrushEmerald : BrushAmber;

            // Shaft
            HeadstockCanvas.Children.Add(new Line { X1 = knobX, Y1 = postY, X2 = postX, Y2 = postY, Stroke = BrushAmber, StrokeThickness = 3.5 });

            // Clickable Peg Button
            int captured = i;
            var pegBtn = new Button
            {
                Content = spec.NoteLabel,
                Width = 38,
                Height = 38,
                CornerRadius = new CornerRadius(19),
                Padding = new Thickness(0),
                Background = matched ? activeBrush : BrushCard,
                Foreground = matched ? BrushDark : BrushText,
                FontWeight = Microsoft.UI.Text.FontWeights.Bold
            };
            pegBtn.Click += (_, _) => PluckTuningString(captured);
            Canvas.SetLeft(pegBtn, knobX - 19);
            Canvas.SetTop(pegBtn, postY - 19);
            HeadstockCanvas.Children.Add(pegBtn);

            // Vibrating string polyline
            var poly = new Polyline
            {
                Stroke = matched ? activeBrush : BrushText,
                StrokeThickness = 1.4 + spec.Gauge * 2.2
            };
            int segs = (_vibratingString == i && _vibrationEnergy > 0.01) ? 22 : 1;
            for (int s = 0; s <= segs; s++)
            {
                double t = (double)s / segs;
                double y = h + (nutY - h) * t;
                double x = botX + (nutX - botX) * t;
                if (segs > 1)
                    x += Math.Sin(_animClock * 48.0 + t * Math.PI * 3.0) * Math.Sin(t * Math.PI) * 7.0 * _vibrationEnergy;
                poly.Points.Add(new Point(x, y));
            }
            poly.Points.Add(new Point(postX, postY));
            HeadstockCanvas.Children.Add(poly);
        }
    }

    private void DrawGaugeAndStrobe()
    {
        GaugeCanvas.Children.Clear();
        double cents = Math.Clamp(_smoothedCents, -50, 50);
        bool inTune = _liveReading is not null && Math.Abs(cents) <= 3.5;

        const double cx = 240, cy = 205, r = 170;
        for (int tick = -50; tick <= 50; tick += 5)
        {
            double ang = -Math.PI * 0.5 + (tick / 50.0) * (Math.PI * 0.40);
            double r1 = r - (tick == 0 ? 18 : (tick % 10 == 0 ? 12 : 6));
            double r2 = r + (tick == 0 ? 8 : 0);
            GaugeCanvas.Children.Add(new Line
            {
                X1 = cx + Math.Cos(ang) * r1,
                Y1 = cy + Math.Sin(ang) * r1,
                X2 = cx + Math.Cos(ang) * r2,
                Y2 = cy + Math.Sin(ang) * r2,
                Stroke = tick == 0 ? BrushEmerald : BrushMuted,
                StrokeThickness = tick == 0 ? 4 : 1.5
            });
        }

        double nAng = -Math.PI * 0.5 + (cents / 50.0) * (Math.PI * 0.40);
        double tipX = cx + Math.Cos(nAng) * (r - 22);
        double tipY = cy + Math.Sin(nAng) * (r - 22);
        var needleBrush = inTune ? BrushEmerald : (Math.Abs(cents) < 14 ? BrushAmber : BrushCoral);
        GaugeCanvas.Children.Add(new Line { X1 = cx, Y1 = cy, X2 = tipX, Y2 = tipY, Stroke = needleBrush, StrokeThickness = 4.5 });

        var dot = new Ellipse { Width = 20, Height = 20, Fill = needleBrush };
        Canvas.SetLeft(dot, tipX - 10);
        Canvas.SetTop(dot, tipY - 10);
        GaugeCanvas.Children.Add(dot);

        DetectedNoteText.Text = _tunerMode == TunerMode.ProStrobe
            ? (_liveReading is null ? "—" : $"{_liveReading.NearestNote.Label()}{_liveReading.Octave}")
            : (_matchedString?.StringSpec.FullLabel ?? "—");
        DetectedNoteText.Foreground = inTune ? BrushEmerald : BrushText;
        DetectedCentsText.Text = _liveReading is null
            ? $"0.0 cents · A4 = {_a4Hz:F0} Hz"
            : $"{cents:+0.0;-0.0;0.0} cents · {_liveReading.Frequency:F2} Hz";

        if (_tunerMode == TunerMode.ProStrobe)
        {
            StrobeCanvas.Visibility = Visibility.Visible;
            StrobeCanvas.Children.Clear();
            for (int c = 0; c < 18; c++)
            {
                double x = ((c * 32.0 + _strobePhase * 80.0) % 576.0 + 576.0) % 576.0;
                var bar = new Rectangle { Width = 18, Height = 46, RadiusX = 4, RadiusY = 4, Fill = inTune ? BrushEmerald : BrushCyan };
                Canvas.SetLeft(bar, x);
                Canvas.SetTop(bar, 8);
                StrobeCanvas.Children.Add(bar);
            }
        }
        else
        {
            StrobeCanvas.Visibility = Visibility.Collapsed;
        }
    }

    private void RebuildStringButtons()
    {
        StringButtonsBar.Children.Clear();
        TuningTitleText.Text = _tuning.Name;
        TuningSubtitleText.Text = _tuning.Subtitle;
        foreach (var spec in _tuning.Strings)
        {
            int idx = spec.Index;
            var btn = new Button { Content = $"S{spec.StringNumber} {spec.FullLabel}", CornerRadius = new CornerRadius(10) };
            btn.Click += (_, _) => PluckTuningString(idx);
            StringButtonsBar.Children.Add(btn);
        }
    }

    private void OnHeadstockChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _headstock = HeadstockCombo.SelectedIndex == 0 ? HeadstockStyle.ThreeByThree : HeadstockStyle.SixInLine;
    }

    private void OnTunerModeChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _tunerMode = (TunerMode)Math.Clamp(TunerModeCombo.SelectedIndex, 0, 2);
    }

    private void OnTuningPresetChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing || TuningPresetCombo.SelectedIndex < 0) return;
        _tuning = TuningPreset.All[TuningPresetCombo.SelectedIndex];
        _headstock = _tuning.DefaultHeadstock;
        HeadstockCombo.SelectedIndex = _headstock == HeadstockStyle.ThreeByThree ? 0 : 1;
        RebuildStringButtons();
    }

    private void OnA4Changed(NumberBox sender, NumberBoxValueChangedEventArgs args)
    {
        if (!double.IsNaN(args.NewValue)) _a4Hz = Math.Clamp(args.NewValue, 415, 465);
    }

    // MARK: - Metronome & Rhythm

    private void DrawPendulumCanvas()
    {
        PendulumCanvas.Children.Clear();
        const double px = 230, py = 250, arm = 210;
        double ang = -Math.PI * 0.5 + (_isMetronomeRunning ? Math.Sin(_pendulumPhase) * 0.62 : 0.0);
        double tx = px + Math.Cos(ang) * arm;
        double ty = py + Math.Sin(ang) * arm;

        PendulumCanvas.Children.Add(new Line { X1 = px, Y1 = py, X2 = tx, Y2 = ty, Stroke = BrushEmerald, StrokeThickness = 5 });
        var bob = new Ellipse { Width = 28, Height = 28, Fill = BrushCyan };
        Canvas.SetLeft(bob, px + Math.Cos(ang) * (arm * 0.65) - 14);
        Canvas.SetTop(bob, py + Math.Sin(ang) * (arm * 0.65) - 14);
        PendulumCanvas.Children.Add(bob);
    }

    private void RebuildBeatOrbs()
    {
        BeatOrbsPanel.Children.Clear();
        for (int i = 0; i < _beatsPerBar; i++)
        {
            int idx = i;
            bool active = _isMetronomeRunning && _currentBeat == idx;
            var btn = new Button
            {
                Content = $"{idx + 1} ({_beatAccents[idx]})",
                Background = active ? BrushEmerald : BrushCard,
                Foreground = active ? BrushDark : BrushText,
                CornerRadius = new CornerRadius(18),
                Padding = new Thickness(14, 10, 14, 10)
            };
            btn.Click += (_, _) =>
            {
                _beatAccents[idx] = _beatAccents[idx] switch
                {
                    BeatAccent.Accent => BeatAccent.Normal,
                    BeatAccent.Normal => BeatAccent.Ghost,
                    BeatAccent.Ghost => BeatAccent.Mute,
                    _ => BeatAccent.Accent
                };
                RebuildBeatOrbs();
            };
            BeatOrbsPanel.Children.Add(btn);
        }
    }

    private void OnMetronomeToggleClick(object sender, RoutedEventArgs e)
    {
        if (_isMetronomeRunning)
        {
            StopTransport();
        }
        else
        {
            StopTransport();
            _isMetronomeRunning = true;
            _currentBeat = 0;
            _completedBars = 0;
            MetronomePlayBtn.Content = "⏹ STOP METRONOME";
            MetronomePlayBtn.Background = BrushCoral;
            UpdateMetronomeInterval();
            TriggerMetronomeBeat();
            _transportTimer.Start();
        }
    }

    private void UpdateMetronomeInterval()
    {
        if (_isMetronomeRunning)
            _transportTimer.Interval = TimeSpan.FromSeconds(60.0 / Math.Max(30, _bpm));
        else if (_isRhythmRunning)
            _transportTimer.Interval = TimeSpan.FromSeconds(60.0 / Math.Max(30, _bpm) / 4.0);
    }

    private void OnTransportTick()
    {
        if (_isMetronomeRunning)
        {
            _currentBeat = (_currentBeat + 1) % _beatsPerBar;
            if (_currentBeat == 0)
            {
                _completedBars++;
                if (SpeedTrainerToggle.IsOn && _completedBars % 4 == 0)
                {
                    _bpm = Math.Min(260, _bpm + 2);
                    BpmSlider.Value = _bpm;
                    UpdateMetronomeInterval();
                }
            }
            TriggerMetronomeBeat();
        }
        else if (_isRhythmRunning)
        {
            _step16 = (_step16 + 1) % 16;
            if (_step16 == 0)
                _backingBar = (_backingBar + 1) % _backingTrack.Bars.Count;
            TriggerRhythmStep();
        }
    }

    private void TriggerMetronomeBeat()
    {
        var acc = _beatAccents[_currentBeat];
        _audio.PlaySamples(SynthDsp.MetronomeClick(_clickVoice, acc));
        if (VisualFlashToggle.IsOn && acc != BeatAccent.Mute)
            BeatFlashOverlay.Opacity = acc == BeatAccent.Accent ? 0.9 : 0.45;
        RebuildBeatOrbs();
    }

    private void OnTapTempoClick(object sender, RoutedEventArgs e)
    {
        long now = Environment.TickCount64;
        _tapTicks.Add(now);
        _tapTicks.RemoveAll(t => now - t > 3500);
        if (_tapTicks.Count >= 2)
        {
            double avgMs = (_tapTicks[^1] - _tapTicks[0]) / (double)(_tapTicks.Count - 1);
            if (avgMs > 200) BpmSlider.Value = Math.Clamp(Math.Round(60000.0 / avgMs), 30, 260);
        }
    }

    private void OnBpmSliderChanged(object s, RangeBaseValueChangedEventArgs e)
    {
        if (_isInitializing) return;
        _bpm = (int)Math.Round(e.NewValue);
        BpmBigText.Text = $"{_bpm} BPM";
        TempoMarkingText.Text = _bpm < 72 ? "ADAGIO" : (_bpm < 108 ? "MODERATO" : (_bpm < 144 ? "ALLEGRO" : "VIVACE"));
        UpdateMetronomeInterval();
    }

    private void OnTimeSigChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _beatsPerBar = TimeSigCombo.SelectedIndex switch { 1 => 3, 2 => 6, 3 => 5, _ => 4 };
        _beatAccents = new BeatAccent[_beatsPerBar];
        _beatAccents[0] = BeatAccent.Accent;
        for (int i = 1; i < _beatsPerBar; i++) _beatAccents[i] = BeatAccent.Normal;
        _currentBeat = 0;
        RebuildBeatOrbs();
    }

    private void OnClickVoiceChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _clickVoice = (ClickVoice)Math.Clamp(ClickVoiceCombo.SelectedIndex, 0, 4);
    }

    private void OnRhythmToggleClick(object sender, RoutedEventArgs e)
    {
        if (_isRhythmRunning)
        {
            StopTransport();
        }
        else
        {
            StopTransport();
            _isRhythmRunning = true;
            _step16 = 0;
            _backingBar = 0;
            RhythmPlayBtn.Content = "⏹ Stop Jam";
            RhythmPlayBtn.Background = BrushCoral;
            UpdateMetronomeInterval();
            TriggerRhythmStep();
            _transportTimer.Start();
        }
    }

    private void TriggerRhythmStep()
    {
        var bars = _backingTrack.Resolve(_jamKey);
        var active = bars[_backingBar % bars.Count];
        int rootBass = 36 + (int)active.Root;
        int? bass = _step16 == 0 ? rootBass : (_step16 == 8 ? rootBass + 7 : null);
        int[]? chord = (_step16 is 0 or 6 or 10)
            ? [.. ChordLibrary.Intervals(active.Quality).Select(iv => 48 + (int)active.Root + iv)]
            : null;

        _audio.PlaySamples(SynthDsp.DrumAndBackingStep(
            _drumPattern.Kick[_step16],
            _drumPattern.Snare[_step16],
            _drumPattern.HiHat[_step16],
            _drumPattern.Perc[_step16],
            bass,
            chord));

        if (_step16 == 0) RebuildRhythmUI();
    }

    private void RebuildRhythmUI()
    {
        ProgressionBarsPanel.Children.Clear();
        var bars = _backingTrack.Resolve(_jamKey);
        foreach (var b in bars)
        {
            bool cur = _isRhythmRunning && (_backingBar % bars.Count == b.BarIndex);
            ProgressionBarsPanel.Children.Add(new Border
            {
                Background = cur ? BrushEmerald : BrushCard,
                CornerRadius = new CornerRadius(10),
                Padding = new Thickness(12, 8, 12, 8),
                Child = new TextBlock { Text = $"{b.Roman}: {b.Symbol}", Foreground = cur ? BrushDark : BrushText, FontWeight = Microsoft.UI.Text.FontWeights.Bold }
            });
        }

        StrumArrowsPanel.Children.Clear();
        foreach (string arrow in _drumPattern.StrumGuide)
        {
            StrumArrowsPanel.Children.Add(new Border
            {
                Background = BrushCard,
                CornerRadius = new CornerRadius(8),
                Padding = new Thickness(12, 6, 12, 6),
                Child = new TextBlock { Text = arrow, FontSize = 18, FontWeight = Microsoft.UI.Text.FontWeights.Bold, Foreground = BrushCyan }
            });
        }

        SequencerRowsPanel.Children.Clear();
        AddSeqRow("KICK", _drumPattern.Kick, BrushEmerald);
        AddSeqRow("SNARE", _drumPattern.Snare, BrushAmber);
        AddSeqRow("HI-HAT", _drumPattern.HiHat, BrushCyan);
        AddSeqRow("PERC", _drumPattern.Perc, BrushCoral);
    }

    private void AddSeqRow(string label, bool[] steps, SolidColorBrush brush)
    {
        var row = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 6 };
        row.Children.Add(new TextBlock { Text = label, Width = 64, VerticalAlignment = VerticalAlignment.Center, Foreground = BrushMuted });
        for (int i = 0; i < 16; i++)
        {
            int s = i;
            var btn = new Button
            {
                Width = 42,
                Height = 28,
                Background = steps[s] ? brush : BrushCard,
                CornerRadius = new CornerRadius(6)
            };
            btn.Click += (_, _) => { steps[s] = !steps[s]; RebuildRhythmUI(); };
            row.Children.Add(btn);
        }
        SequencerRowsPanel.Children.Add(row);
    }

    private void OnDrumPatternChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing || DrumPatternCombo.SelectedIndex < 0) return;
        _drumPattern = DrumPattern.Presets[DrumPatternCombo.SelectedIndex];
        BpmSlider.Value = _drumPattern.RecommendedBpm;
        RebuildRhythmUI();
    }

    private void OnBackingTrackChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing || BackingTrackCombo.SelectedIndex < 0) return;
        _backingTrack = BackingTrackPreset.All[BackingTrackCombo.SelectedIndex];
        RebuildRhythmUI();
    }

    private void OnJamKeyChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing || JamKeyCombo.SelectedIndex < 0) return;
        _jamKey = (NoteName)JamKeyCombo.SelectedIndex;
        RebuildRhythmUI();
    }

    private void StopTransport()
    {
        _isMetronomeRunning = false;
        _isRhythmRunning = false;
        _transportTimer.Stop();
        MetronomePlayBtn.Content = "▶ START METRONOME";
        MetronomePlayBtn.Background = BrushEmerald;
        RhythmPlayBtn.Content = "▶ Play Drum Beat & Jam Track";
        RhythmPlayBtn.Background = BrushEmerald;
    }

    // MARK: - Chords & Scales

    private void OnChordSelectionChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _chordRoot = (NoteName)Math.Max(0, ChordRootCombo.SelectedIndex);
        _chordQuality = (ChordQuality)Math.Max(0, ChordQualityCombo.SelectedIndex);
        DrawChordVoicings();
        var v = ChordLibrary.Voicings(_chordRoot, _chordQuality)[0];
        _audio.PlaySamples(SynthDsp.ChordStrum(v.MidiNotes(), false, 28, 44100, _a4Hz));
    }

    private void OnStrumSelectedChordClick(object s, RoutedEventArgs e)
    {
        var v = ChordLibrary.Voicings(_chordRoot, _chordQuality)[0];
        _audio.PlaySamples(SynthDsp.ChordStrum(v.MidiNotes(), false, 28, 44100, _a4Hz));
    }

    private void DrawChordVoicings()
    {
        ChordVoicingsCanvas.Children.Clear();
        var voicings = ChordLibrary.Voicings(_chordRoot, _chordQuality);
        ChordVoicingTitle.Text = $"{ChordLibrary.Symbol(_chordRoot, _chordQuality)} — {_chordRoot.Label()} {ChordLibrary.FullTitle(_chordQuality)}";

        for (int idx = 0; idx < Math.Min(2, voicings.Count); idx++)
        {
            var v = voicings[idx];
            double ox = 25 + idx * 235;
            double oy = 40;
            double gw = 175, gh = 220;
            int bf = v.BaseFret;

            var title = new TextBlock { Text = $"{v.PositionTitle} ({bf}fr)", FontSize = 12, Foreground = BrushCyan };
            Canvas.SetLeft(title, ox);
            Canvas.SetTop(title, 10);
            ChordVoicingsCanvas.Children.Add(title);

            for (int r = 0; r <= 5; r++)
                ChordVoicingsCanvas.Children.Add(new Line { X1 = ox, Y1 = oy + r * (gh / 5), X2 = ox + gw, Y2 = oy + r * (gh / 5), Stroke = BrushMuted, StrokeThickness = r == 0 && bf == 1 ? 4 : 1.3 });
            for (int st = 0; st < 6; st++)
                ChordVoicingsCanvas.Children.Add(new Line { X1 = ox + st * (gw / 5), Y1 = oy, X2 = ox + st * (gw / 5), Y2 = oy + gh, Stroke = BrushText, StrokeThickness = 1.5 });

            for (int st = 0; st < 6; st++)
            {
                int fret = v.Frets[st];
                double sx = ox + st * (gw / 5);
                if (fret > 0)
                {
                    int rel = fret - bf + 1;
                    if (rel is >= 1 and <= 5)
                    {
                        var dot = new Ellipse { Width = 20, Height = 20, Fill = BrushEmerald };
                        Canvas.SetLeft(dot, sx - 10);
                        Canvas.SetTop(dot, oy + (rel - 0.5) * (gh / 5) - 10);
                        ChordVoicingsCanvas.Children.Add(dot);
                    }
                }
            }
        }
    }

    private void RebuildReverseFinderUI()
    {
        ReverseFinderGridPanel.Children.Clear();
        ReadOnlySpan<int> std = [40, 45, 50, 55, 59, 64];
        for (int s = 5; s >= 0; s--)
        {
            int sIdx = s;
            int openMidi = std[sIdx];
            var row = new StackPanel { Orientation = Orientation.Horizontal, Spacing = 5 };

            var muteBtn = new Button
            {
                Content = _finderFrets[sIdx] < 0 ? "✕" : "○",
                Width = 42,
                Background = _finderFrets[sIdx] == 0 ? BrushEmerald : BrushCard,
                Foreground = _finderFrets[sIdx] == 0 ? BrushDark : BrushText
            };
            muteBtn.Click += (_, _) => { _finderFrets[sIdx] = _finderFrets[sIdx] < 0 ? 0 : -1; UpdateReverseFinder(); };
            row.Children.Add(muteBtn);

            for (int f = 1; f <= 7; f++)
            {
                int fret = f;
                bool sel = _finderFrets[sIdx] == fret;
                var fb = new Button
                {
                    Content = sel ? MusicMath.FromMidi(openMidi + fret).Label() : $"{fret}",
                    Width = 46,
                    Background = sel ? BrushEmerald : BrushCard,
                    Foreground = sel ? BrushDark : BrushText
                };
                fb.Click += (_, _) =>
                {
                    _finderFrets[sIdx] = sel ? 0 : fret;
                    _audio.PlaySamples(SynthDsp.GuitarPluck(MusicMath.FrequencyForMidi(openMidi + Math.Max(0, _finderFrets[sIdx]), _a4Hz), 1.4));
                    UpdateReverseFinder();
                };
                row.Children.Add(fb);
            }
            ReverseFinderGridPanel.Children.Add(row);
        }
    }

    private void UpdateReverseFinder()
    {
        RebuildReverseFinderUI();
        var matches = ChordLibrary.IdentifyChords(_finderFrets);
        ReverseChordMatchText.Text = matches.Count == 0
            ? "Select at least 2 notes to identify chord"
            : $"Detected: {string.Join("  ·  ", matches.Take(3).Select(m => $"{m.Symbol} ({m.Subtitle})"))}";
    }

    private void OnStrumCustomFinderClick(object s, RoutedEventArgs e)
    {
        ReadOnlySpan<int> std = [40, 45, 50, 55, 59, 64];
        var notes = new List<int>();
        for (int i = 0; i < 6; i++) if (_finderFrets[i] >= 0) notes.Add(std[i] + _finderFrets[i]);
        _audio.PlaySamples(SynthDsp.ChordStrum([.. notes], false, 28, 44100, _a4Hz));
    }

    private void OnScaleSelectionChanged(object s, SelectionChangedEventArgs e)
    {
        if (_isInitializing) return;
        _scaleRoot = (NoteName)Math.Max(0, ScaleRootCombo.SelectedIndex);
        _scaleType = ScaleType.All[Math.Max(0, ScaleTypeCombo.SelectedIndex)];
        DrawScaleFretboard();
    }

    private void OnScaleIntervalsToggled(object s, RoutedEventArgs e)
    {
        if (_isInitializing) return;
        _showIntervals = ScaleIntervalsToggle.IsOn;
        DrawScaleFretboard();
    }

    private void OnPlayScaleRunClick(object s, RoutedEventArgs e)
    {
        int baseMidi = 48 + (int)_scaleRoot;
        int[] run = [.. _scaleType.Intervals.Select(i => baseMidi + i), baseMidi + 12];
        _audio.PlaySamples(SynthDsp.ChordStrum(run, false, 165, 44100, _a4Hz));
    }

    private void DrawScaleFretboard()
    {
        ScaleFretboardCanvas.Children.Clear();
        ScaleHeaderText.Text = $"{_scaleRoot.Label()} {_scaleType.Name} — {_scaleType.Mood}";
        ReadOnlySpan<int> std = [40, 45, 50, 55, 59, 64];
        const double cellW = 64, rowH = 44;

        for (int r = 0; r < 6; r++)
        {
            int sIdx = 5 - r;
            double y = 24 + r * rowH;
            ScaleFretboardCanvas.Children.Add(new Line { X1 = 20, Y1 = y, X2 = 20 + 15 * cellW, Y2 = y, Stroke = BrushMuted, StrokeThickness = 1.6 });

            for (int fret = 0; fret <= 15; fret++)
            {
                double x = 20 + fret * cellW;
                if (r == 0 && fret > 0)
                    ScaleFretboardCanvas.Children.Add(new Line { X1 = x, Y1 = 16, X2 = x, Y2 = 24 + 5 * rowH + 8, Stroke = BrushCard, StrokeThickness = 2 });

                int midi = std[sIdx] + fret;
                string? deg = ScaleLibrary.DegreeLabel(midi, _scaleRoot, _scaleType);
                if (deg is not null)
                {
                    bool isRoot = (midi % 12) == (int)_scaleRoot;
                    var btn = new Button
                    {
                        Content = _showIntervals ? deg : MusicMath.FromMidi(midi).Label(),
                        Width = 34,
                        Height = 30,
                        Padding = new Thickness(0),
                        CornerRadius = new CornerRadius(15),
                        Background = isRoot ? BrushEmerald : BrushCyan,
                        Foreground = BrushDark,
                        FontSize = 11,
                        FontWeight = Microsoft.UI.Text.FontWeights.Bold
                    };
                    int capturedMidi = midi;
                    btn.Click += (_, _) => _audio.PlaySamples(SynthDsp.GuitarPluck(MusicMath.FrequencyForMidi(capturedMidi, _a4Hz), 1.5));
                    Canvas.SetLeft(btn, x + 8);
                    Canvas.SetTop(btn, y - 15);
                    ScaleFretboardCanvas.Children.Add(btn);
                }
            }
        }
    }
}
