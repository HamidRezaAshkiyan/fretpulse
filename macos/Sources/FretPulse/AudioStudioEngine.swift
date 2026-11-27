import AVFoundation
import Foundation
import FretPulseCore
import Observation

@MainActor
@Observable
public final class AudioStudioEngine {
    // MARK: - Navigation
    public enum StudioTab: String, CaseIterable, Identifiable {
        case tuner = "Tuner"
        case metronome = "Metronome"
        case rhythm = "Rhythm & Jam"
        case chords = "Chords"
        case scales = "Scales"

        public var id: String { rawValue }

        public var icon: String {
            switch self {
            case .tuner: "tuningfork"
            case .metronome: "metronome.fill"
            case .rhythm: "waveform.path.ecg"
            case .chords: "guitars.fill"
            case .scales: "slider.horizontal.below.square.and.square.filled"
            }
        }
    }

    public var activeTab: StudioTab = .tuner

    // MARK: - Tuner State
    public var tunerMode: TunerMode = .auto
    public var selectedTuning: TuningPreset = TuningPreset.all[0] {
        didSet {
            headstockStyle = selectedTuning.defaultHeadstock
            if let locked = lockedStringIndex, locked >= selectedTuning.strings.count {
                lockedStringIndex = nil
            }
        }
    }
    public var headstockStyle: HeadstockStyle = .threeByThree
    public var a4ReferenceHz: Double = 440.0
    public var lockedStringIndex: Int? = nil
    public var repeatManualPluck: Bool = false

    public var isMicListening: Bool = false
    public var micStatusMessage: String = "Mic Ready"
    public var liveReading: PitchReading? = nil
    public var matchedString: StringMatchResult? = nil
    public var smoothedCents: Double = 0.0
    public var strobePhase: Double = 0.0
    public var vibratingStringIndex: Int? = nil
    public var vibrationEnergy: Double = 0.0
    public var isDemoSweeping: Bool = false

    // MARK: - Metronome State
    public var bpm: Int = 110 {
        didSet {
            let clamped = max(25, min(280, bpm))
            if bpm != clamped { bpm = clamped }
        }
    }
    public var timeSignature: TimeSignature = .fourFour {
        didSet {
            beatAccents = timeSignature.defaultAccents
            currentBeat = 0
        }
    }
    public var subdivision: Subdivision = .quarter
    public var clickVoice: ClickVoice = .woodblock
    public var beatAccents: [BeatAccent] = TimeSignature.fourFour.defaultAccents
    public var visualFlashEnabled: Bool = true
    public var speedTrainerEnabled: Bool = false
    public var speedTrainerStepBpm: Int = 2
    public var speedTrainerEveryBars: Int = 4

    public var isMetronomePlaying: Bool = false
    public var currentBeat: Int = 0
    public var currentSubPulse: Int = 0
    public var flashIntensity: Double = 0.0
    public var pendulumAngle: Double = 0.0 // -1.0 ... +1.0
    private var completedBars: Int = 0
    private var tapTimestamps: [TimeInterval] = []

    // MARK: - Rhythm & Backing Track State
    public var selectedDrumPattern: DrumPattern = DrumPattern.presets[0]
    public var selectedBackingTrack: BackingTrackPreset = BackingTrackPreset.all[0]
    public var jamKey: NoteName = .a
    public var backingBassEnabled: Bool = true
    public var backingChordsEnabled: Bool = true
    public var isRhythmPlaying: Bool = false
    public var currentStep16: Int = 0
    public var currentBackingBar: Int = 0

    // MARK: - Chords & Scales Browser State
    public var chordRoot: NoteName = .c
    public var chordQuality: ChordQuality = .major
    public var chordMode: Int = 0
    public var customFrets: [Int] = [-1, 3, 2, 0, 1, 0]

    public var scaleRoot: NoteName = .a
    public var selectedScale: ScaleType = ScaleType.all[2]
    public var showIntervals: Bool = false
    public var selectedBox: Int = 0
    public var finderNotes: Set<Int> = [9, 0, 2, 4, 7]

    // MARK: - Audio Graph
    private let outputEngine = AVAudioEngine()
    private var playerPool: [AVAudioPlayerNode] = []
    private var nextPlayerIndex: Int = 0
    private let synthFormat = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1)!
    private var micEngine: AVAudioEngine?

    private var animationTimer: Timer?
    private var schedulerTimer: Timer?
    private var manualLoopTimer: Timer?
    private var demoTimer: Timer?
    private var demoStep: Int = 0
    private var nextTickDeadline: TimeInterval = 0
    private var metronomePulseCounter: Int = 0

    public init() {
        setupOutputEngine()
        startAnimationLoop()
    }

    private func setupOutputEngine() {
        for _ in 0..<6 {
            let node = AVAudioPlayerNode()
            outputEngine.attach(node)
            outputEngine.connect(node, to: outputEngine.mainMixerNode, format: synthFormat)
            playerPool.append(node)
        }
        outputEngine.mainMixerNode.outputVolume = 0.9
        do {
            try outputEngine.start()
        } catch {
            micStatusMessage = "Audio Output Idle"
        }
    }

    private func playSamples(_ samples: [Float]) {
        guard !samples.isEmpty else { return }
        if !outputEngine.isRunning {
            try? outputEngine.start()
        }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: synthFormat, frameCapacity: AVAudioFrameCount(samples.count)) else {
            return
        }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let dst = buffer.floatChannelData?[0] {
            samples.withUnsafeBufferPointer { src in
                if let base = src.baseAddress {
                    dst.update(from: base, count: samples.count)
                }
            }
        }
        let node = playerPool[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % playerPool.count
        node.stop()
        node.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        node.play()
    }

    // MARK: - Smooth 60 FPS Visual Physics Loop
    private func startAnimationLoop() {
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.stepVisualAnimations(dt: 1.0 / 60.0)
            }
        }
    }

    private func stepVisualAnimations(dt: Double) {
        if vibrationEnergy > 0.004 {
            vibrationEnergy *= 0.945
        } else {
            vibrationEnergy = 0
            if !isMicListening && !isDemoSweeping && tunerMode == .auto {
                vibratingStringIndex = nil
            }
        }

        if flashIntensity > 0.01 {
            flashIntensity *= 0.86
        } else {
            flashIntensity = 0
        }

        let targetCents: Double
        if tunerMode == .pro {
            targetCents = liveReading?.chromaticCents ?? 0.0
        } else {
            targetCents = matchedString?.centsOffset ?? 0.0
        }
        smoothedCents += (targetCents - smoothedCents) * 0.22

        if liveReading != nil {
            // Strobe drifts left when flat, right when sharp, freezes solid when in-tune!
            strobePhase += smoothedCents * dt * 0.28
        }

        if isMetronomePlaying {
            let secPerBeat = 60.0 / Double(max(25, bpm))
            let now = ProcessInfo.processInfo.systemUptime
            let rem = max(0.0, min(secPerBeat, nextTickDeadline - now))
            let progress = 1.0 - (rem / secPerBeat)
            let dir = (currentBeat % 2 == 0) ? 1.0 : -1.0
            pendulumAngle = sin((progress - 0.5) * .pi) * dir
        } else {
            pendulumAngle *= 0.85
        }
    }

    // MARK: - Tuner Controls & Microphone Capture

    public func toggleMicrophone() {
        if isMicListening {
            stopMicrophone()
        } else {
            startMicrophone()
        }
    }

    public func startMicrophone() {
        stopDemoSweep()
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            engageMicTap()
        case .notDetermined:
            micStatusMessage = "Requesting Mic Permission..."
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if granted {
                        self.engageMicTap()
                    } else {
                        self.micStatusMessage = "Mic Permission Denied — Use Demo or Manual Pluck"
                    }
                }
            }
        default:
            micStatusMessage = "Enable Microphone in System Settings > Privacy"
        }
    }

    private func engageMicTap() {
        stopMicrophone()
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let hwFormat = input.inputFormat(forBus: 0)
        guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else {
            micStatusMessage = "No Audio Input Device Detected"
            return
        }

        let sr = hwFormat.sampleRate
        input.installTap(onBus: 0, bufferSize: 4096, format: hwFormat) { [weak self] buffer, _ in
            guard let ch = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            let samples = Array(UnsafeBufferPointer(start: ch, count: n))
            Task { @MainActor [weak self] in
                guard let self, self.isMicListening else { return }
                let reading = PitchDetector.detect(samples: samples, sampleRate: sr, a4Hz: self.a4ReferenceHz)
                self.ingestPitchReading(reading)
            }
        }

        do {
            try engine.start()
            micEngine = engine
            isMicListening = true
            micStatusMessage = "Listening Live (\(Int(sr)) Hz)"
        } catch {
            micStatusMessage = "Mic Unavailable (\(error.localizedDescription))"
        }
    }

    public func stopMicrophone() {
        if let engine = micEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        micEngine = nil
        isMicListening = false
        micStatusMessage = "Mic Ready"
    }

    private func ingestPitchReading(_ reading: PitchReading?) {
        guard let reading else { return }
        liveReading = reading
        let effectiveLock = (tunerMode == .manual) ? lockedStringIndex : lockedStringIndex
        if let match = PitchDetector.matchString(
            frequency: reading.frequency,
            tuning: selectedTuning,
            lockedStringIndex: effectiveLock,
            a4Hz: a4HzReferenceSafe
        ) {
            matchedString = match
            vibratingStringIndex = match.string.index
            vibrationEnergy = max(vibrationEnergy, min(1.0, reading.rmsLevel * 1.15 + 0.35))
        }
    }

    private var a4HzReferenceSafe: Double {
        max(415.0, min(465.0, a4ReferenceHz))
    }

    /// Plucks a string in Manual or Auto preview mode and animates its headstock vibration.
    public func pluckTuningString(index: Int) {
        guard selectedTuning.strings.indices.contains(index) else { return }
        let spec = selectedTuning.strings[index]
        if tunerMode == .manual {
            lockedStringIndex = index
        }
        vibratingStringIndex = index
        vibrationEnergy = 1.0
        let freq = spec.frequency(a4Hz: a4HzReferenceSafe)
        let pcm = SynthDSP.guitarPluck(frequency: freq, duration: 2.2)
        playSamples(pcm)

        let reading = PitchReading(
            frequency: freq,
            confidence: 0.99,
            rmsLevel: 0.85,
            nearestMidi: spec.midi,
            nearestNote: NoteName.from(midi: spec.midi),
            octave: MusicMath.octave(forMidi: spec.midi),
            chromaticCents: 0.0
        )
        liveReading = reading
        matchedString = StringMatchResult(string: spec, targetFrequency: freq, centsOffset: 0.0)

        manualLoopTimer?.invalidate()
        if repeatManualPluck && tunerMode == .manual {
            manualLoopTimer = Timer.scheduledTimer(withTimeInterval: 2.1, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.repeatManualPluck, self.tunerMode == .manual else {
                        self?.manualLoopTimer?.invalidate()
                        return
                    }
                    self.pluckTuningString(index: index)
                }
            }
        }
    }

    /// Interactive animated pitch sweep so users can preview Auto-Detect + Strobe + Snap-to-Green without a guitar in hand.
    public func runInteractiveTuningDemo(stringIndex: Int? = nil) {
        stopMicrophone()
        stopDemoSweep()
        isDemoSweeping = true
        let idx = stringIndex ?? Int.random(in: 0..<selectedTuning.strings.count)
        let spec = selectedTuning.strings[idx]
        let targetHz = spec.frequency(a4Hz: a4HzReferenceSafe)
        let startCents: Double = Bool.random() ? -26.0 : 24.0

        playSamples(SynthDSP.guitarPluck(frequency: targetHz * pow(2.0, startCents / 1200.0), duration: 1.7))

        demoStep = 0
        let totalSteps = 85
        demoTimer = Timer.scheduledTimer(withTimeInterval: 0.035, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.demoStep += 1
                let progress = min(1.0, Double(self.demoStep) / Double(totalSteps))
                // Smooth critically-damped glide into 0.0 cents!
                let eased = 1.0 - pow(1.0 - progress, 3.0)
                let currentCents = startCents * (1.0 - eased)
                let currentHz = targetHz * pow(2.0, currentCents / 1200.0)

                let reading = PitchReading(
                    frequency: currentHz,
                    confidence: 0.97,
                    rmsLevel: 0.78,
                    nearestMidi: spec.midi,
                    nearestNote: NoteName.from(midi: spec.midi),
                    octave: MusicMath.octave(forMidi: spec.midi),
                    chromaticCents: currentCents
                )
                self.ingestPitchReading(reading)

                if self.demoStep == totalSteps - 6 {
                    // Rewarding in-tune resonant pluck!
                    self.playSamples(SynthDSP.guitarPluck(frequency: targetHz, duration: 2.0))
                }
                if self.demoStep >= totalSteps {
                    self.stopDemoSweep()
                }
            }
        }
    }

    public func stopDemoSweep() {
        demoTimer?.invalidate()
        demoTimer = nil
        isDemoSweeping = false
    }

    // MARK: - Metronome Transport

    public func toggleMetronome() {
        if isMetronomePlaying {
            stopTransport()
        } else {
            startMetronome()
        }
    }

    public func startMetronome() {
        stopTransport()
        isMetronomePlaying = true
        currentBeat = 0
        currentSubPulse = 0
        completedBars = 0
        metronomePulseCounter = 0
        triggerMetronomePulse()
        scheduleNextMetronomePulse()
    }

    private func scheduleNextMetronomePulse() {
        guard isMetronomePlaying else { return }
        let secPerBeat = 60.0 / Double(max(25, bpm))
        let pulses = subdivision.pulsesPerBeat
        var interval = secPerBeat / Double(pulses)
        if subdivision == .swing {
            interval = (currentSubPulse == 0) ? secPerBeat * 0.66 : secPerBeat * 0.34
        }
        nextTickDeadline = ProcessInfo.processInfo.systemUptime + interval
        schedulerTimer?.invalidate()
        schedulerTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isMetronomePlaying else { return }
                self.advanceMetronomePulse()
                self.scheduleNextMetronomePulse()
            }
        }
    }

    private func advanceMetronomePulse() {
        let pulses = subdivision.pulsesPerBeat
        currentSubPulse += 1
        if currentSubPulse >= pulses {
            currentSubPulse = 0
            currentBeat += 1
            if currentBeat >= timeSignature.beatsPerBar {
                currentBeat = 0
                completedBars += 1
                if speedTrainerEnabled && completedBars % max(1, speedTrainerEveryBars) == 0 {
                    bpm = min(280, bpm + speedTrainerStepBpm)
                }
            }
        }
        triggerMetronomePulse()
    }

    private func triggerMetronomePulse() {
        let isMainBeat = (currentSubPulse == 0)
        let accent: BeatAccent
        if isMainBeat {
            accent = beatAccents.indices.contains(currentBeat) ? beatAccents[currentBeat] : .normal
            if visualFlashEnabled && accent != .mute {
                flashIntensity = (accent == .accent) ? 1.0 : 0.55
            }
        } else {
            accent = .ghost
        }
        let click = SynthDSP.metronomeClick(voice: clickVoice, accent: accent)
        playSamples(click)
    }

    public func registerTapTempo() {
        let now = ProcessInfo.processInfo.systemUptime
        tapTimestamps.append(now)
        tapTimestamps = tapTimestamps.filter { now - $0 < 3.5 }
        guard tapTimestamps.count >= 2 else { return }
        var intervals: [Double] = []
        for i in 1..<tapTimestamps.count {
            intervals.append(tapTimestamps[i] - tapTimestamps[i - 1])
        }
        let avg = intervals.reduce(0, +) / Double(intervals.count)
        if avg > 0.18 {
            bpm = max(30, min(260, Int((60.0 / avg).rounded())))
        }
    }

    // MARK: - Rhythm Drum Beats & Play-Along Backing Jam Transport

    public func toggleRhythmJam() {
        if isRhythmPlaying {
            stopTransport()
        } else {
            startRhythmJam()
        }
    }

    public func startRhythmJam() {
        stopTransport()
        isRhythmPlaying = true
        currentStep16 = 0
        currentBackingBar = 0
        triggerRhythmStep()
        scheduleNextRhythmStep()
    }

    private func scheduleNextRhythmStep() {
        guard isRhythmPlaying else { return }
        let secPerBeat = 60.0 / Double(max(25, bpm))
        let base16th = secPerBeat / 4.0
        let swing = selectedDrumPattern.swingAmount * 0.35
        let interval = (currentStep16 % 2 == 0) ? base16th * (1.0 + swing) : base16th * (1.0 - swing)
        schedulerTimer?.invalidate()
        schedulerTimer = Timer.scheduledTimer(withTimeInterval: max(0.04, interval), repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRhythmPlaying else { return }
                self.currentStep16 += 1
                if self.currentStep16 >= 16 {
                    self.currentStep16 = 0
                    self.currentBackingBar = (self.currentBackingBar + 1) % max(1, self.selectedBackingTrack.bars.count)
                }
                self.triggerRhythmStep()
                self.scheduleNextRhythmStep()
            }
        }
    }

    private func triggerRhythmStep() {
        let s = currentStep16
        let p = selectedDrumPattern
        let k = p.kick.indices.contains(s) ? p.kick[s] : false
        let sn = p.snare.indices.contains(s) ? p.snare[s] : false
        let hh = p.hiHat.indices.contains(s) ? p.hiHat[s] : false
        let pc = p.perc.indices.contains(s) ? p.perc[s] : false

        if s % 4 == 0 {
            flashIntensity = (s == 0) ? 0.9 : 0.42
        }

        let resolved = selectedBackingTrack.resolvedChords(in: jamKey)
        let activeBar = resolved[currentBackingBar % resolved.count]
        let rootMidiBass = 36 + activeBar.root.rawValue // C2..B2 range

        var bassNote: Int? = nil
        if backingBassEnabled {
            if s == 0 {
                bassNote = rootMidiBass
            } else if s == 8 {
                bassNote = rootMidiBass + 7 // fifth on beat 3
            } else if s == 14 {
                bassNote = rootMidiBass + (activeBar.quality == .minor || activeBar.quality == .min7 ? 3 : 4)
            }
        }

        var chordNotes: [Int]? = nil
        if backingChordsEnabled && (s == 0 || s == 6 || s == 10) {
            let base = 48 + activeBar.root.rawValue
            chordNotes = activeBar.quality.intervals.map { base + $0 }
        }

        let pcm = SynthDSP.drumAndBackingStep(
            kick: k,
            snare: sn,
            hiHat: hh,
            perc: pc,
            bassMidi: bassNote,
            chordMidis: chordNotes
        )
        playSamples(pcm)
    }

    public func stopTransport() {
        isMetronomePlaying = false
        isRhythmPlaying = false
        schedulerTimer?.invalidate()
        schedulerTimer = nil
    }

    // MARK: - Chord & Scale Previews

    public func playChord(midiNotes: [Int], upstroke: Bool = false, arpeggio: Bool = false) {
        let spread = arpeggio ? 115.0 : 28.0
        let pcm = SynthDSP.chordStrum(midiNotes: midiNotes, upstroke: upstroke, spreadMs: spread, a4Hz: a4HzReferenceSafe)
        playSamples(pcm)
    }

    public func playSingleMidiNote(_ midi: Int) {
        let freq = MusicMath.frequency(forMidi: Double(midi), a4Hz: a4HzReferenceSafe)
        playSamples(SynthDSP.guitarPluck(frequency: freq, duration: 1.6))
    }

    public func playScaleRun(root: NoteName, scale: ScaleType) {
        let baseMidi = 48 + root.rawValue
        let ascending = scale.intervals.map { baseMidi + $0 } + [baseMidi + 12]
        let pcm = SynthDSP.chordStrum(midiNotes: ascending, upstroke: false, spreadMs: 165.0, duration: 1.4, a4Hz: a4HzReferenceSafe)
        playSamples(pcm)
    }
}
