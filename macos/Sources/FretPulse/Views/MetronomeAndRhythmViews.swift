import FretPulseCore
import SwiftUI

struct MetronomeStudioView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        HStack(spacing: 22) {
            // LEFT: Visual Animated Pendulum + Beat Accent Orbs
            VStack(spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(TempoMarkings.title(for: studio.bpm).uppercased())
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(StudioPalette.emerald)
                        Text("\(studio.bpm) BPM")
                            .font(.system(size: 54, weight: .black, design: .rounded))
                            .foregroundStyle(StudioPalette.textPrimary)
                    }
                    Spacer()
                    Button {
                        studio.registerTapTempo()
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "hand.tap.fill")
                                .font(.system(size: 18))
                            Text("TAP TEMPO")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(StudioPalette.bgCard))
                        .foregroundStyle(StudioPalette.cyan)
                    }
                    .buttonStyle(.plain)
                }

                // Smooth 60 FPS Pendulum Visualizer
                Canvas { ctx, size in
                    let pivot = CGPoint(x: size.width * 0.5, y: size.height * 0.88)
                    let armLen = min(size.width * 0.42, size.height * 0.75)

                    // Swing Arc Guide
                    var arc = Path()
                    arc.addArc(center: pivot, radius: armLen, startAngle: .degrees(-132), endAngle: .degrees(-48), clockwise: false)
                    ctx.stroke(arc, with: .color(Color.white.opacity(0.12)), style: StrokeStyle(lineWidth: 5, lineCap: .round))

                    // Center marker
                    let topMid = CGPoint(x: pivot.x, y: pivot.y - armLen)
                    ctx.fill(Path(ellipseIn: CGRect(x: topMid.x - 5, y: topMid.y - 5, width: 10, height: 10)), with: .color(StudioPalette.emerald))

                    // Swinging rod + sliding weight
                    let maxAngle = 0.68 // radians
                    let theta = -Double.pi * 0.5 + studio.pendulumAngle * maxAngle
                    let tip = CGPoint(x: pivot.x + CGFloat(cos(theta)) * armLen, y: pivot.y + CGFloat(sin(theta)) * armLen)
                    var rod = Path()
                    rod.move(to: pivot)
                    rod.addLine(to: tip)
                    ctx.stroke(rod, with: .color(StudioPalette.emerald), style: StrokeStyle(lineWidth: 5, lineCap: .round))

                    let weightFrac = 0.35 + (Double(studio.bpm - 25) / 255.0) * 0.45
                    let weightPt = CGPoint(
                        x: pivot.x + CGFloat(cos(theta)) * armLen * CGFloat(weightFrac),
                        y: pivot.y + CGFloat(sin(theta)) * armLen * CGFloat(weightFrac)
                    )
                    ctx.fill(Path(ellipseIn: CGRect(x: weightPt.x - 15, y: weightPt.y - 15, width: 30, height: 30)), with: .color(StudioPalette.cyan))
                    ctx.fill(Path(ellipseIn: CGRect(x: pivot.x - 10, y: pivot.y - 10, width: 20, height: 20)), with: .color(Color.white))
                }
                .frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.black.opacity(0.26)))

                // Interactive Beat Accent Orbs (click to cycle Accent -> Normal -> Ghost -> Mute)
                VStack(spacing: 8) {
                    Text("Click any beat orb to customize accents (Accent · Normal · Soft · Mute)")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(StudioPalette.textMuted)
                    HStack(spacing: 12) {
                        ForEach(0..<studio.beatAccents.count, id: \.self) { idx in
                            let accent = studio.beatAccents[idx]
                            let isCurrent = studio.isMetronomePlaying && studio.currentBeat == idx
                            Button {
                                studio.beatAccents[idx] = accent.next()
                            } label: {
                                VStack(spacing: 5) {
                                    ZStack {
                                        Circle()
                                            .fill(beatColor(accent: accent, active: isCurrent))
                                            .frame(width: isCurrent ? 52 : 44, height: isCurrent ? 52 : 44)
                                            .shadow(color: isCurrent ? StudioPalette.emerald.opacity(0.6) : .clear, radius: 12)
                                        Text("\(idx + 1)")
                                            .font(.system(size: 17, weight: .black, design: .rounded))
                                            .foregroundStyle(isCurrent ? Color.black : StudioPalette.textPrimary)
                                    }
                                    Text(accent.label)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(StudioPalette.textMuted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(22)
            .background(RoundedRectangle(cornerRadius: 22).fill(StudioPalette.bgPanel))

            // RIGHT: Tempo Slider, Time Signature, Subdivision, Click Voice & Speed Trainer
            VStack(alignment: .leading, spacing: 18) {
                Button {
                    studio.toggleMetronome()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: studio.isMetronomePlaying ? "stop.fill" : "play.fill")
                            .font(.system(size: 20, weight: .bold))
                        Text(studio.isMetronomePlaying ? "STOP METRONOME" : "START METRONOME")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(studio.isMetronomePlaying ? StudioPalette.coral : StudioPalette.emerald)
                    )
                    .foregroundStyle(studio.isMetronomePlaying ? Color.white : Color.black)
                }
                .buttonStyle(.plain)

                // Tempo Fine Controls
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Tempo Slider")
                            .font(.system(size: 13, weight: .bold))
                        Spacer()
                        HStack(spacing: 8) {
                            ForEach([-5, -1, 1, 5], id: \.self) { delta in
                                Button(delta > 0 ? "+\(delta)" : "\(delta)") {
                                    studio.bpm += delta
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                    Slider(
                        value: Binding(
                            get: { Double(studio.bpm) },
                            set: { studio.bpm = Int($0.rounded()) }
                        ),
                        in: 30...260
                    )
                    .tint(StudioPalette.emerald)
                }

                Divider().overlay(Color.white.opacity(0.08))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Time Signature")
                        .font(.system(size: 13, weight: .bold))
                    HStack(spacing: 8) {
                        ForEach(TimeSignature.allCases) { sig in
                            let sel = studio.timeSignature == sig
                            Button(sig.rawValue) {
                                studio.timeSignature = sig
                            }
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(RoundedRectangle(cornerRadius: 10).fill(sel ? StudioPalette.emerald : StudioPalette.bgCard))
                            .foregroundStyle(sel ? Color.black : StudioPalette.textPrimary)
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Subdivision")
                            .font(.system(size: 13, weight: .bold))
                        Picker("Subdivision", selection: $studio.subdivision) {
                            ForEach(Subdivision.allCases) { sub in
                                Text(sub.rawValue).tag(sub)
                            }
                        }
                        .labelsHidden()
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sound Voice")
                            .font(.system(size: 13, weight: .bold))
                        Picker("Voice", selection: $studio.clickVoice) {
                            ForEach(ClickVoice.allCases) { v in
                                Text(v.rawValue).tag(v)
                            }
                        }
                        .labelsHidden()
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                Toggle("Visual Downbeat Screen Flash", isOn: $studio.visualFlashEnabled)
                    .font(.system(size: 13, weight: .semibold))

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Speed Trainer (Auto-Accelerate Warmup)", isOn: $studio.speedTrainerEnabled)
                        .font(.system(size: 13, weight: .semibold))
                    if studio.speedTrainerEnabled {
                        HStack {
                            Stepper("+\(studio.speedTrainerStepBpm) BPM", value: $studio.speedTrainerStepBpm, in: 1...10)
                            Spacer()
                            Stepper("Every \(studio.speedTrainerEveryBars) bars", value: $studio.speedTrainerEveryBars, in: 1...16)
                        }
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(StudioPalette.cyan)
                    }
                }

                Spacer()
            }
            .padding(22)
            .frame(width: 430)
            .background(RoundedRectangle(cornerRadius: 22).fill(StudioPalette.bgPanel))
        }
        .padding(20)
    }

    private func beatColor(accent: BeatAccent, active: Bool) -> Color {
        if active {
            return accent == .accent ? StudioPalette.emerald : StudioPalette.cyan
        }
        return switch accent {
        case .accent: StudioPalette.emerald.opacity(0.32)
        case .normal: StudioPalette.bgCard
        case .ghost: StudioPalette.bgCard.opacity(0.55)
        case .mute: Color.white.opacity(0.06)
        }
    }
}

// MARK: - Rhythm Section: Drum Machine + Play-Along Backing Jam Tracks

struct RhythmJamView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        let resolvedBars = studio.selectedBackingTrack.resolvedChords(in: studio.jamKey)
        let activeChord = resolvedBars[studio.currentBackingBar % resolvedBars.count]

        VStack(spacing: 16) {
            // Top Transport + Groove & Backing Track Selector Bar
            HStack(spacing: 14) {
                Button {
                    studio.toggleRhythmJam()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: studio.isRhythmPlaying ? "stop.fill" : "play.fill")
                        Text(studio.isRhythmPlaying ? "Stop Jam" : "Play Rhythm & Track")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: 13).fill(studio.isRhythmPlaying ? StudioPalette.coral : StudioPalette.emerald))
                    .foregroundStyle(studio.isRhythmPlaying ? Color.white : Color.black)
                }
                .buttonStyle(.plain)

                Picker("Drum Beat", selection: Binding(
                    get: { studio.selectedDrumPattern.id },
                    set: { id in
                        if let found = DrumPattern.presets.first(where: { $0.id == id }) {
                            studio.selectedDrumPattern = found
                            studio.bpm = found.recommendedBpm
                        }
                    }
                )) {
                    ForEach(DrumPattern.presets) { pat in
                        Text("\(pat.name) (\(pat.genre))").tag(pat.id)
                    }
                }
                .frame(width: 265)

                Picker("Jam Track", selection: Binding(
                    get: { studio.selectedBackingTrack.id },
                    set: { id in
                        if let track = BackingTrackPreset.all.first(where: { $0.id == id }) {
                            studio.selectedBackingTrack = track
                            studio.currentBackingBar = 0
                            if let pat = DrumPattern.presets.first(where: { $0.id == track.defaultPatternId }) {
                                studio.selectedDrumPattern = pat
                                studio.bpm = pat.recommendedBpm
                            }
                        }
                    }
                )) {
                    ForEach(BackingTrackPreset.all) { t in
                        Text(t.name).tag(t.id)
                    }
                }
                .frame(width: 280)

                Picker("Key", selection: $studio.jamKey) {
                    ForEach(NoteName.allCases) { n in
                        Text("Key of \(n.sharpLabel)").tag(n)
                    }
                }
                .frame(width: 130)

                Spacer()

                HStack(spacing: 8) {
                    Text("\(studio.bpm) BPM")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(StudioPalette.emerald)
                    Stepper("", value: $studio.bpm, in: 40...220, step: 2)
                        .labelsHidden()
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(StudioPalette.bgPanel))

            HStack(spacing: 18) {
                // LEFT: Live Backing Chord Progression + Interactive 16-Step Drum Grid
                VStack(alignment: .leading, spacing: 16) {
                    // Progression Timeline
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(studio.selectedBackingTrack.name)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Text("· \(studio.selectedBackingTrack.subtitle)")
                                .font(.system(size: 12))
                                .foregroundStyle(StudioPalette.textMuted)
                            Spacer()
                            Toggle("Bassline", isOn: $studio.backingBassEnabled)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 12, weight: .semibold))
                            Toggle("Chord Comp", isOn: $studio.backingChordsEnabled)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 12, weight: .semibold))
                        }

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: min(6, resolvedBars.count)), spacing: 8) {
                            ForEach(resolvedBars, id: \.barIndex) { item in
                                let isActiveBar = studio.isRhythmPlaying && (studio.currentBackingBar % resolvedBars.count == item.barIndex)
                                Button {
                                    studio.currentBackingBar = item.barIndex
                                    let voicing = ChordLibrary.voicings(for: item.root, quality: item.quality)[0]
                                    studio.playChord(midiNotes: voicing.midiNotes())
                                } label: {
                                    VStack(spacing: 3) {
                                        Text("Bar \(item.barIndex + 1) · \(item.roman)")
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(isActiveBar ? Color.black.opacity(0.75) : StudioPalette.textMuted)
                                        Text(item.symbol)
                                            .font(.system(size: 20, weight: .black, design: .rounded))
                                            .foregroundStyle(isActiveBar ? Color.black : StudioPalette.textPrimary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(isActiveBar ? StudioPalette.emerald : StudioPalette.bgCard)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    // Strumming Pattern Coach
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Strumming Groove Guide (8th-Note Feel)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(StudioPalette.textMuted)
                        HStack(spacing: 8) {
                            ForEach(0..<8, id: \.self) { idx in
                                let arrow = studio.selectedDrumPattern.strumGuide[idx]
                                let active8th = studio.isRhythmPlaying && (studio.currentStep16 / 2 == idx)
                                VStack(spacing: 2) {
                                    Text(arrow)
                                        .font(.system(size: 20, weight: .black, design: .rounded))
                                        .foregroundStyle(active8th ? StudioPalette.emerald : StudioPalette.textPrimary)
                                    Text(idx % 2 == 0 ? "\(idx / 2 + 1)" : "&")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(StudioPalette.textMuted)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(active8th ? StudioPalette.emerald.opacity(0.20) : Color.black.opacity(0.25))
                                )
                            }
                        }
                    }

                    // 16-Step Editable Drum Matrix
                    VStack(alignment: .leading, spacing: 8) {
                        Text("16-Step Drum Sequencer (Click cells to customize groove live)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(StudioPalette.textMuted)

                        drumRow(label: "KICK", color: StudioPalette.emerald, steps: $studio.selectedDrumPattern.kick)
                        drumRow(label: "SNARE", color: StudioPalette.amber, steps: $studio.selectedDrumPattern.snare)
                        drumRow(label: "HI-HAT", color: StudioPalette.cyan, steps: $studio.selectedDrumPattern.hiHat)
                        drumRow(label: "PERC", color: StudioPalette.coral, steps: $studio.selectedDrumPattern.perc)
                    }
                    Spacer(minLength: 0)
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))

                // RIGHT: Live Active Chord Voicing Card
                VStack(spacing: 12) {
                    Text("ACTIVE BAR CHORD")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(StudioPalette.emerald)
                    Text(activeChord.symbol)
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(StudioPalette.textPrimary)
                    Text("\(activeChord.root.sharpLabel) \(activeChord.quality.fullTitle)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(StudioPalette.textMuted)

                    let liveVoicing = ChordLibrary.voicings(for: activeChord.root, quality: activeChord.quality)[0]
                    ChordDiagramView(voicing: liveVoicing)
                        .frame(width: 210, height: 250)

                    Button {
                        studio.playChord(midiNotes: liveVoicing.midiNotes())
                    } label: {
                        Label("Strum \(activeChord.symbol)", systemImage: "speaker.wave.2.fill")
                            .font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 11).fill(StudioPalette.bgCard))
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
                .padding(18)
                .frame(width: 265)
                .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))
            }
        }
        .padding(20)
    }

    private func drumRow(label: String, color: Color, steps: Binding<[Bool]>) -> some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                .foregroundStyle(StudioPalette.textMuted)
                .frame(width: 52, alignment: .leading)

            ForEach(0..<16, id: \.self) { s in
                let isOn = steps.wrappedValue.indices.contains(s) ? steps.wrappedValue[s] : false
                let isPlayhead = studio.isRhythmPlaying && studio.currentStep16 == s
                Button {
                    if steps.wrappedValue.indices.contains(s) {
                        steps.wrappedValue[s].toggle()
                    }
                } label: {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isOn ? color : (s % 4 == 0 ? Color.white.opacity(0.11) : Color.white.opacity(0.05)))
                        .frame(height: 26)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(isPlayhead ? Color.white : Color.clear, lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}
