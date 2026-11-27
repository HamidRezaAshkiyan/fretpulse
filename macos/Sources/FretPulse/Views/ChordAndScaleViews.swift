import FretPulseCore
import SwiftUI

struct ChordLibraryView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        VStack(spacing: 16) {
            // Sub-mode switcher
            HStack {
                Picker("Chord Mode", selection: $studio.chordMode) {
                    Text("Chord Library (168 Chords)").tag(0)
                    Text("Interactive Reverse Chord Finder").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(width: 440)
                Spacer()
            }

            if studio.chordMode == 0 {
                chordBrowserContent
            } else {
                reverseChordFinderContent
            }
        }
        .padding(20)
    }

    private var chordBrowserContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Root Selector
            HStack(spacing: 8) {
                ForEach(NoteName.allCases) { note in
                    let sel = studio.chordRoot == note
                    Button(note.sharpLabel) {
                        studio.chordRoot = note
                        let v = ChordLibrary.voicings(for: note, quality: studio.chordQuality)[0]
                        studio.playChord(midiNotes: v.midiNotes())
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 10).fill(sel ? StudioPalette.emerald : StudioPalette.bgPanel))
                    .foregroundStyle(sel ? Color.black : StudioPalette.textPrimary)
                    .buttonStyle(.plain)
                }
            }

            // Quality Selector
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ChordQuality.allCases) { q in
                        let sel = studio.chordQuality == q
                        Button("\(studio.chordRoot.sharpLabel)\(q.suffix)") {
                            studio.chordQuality = q
                            let v = ChordLibrary.voicings(for: studio.chordRoot, quality: q)[0]
                            studio.playChord(midiNotes: v.midiNotes())
                        }
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(sel ? StudioPalette.cyan : StudioPalette.bgPanel))
                        .foregroundStyle(sel ? Color.black : StudioPalette.textPrimary)
                        .buttonStyle(.plain)
                    }
                }
            }

            // Chord Header + Voicing Cards
            let voicings = ChordLibrary.voicings(for: studio.chordRoot, quality: studio.chordQuality)
            let notes = ChordLibrary.chordNotes(root: studio.chordRoot, quality: studio.chordQuality).map(\.sharpLabel).joined(separator: " · ")

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(ChordLibrary.symbol(root: studio.chordRoot, quality: studio.chordQuality)) — \(studio.chordRoot.sharpLabel) \(studio.chordQuality.fullTitle)")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                    Text("Formula: \(studio.chordQuality.formulaText)   |   Notes: \(notes)")
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(StudioPalette.emerald)
                }
                Spacer()
            }

            HStack(spacing: 18) {
                ForEach(voicings) { voicing in
                    VStack(spacing: 12) {
                        Text(voicing.positionTitle)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(StudioPalette.textPrimary)

                        ChordDiagramView(voicing: voicing)
                            .frame(width: 220, height: 260)

                        HStack(spacing: 8) {
                            Button {
                                studio.playChord(midiNotes: voicing.midiNotes(), upstroke: false)
                            } label: {
                                Label("Down", systemImage: "arrow.down")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(StudioPalette.emerald))
                                    .foregroundStyle(Color.black)
                            }
                            .buttonStyle(.plain)

                            Button {
                                studio.playChord(midiNotes: voicing.midiNotes(), upstroke: true)
                            } label: {
                                Label("Up", systemImage: "arrow.up")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(StudioPalette.bgCard))
                            }
                            .buttonStyle(.plain)

                            Button {
                                studio.playChord(midiNotes: voicing.midiNotes(), arpeggio: true)
                            } label: {
                                Label("Pick", systemImage: "waveform")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(StudioPalette.bgCard))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var reverseChordFinderContent: some View {
        let matches = ChordLibrary.identifyChords(frets: studio.customFrets)
        let standard = [40, 45, 50, 55, 59, 64]

        return HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Click frets to place fingers — click Open/Mute at the nut")
                        .font(.system(size: 14, weight: .bold))
                    Spacer()
                    Button("Reset Open") { studio.customFrets = [0, 0, 0, 0, 0, 0] }
                        .buttonStyle(.bordered)
                    Button("Mute All") { studio.customFrets = [-1, -1, -1, -1, -1, -1] }
                        .buttonStyle(.bordered)
                    Button {
                        let notes = zip(standard, studio.customFrets).compactMap { o, f in f >= 0 ? o + f : nil }
                        studio.playChord(midiNotes: notes)
                    } label: {
                        Label("Strum Shape", systemImage: "speaker.wave.3.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(StudioPalette.emerald)
                }

                // Interactive 10-fret Neck for Reverse Chord Finder
                VStack(spacing: 8) {
                    ForEach((0..<6).reversed(), id: \.self) { sIdx in
                        let openMidi = standard[sIdx]
                        HStack(spacing: 6) {
                            Button {
                                studio.customFrets[sIdx] = (studio.customFrets[sIdx] == -1) ? 0 : -1
                            } label: {
                                Text(studio.customFrets[sIdx] == -1 ? "✕" : (studio.customFrets[sIdx] == 0 ? "○ \(NoteName.from(midi: openMidi).sharpLabel)" : NoteName.from(midi: openMidi).sharpLabel))
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .frame(width: 52, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(studio.customFrets[sIdx] == 0 ? StudioPalette.emerald.opacity(0.25) : StudioPalette.bgCard))
                                    .foregroundStyle(studio.customFrets[sIdx] == -1 ? StudioPalette.coral : StudioPalette.textPrimary)
                            }
                            .buttonStyle(.plain)

                            ForEach(1...10, id: \.self) { fret in
                                let isSelected = studio.customFrets[sIdx] == fret
                                let note = NoteName.from(midi: openMidi + fret).sharpLabel
                                Button {
                                    studio.customFrets[sIdx] = isSelected ? 0 : fret
                                    studio.playSingleMidiNote(openMidi + studio.customFrets[sIdx])
                                } label: {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 7)
                                            .fill(isSelected ? StudioPalette.emerald : Color.black.opacity(0.28))
                                        Text(isSelected ? note : "\(fret)")
                                            .font(.system(size: 12, weight: isSelected ? .black : .medium, design: .monospaced))
                                            .foregroundStyle(isSelected ? Color.black : StudioPalette.textMuted.opacity(0.6))
                                    }
                                    .frame(height: 34)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.24)))

                Spacer()
            }
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))

            // Detected Matches Panel
            VStack(alignment: .leading, spacing: 12) {
                Text("DETECTED CHORD MATCHES")
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(StudioPalette.emerald)

                if matches.isEmpty {
                    Text("Select at least 2 distinct notes on the fretboard to identify matching chords.")
                        .font(.system(size: 13))
                        .foregroundStyle(StudioPalette.textMuted)
                } else {
                    ForEach(matches.prefix(6)) { m in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.symbol)
                                .font(.system(size: 28, weight: .black, design: .rounded))
                                .foregroundStyle(StudioPalette.emerald)
                            Text(m.subtitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(StudioPalette.textMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 14).fill(StudioPalette.bgCard))
                    }
                }
                Spacer()
            }
            .padding(20)
            .frame(width: 310)
            .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))
        }
    }
}

struct ChordDiagramView: View {
    let voicing: ChordVoicing

    var body: some View {
        Canvas { ctx, size in
            let left = size.width * 0.16
            let right = size.width * 0.86
            let top = size.height * 0.16
            let bottom = size.height * 0.88
            let gridW = right - left
            let gridH = bottom - top
            let colStep = gridW / 5.0
            let rowStep = gridH / 5.0
            let baseFret = voicing.baseFret

            // Nut or base fret label
            if baseFret == 1 {
                ctx.fill(Path(CGRect(x: left - 2, y: top - 5, width: gridW + 4, height: 6)), with: .color(Color.white.opacity(0.9)))
            } else {
                ctx.draw(
                    Text("\(baseFret)fr").font(.system(size: 12, weight: .bold, design: .monospaced)).foregroundColor(StudioPalette.cyan),
                    at: CGPoint(x: left - 20, y: top + rowStep * 0.5)
                )
            }

            // Fret lines
            for r in 0...5 {
                let y = top + CGFloat(r) * rowStep
                var line = Path()
                line.move(to: CGPoint(x: left, y: y))
                line.addLine(to: CGPoint(x: right, y: y))
                ctx.stroke(line, with: .color(Color.white.opacity(0.22)), lineWidth: 1.5)
            }

            // Strings
            for s in 0..<6 {
                let x = left + CGFloat(s) * colStep
                var line = Path()
                line.move(to: CGPoint(x: x, y: top))
                line.addLine(to: CGPoint(x: x, y: bottom))
                ctx.stroke(line, with: .color(Color.white.opacity(0.45)), lineWidth: CGFloat(2.4 - Double(s) * 0.25))
            }

            // Barre pill
            if let barre = voicing.barre {
                let relFret = barre.fret - baseFret + 1
                if (1...5).contains(relFret) {
                    let y = top + (CGFloat(relFret) - 0.5) * rowStep
                    let x1 = left + CGFloat(barre.fromString) * colStep
                    let x2 = left + CGFloat(barre.toString) * colStep
                    let barRect = CGRect(x: x1 - 9, y: y - 9, width: (x2 - x1) + 18, height: 18)
                    ctx.fill(Path(roundedRect: barRect, cornerRadius: 9), with: .color(StudioPalette.emerald.opacity(0.85)))
                }
            }

            // Finger dots + Open/Mute indicators
            let standard = [40, 45, 50, 55, 59, 64]
            for s in 0..<6 {
                let x = left + CGFloat(s) * colStep
                let fret = voicing.frets[s]
                if fret < 0 {
                    ctx.draw(Text("✕").font(.system(size: 13, weight: .black)).foregroundColor(StudioPalette.coral), at: CGPoint(x: x, y: top - 16))
                } else if fret == 0 {
                    ctx.draw(Text("○").font(.system(size: 13, weight: .black)).foregroundColor(StudioPalette.emerald), at: CGPoint(x: x, y: top - 16))
                } else {
                    let rel = fret - baseFret + 1
                    if (1...5).contains(rel) {
                        let y = top + (CGFloat(rel) - 0.5) * rowStep
                        let r: CGFloat = 11
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(StudioPalette.emerald))
                        let finger = voicing.fingers[s]
                        if finger > 0 {
                            ctx.draw(Text("\(finger)").font(.system(size: 11, weight: .black)).foregroundColor(.black), at: CGPoint(x: x, y: y))
                        }
                    }
                }
                if fret >= 0 {
                    let note = NoteName.from(midi: standard[s] + fret).sharpLabel
                    ctx.draw(Text(note).font(.system(size: 10.5, weight: .bold, design: .monospaced)).foregroundColor(StudioPalette.textMuted), at: CGPoint(x: x, y: bottom + 14))
                }
            }
        }
    }
}

// MARK: - Scale Library & Scale Finder

struct ScaleLibraryView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Controls Bar
            HStack(spacing: 14) {
                Picker("Root", selection: $studio.scaleRoot) {
                    ForEach(NoteName.allCases) { n in
                        Text("Root: \(n.sharpLabel)").tag(n)
                    }
                }
                .frame(width: 135)

                Picker("Scale", selection: Binding(
                    get: { studio.selectedScale.id },
                    set: { id in
                        if let s = ScaleType.all.first(where: { $0.id == id }) {
                            studio.selectedScale = s
                        }
                    }
                )) {
                    ForEach(ScaleType.all) { s in
                        Text(s.name).tag(s.id)
                    }
                }
                .frame(width: 255)

                Picker("Box", selection: $studio.selectedBox) {
                    Text("Full Neck (0–15)").tag(0)
                    ForEach(1...5, id: \.self) { b in
                        Text("CAGED Box \(b)").tag(b)
                    }
                }
                .frame(width: 175)

                Toggle("Show Intervals (R, b3, 5)", isOn: $studio.showIntervals)
                    .font(.system(size: 12.5, weight: .semibold))

                Spacer()

                Button {
                    studio.playScaleRun(root: studio.scaleRoot, scale: studio.selectedScale)
                } label: {
                    Label("Play Scale Run", systemImage: "play.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 11).fill(StudioPalette.emerald))
                        .foregroundStyle(Color.black)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 16).fill(StudioPalette.bgPanel))

            // 15-Fret Interactive Rosewood Fretboard
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("\(studio.scaleRoot.sharpLabel) \(studio.selectedScale.name)")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                    Text("· \(studio.selectedScale.mood) · Click any note dot to pluck it")
                        .font(.system(size: 12.5))
                        .foregroundStyle(StudioPalette.textMuted)
                }

                InteractiveScaleFretboard(
                    root: studio.scaleRoot,
                    scale: studio.selectedScale,
                    boxRange: ScaleLibrary.fretRangeForCagedBox(studio.selectedBox, root: studio.scaleRoot),
                    showIntervals: studio.showIntervals
                ) { midi in
                    studio.playSingleMidiNote(midi)
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 20).fill(StudioPalette.bgPanel))

            // Bottom Row: Compatible Diatonic Chords + Scale Finder by Notes
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("COMPATIBLE DIATONIC CHORDS (Click to Strum)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(StudioPalette.emerald)

                    let chords = ScaleLibrary.diatonicChords(root: studio.scaleRoot, scale: studio.selectedScale)
                    HStack(spacing: 8) {
                        ForEach(Array(chords.enumerated()), id: \.offset) { _, pair in
                            let sym = ChordLibrary.symbol(root: pair.0, quality: pair.1)
                            Button(sym) {
                                let v = ChordLibrary.voicings(for: pair.0, quality: pair.1)[0]
                                studio.playChord(midiNotes: v.midiNotes())
                            }
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(StudioPalette.bgCard))
                            .buttonStyle(.plain)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(StudioPalette.bgPanel))

                // Scale Finder by Notes
                VStack(alignment: .leading, spacing: 8) {
                    Text("SCALE FINDER — Toggle Notes You're Playing")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(StudioPalette.cyan)

                    HStack(spacing: 5) {
                        ForEach(NoteName.allCases) { n in
                            let on = studio.finderNotes.contains(n.rawValue)
                            Button(n.sharpLabel) {
                                if on { studio.finderNotes.remove(n.rawValue) } else { studio.finderNotes.insert(n.rawValue) }
                            }
                            .font(.system(size: 11, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: 7).fill(on ? StudioPalette.cyan : StudioPalette.bgCard))
                            .foregroundStyle(on ? Color.black : StudioPalette.textPrimary)
                            .buttonStyle(.plain)
                        }
                    }

                    let found = ScaleLibrary.findScales(matching: studio.finderNotes).prefix(4)
                    HStack(spacing: 8) {
                        ForEach(Array(found)) { item in
                            Button("\(item.root.sharpLabel) \(item.scale.name) (\(item.coveragePercent)%)") {
                                studio.scaleRoot = item.root
                                studio.selectedScale = item.scale
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(StudioPalette.emerald.opacity(0.20)))
                            .foregroundStyle(StudioPalette.emerald)
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
                .frame(width: 490, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(StudioPalette.bgPanel))
            }
        }
        .padding(20)
    }
}

struct InteractiveScaleFretboard: View {
    let root: NoteName
    let scale: ScaleType
    let boxRange: ClosedRange<Int>?
    let showIntervals: Bool
    let onNoteTap: (Int) -> Void

    private let standard = [40, 45, 50, 55, 59, 64]

    var body: some View {
        VStack(spacing: 6) {
            // Fret numbers header
            HStack(spacing: 4) {
                ForEach(0...15, id: \.self) { fret in
                    let marker = [3, 5, 7, 9, 12, 15].contains(fret)
                    Text(fret == 0 ? "OPEN" : "\(fret)")
                        .font(.system(size: 10, weight: marker ? .black : .medium, design: .monospaced))
                        .foregroundStyle(marker ? StudioPalette.amber : StudioPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }

            // 6 Strings (High E at top to Low E at bottom)
            ForEach((0..<6).reversed(), id: \.self) { sIdx in
                let openMidi = standard[sIdx]
                HStack(spacing: 4) {
                    ForEach(0...15, id: \.self) { fret in
                        let midi = openMidi + fret
                        let degree = ScaleLibrary.degreeLabel(for: midi, root: root, scale: scale)
                        let isRoot = (midi % 12) == root.rawValue
                        let inBox = boxRange?.contains(fret) ?? true

                        Button {
                            onNoteTap(midi)
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(fret == 0 ? Color.white.opacity(0.10) : Color(red: 0.16, green: 0.11, blue: 0.09))
                                Rectangle()
                                    .fill(Color.white.opacity(0.35))
                                    .frame(height: CGFloat(1.2 + Double(5 - sIdx) * 0.25))

                                if let degree {
                                    Circle()
                                        .fill(isRoot ? StudioPalette.emerald : StudioPalette.cyan)
                                        .opacity(inBox ? 1.0 : 0.25)
                                        .frame(width: 25, height: 25)
                                    Text(showIntervals ? degree : NoteName.from(midi: midi).sharpLabel)
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .foregroundStyle(Color.black)
                                        .opacity(inBox ? 1.0 : 0.45)
                                }
                            }
                            .frame(height: 31)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.30)))
    }
}
