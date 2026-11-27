import FretPulseCore
import SwiftUI

struct TunerStudioView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        HStack(spacing: 20) {
            // LEFT: Animated Interactive Guitar Headstock Card
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(studio.selectedTuning.name)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioPalette.textPrimary)
                        Text(studio.selectedTuning.subtitle)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(StudioPalette.emerald)
                    }
                    Spacer()
                    Picker("Headstock", selection: $studio.headstockStyle) {
                        ForEach(HeadstockStyle.allCases) { style in
                            Text(style == .threeByThree ? "3+3 Headstock" : "6-in-Line Strat").tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 230)
                }

                // Auto-Detected Target String Callout Banner
                HStack(spacing: 10) {
                    Image(systemName: studio.tunerMode == .manual ? "hand.tap.fill" : "sparkles")
                        .foregroundStyle(StudioPalette.emerald)
                    if let match = studio.matchedString {
                        Text(studio.tunerMode == .manual
                             ? "Manual Ear Reference · String \(match.string.stringNumber) (\(match.string.fullLabel) · \(String(format: "%.1f", match.targetFrequency)) Hz)"
                             : "Auto-Detected String \(match.string.stringNumber) (\(match.string.fullLabel)) — \(match.instruction)")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(match.isInTune ? StudioPalette.emerald : StudioPalette.textPrimary)
                    } else {
                        Text("Pluck any guitar string (enable Live Mic or click any Peg / Demo Pluck)")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(StudioPalette.textMuted)
                    }
                    Spacer()
                    if studio.lockedStringIndex != nil && studio.tunerMode != .manual {
                        Button("Unlock Auto") {
                            studio.lockedStringIndex = nil
                        }
                        .font(.system(size: 11, weight: .bold))
                        .buttonStyle(.borderedProminent)
                        .tint(StudioPalette.amber)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.26)))

                // Interactive Animated Guitar Headstock + Vibrating Strings
                AnimatedHeadstockCanvas(studio: studio)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Quick String Selector Strip at bottom of Headstock
                HStack(spacing: 8) {
                    ForEach(studio.selectedTuning.strings) { spec in
                        let isTarget = studio.matchedString?.string.index == spec.index
                        let isLocked = studio.lockedStringIndex == spec.index
                        Button {
                            if studio.tunerMode == .auto {
                                studio.lockedStringIndex = (studio.lockedStringIndex == spec.index) ? nil : spec.index
                            }
                            studio.pluckTuningString(index: spec.index)
                        } label: {
                            VStack(spacing: 2) {
                                Text("S\(spec.stringNumber)")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(StudioPalette.textMuted)
                                Text(spec.fullLabel)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(isTarget ? Color.black : StudioPalette.textPrimary)
                                Text("\(Int(spec.frequency(a4Hz: studio.a4ReferenceHz)))Hz")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundStyle(isTarget ? Color.black.opacity(0.75) : StudioPalette.textMuted)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(isTarget ? StudioPalette.emerald : StudioPalette.bgDeep.opacity(0.75))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .stroke(isLocked ? StudioPalette.amber : Color.white.opacity(0.10), lineWidth: isLocked ? 2 : 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(18)
            .frame(minWidth: 430, maxWidth: 490)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(StudioPalette.bgPanel)
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.08), lineWidth: 1))
            )

            // RIGHT: Mode Switcher + Animated Gauge / Pro Strobe + Presets
            VStack(spacing: 16) {
                // Mode Bar + Preset Selector + Calibration
                HStack(spacing: 12) {
                    Picker("Mode", selection: $studio.tunerMode) {
                        ForEach(TunerMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)

                    Menu {
                        ForEach(TuningPreset.all) { preset in
                            Button("\(preset.name) — \(preset.subtitle)") {
                                studio.selectedTuning = preset
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "music.note.list")
                            Text("Tuning: \(studio.selectedTuning.name)")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 10).fill(StudioPalette.bgCard))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    HStack(spacing: 6) {
                        Text("A4 = \(Int(studio.a4ReferenceHz)) Hz")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(StudioPalette.cyan)
                        Stepper("", value: $studio.a4ReferenceHz, in: 415...465, step: 1)
                            .labelsHidden()
                    }
                }

                // Main Precision Pitch Display (Auto Wheel / Manual Ear / Pro Strobe)
                TunerGaugeCard(studio: studio)
                    .frame(maxHeight: .infinity)

                // Interactive Controls & Simulated Guitar Pluck Bar
                HStack(spacing: 12) {
                    Button {
                        studio.toggleMicrophone()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: studio.isMicListening ? "waveform.circle.fill" : "mic.circle.fill")
                                .font(.system(size: 17))
                            Text(studio.isMicListening ? "Stop Live Mic" : "Start Live Microphone")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(studio.isMicListening ? StudioPalette.coral : StudioPalette.emerald)
                        )
                        .foregroundStyle(studio.isMicListening ? Color.white : Color.black)
                    }
                    .buttonStyle(.plain)

                    Button {
                        studio.runInteractiveTuningDemo()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "wand.and.stars")
                            Text("Simulate Detuned Pluck -> Tune-In")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(StudioPalette.bgCard))
                        .foregroundStyle(StudioPalette.cyan)
                    }
                    .buttonStyle(.plain)

                    if studio.tunerMode == .manual {
                        Toggle("Auto-Repeat Tone", isOn: $studio.repeatManualPluck)
                            .toggleStyle(.switch)
                            .font(.system(size: 12, weight: .semibold))
                    }

                    Spacer()

                    Text(studio.micStatusMessage)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(StudioPalette.textMuted)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(StudioPalette.bgPanel)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
                )
            }
        }
        .padding(20)
    }
}

struct AnimatedHeadstockCanvas: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Canvas { ctx, size in
                        drawHeadstockAndStrings(ctx: &ctx, size: size, time: now)
                    }

                    // Interactive clickable Tuning Peg Buttons overlaid at exact peg coordinates
                    ForEach(pegPositions(in: CGSize(width: w, height: h)), id: \.index) { peg in
                        let spec = studio.selectedTuning.strings[peg.index]
                        let isActive = studio.matchedString?.string.index == spec.index
                        let isInTune = (studio.matchedString?.isInTune ?? false) && isActive
                        Button {
                            studio.pluckTuningString(index: spec.index)
                        } label: {
                            ZStack {
                                if isActive {
                                    Circle()
                                        .fill((isInTune ? StudioPalette.emerald : StudioPalette.amber).opacity(0.28))
                                        .frame(width: 54, height: 54)
                                }
                                Circle()
                                    .fill(
                                        isActive
                                            ? (isInTune ? StudioPalette.emerald : StudioPalette.amber)
                                            : StudioPalette.bgCard
                                    )
                                    .frame(width: 40, height: 40)
                                    .overlay(
                                        Circle().stroke(Color.white.opacity(0.25), lineWidth: 1.5)
                                    )
                                    .shadow(color: .black.opacity(0.45), radius: 5)
                                VStack(spacing: 0) {
                                    Text(spec.noteName)
                                        .font(.system(size: 14, weight: .black, design: .rounded))
                                        .foregroundStyle(isActive ? Color.black : StudioPalette.textPrimary)
                                    Text("S\(spec.stringNumber)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundStyle(isActive ? Color.black.opacity(0.75) : StudioPalette.textMuted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .position(peg.knobCenter)
                    }
                }
            }
        }
    }

    private struct PegLayout {
        let index: Int
        let knobCenter: CGPoint
        let postCenter: CGPoint
        let nutPoint: CGPoint
        let bottomPoint: CGPoint
    }

    private func pegPositions(in size: CGSize) -> [PegLayout] {
        let w = size.width
        let h = size.height
        let count = studio.selectedTuning.strings.count
        let nutY = h * 0.64
        let nutLeft = w * 0.36
        let nutRight = w * 0.64

        return (0..<count).map { i in
            let frac = count > 1 ? CGFloat(i) / CGFloat(count - 1) : 0.5
            let nutX = nutLeft + (nutRight - nutLeft) * frac
            let botX = (w * 0.34) + (w * 0.32) * frac

            if studio.headstockStyle == .threeByThree {
                let half = count / 2
                if i < half {
                    let row = CGFloat(i) / CGFloat(max(1, half - 1))
                    let py = h * (0.49 - row * 0.30)
                    let postX = w * (0.39 + row * 0.045)
                    return PegLayout(
                        index: i,
                        knobCenter: CGPoint(x: w * 0.17, y: py),
                        postCenter: CGPoint(x: postX, y: py),
                        nutPoint: CGPoint(x: nutX, y: nutY),
                        bottomPoint: CGPoint(x: botX, y: h * 0.98)
                    )
                } else {
                    let rightIdx = i - half
                    let rightCount = count - half
                    let row = CGFloat(rightCount - 1 - rightIdx) / CGFloat(max(1, rightCount - 1))
                    let py = h * (0.49 - row * 0.30)
                    let postX = w * (0.61 - row * 0.045)
                    return PegLayout(
                        index: i,
                        knobCenter: CGPoint(x: w * 0.83, y: py),
                        postCenter: CGPoint(x: postX, y: py),
                        nutPoint: CGPoint(x: nutX, y: nutY),
                        bottomPoint: CGPoint(x: botX, y: h * 0.98)
                    )
                }
            } else {
                // 6-in-Line Fender Stratocaster sloped peg line along left side
                let py = h * (0.52 - frac * 0.40)
                let postX = nutX - w * 0.015
                return PegLayout(
                    index: i,
                    knobCenter: CGPoint(x: w * 0.19 + frac * w * 0.06, y: py),
                    postCenter: CGPoint(x: postX, y: py),
                    nutPoint: CGPoint(x: nutX, y: nutY),
                    bottomPoint: CGPoint(x: botX, y: h * 0.98)
                )
            }
        }
    }

    private func drawHeadstockAndStrings(ctx: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let w = size.width
        let h = size.height
        let nutY = h * 0.64

        // Fretboard neck below nut
        var neck = Path()
        neck.move(to: CGPoint(x: w * 0.355, y: nutY))
        neck.addLine(to: CGPoint(x: w * 0.645, y: nutY))
        neck.addLine(to: CGPoint(x: w * 0.67, y: h * 0.99))
        neck.addLine(to: CGPoint(x: w * 0.33, y: h * 0.99))
        neck.closeSubpath()
        ctx.fill(
            neck,
            with: .linearGradient(
                Gradient(colors: [Color(red: 0.17, green: 0.12, blue: 0.10), Color(red: 0.11, green: 0.08, blue: 0.08)]),
                startPoint: CGPoint(x: w * 0.35, y: nutY),
                endPoint: CGPoint(x: w * 0.65, y: h)
            )
        )

        // Frets below nut
        for f in 1...3 {
            let fy = nutY + CGFloat(f) * (h * 0.105)
            let inset = CGFloat(f) * w * 0.006
            var fretLine = Path()
            fretLine.move(to: CGPoint(x: w * 0.355 - inset, y: fy))
            fretLine.addLine(to: CGPoint(x: w * 0.645 + inset, y: fy))
            ctx.stroke(fretLine, with: .color(Color.white.opacity(0.24)), lineWidth: 2.5)
        }

        // Headstock wood body shape
        var head = Path()
        if studio.headstockStyle == .threeByThree {
            head.move(to: CGPoint(x: w * 0.355, y: nutY))
            head.addQuadCurve(to: CGPoint(x: w * 0.28, y: h * 0.53), control: CGPoint(x: w * 0.34, y: h * 0.58))
            head.addLine(to: CGPoint(x: w * 0.30, y: h * 0.13))
            head.addQuadCurve(to: CGPoint(x: w * 0.50, y: h * 0.06), control: CGPoint(x: w * 0.40, y: h * 0.04))
            head.addQuadCurve(to: CGPoint(x: w * 0.70, y: h * 0.13), control: CGPoint(x: w * 0.60, y: h * 0.04))
            head.addLine(to: CGPoint(x: w * 0.72, y: h * 0.53))
            head.addQuadCurve(to: CGPoint(x: w * 0.645, y: nutY), control: CGPoint(x: w * 0.66, y: h * 0.58))
            head.closeSubpath()
        } else {
            // Iconic contoured 6-in-line Strat silhouette
            head.move(to: CGPoint(x: w * 0.355, y: nutY))
            head.addQuadCurve(to: CGPoint(x: w * 0.28, y: h * 0.54), control: CGPoint(x: w * 0.31, y: h * 0.60))
            head.addLine(to: CGPoint(x: w * 0.34, y: h * 0.09))
            head.addQuadCurve(to: CGPoint(x: w * 0.66, y: h * 0.08), control: CGPoint(x: w * 0.52, y: h * 0.01))
            head.addQuadCurve(to: CGPoint(x: w * 0.70, y: h * 0.30), control: CGPoint(x: w * 0.76, y: h * 0.18))
            head.addQuadCurve(to: CGPoint(x: w * 0.645, y: nutY), control: CGPoint(x: w * 0.62, y: h * 0.44))
            head.closeSubpath()
        }

        ctx.fill(
            head,
            with: .linearGradient(
                Gradient(colors: [
                    Color(red: 0.27, green: 0.18, blue: 0.13),
                    Color(red: 0.16, green: 0.12, blue: 0.14),
                    Color(red: 0.11, green: 0.09, blue: 0.13)
                ]),
                startPoint: CGPoint(x: w * 0.5, y: h * 0.05),
                endPoint: CGPoint(x: w * 0.5, y: nutY)
            )
        )
        ctx.stroke(head, with: .color(StudioPalette.amber.opacity(0.45)), lineWidth: 2)

        // Bone Nut
        let nutRect = CGRect(x: w * 0.352, y: nutY - 5, width: w * 0.296, height: 10)
        ctx.fill(Path(roundedRect: nutRect, cornerRadius: 4), with: .color(Color(red: 0.95, green: 0.91, blue: 0.82)))

        // Peg shafts, posts, and vibrating strings
        let layouts = pegPositions(in: size)
        for peg in layouts {
            let spec = studio.selectedTuning.strings[peg.index]
            let isMatched = studio.matchedString?.string.index == spec.index
            let isVibrating = studio.vibratingStringIndex == spec.index && studio.vibrationEnergy > 0.01
            let isInTune = (studio.matchedString?.isInTune ?? false) && isMatched

            // Shaft from knob to post
            var shaft = Path()
            shaft.move(to: peg.knobCenter)
            shaft.addLine(to: peg.postCenter)
            ctx.stroke(shaft, with: .color(StudioPalette.amber.opacity(0.75)), lineWidth: 4)

            // Post cap
            let postR: CGFloat = isMatched ? 8.5 : 6.5
            let postRect = CGRect(x: peg.postCenter.x - postR, y: peg.postCenter.y - postR, width: postR * 2, height: postR * 2)
            ctx.fill(
                Path(ellipseIn: postRect),
                with: .color(isMatched ? (isInTune ? StudioPalette.emerald : StudioPalette.amber) : Color(red: 0.92, green: 0.82, blue: 0.55))
            )

            // String path with realistic sinusoidal standing wave below nut!
            var strPath = Path()
            strPath.move(to: peg.bottomPoint)
            if isVibrating {
                let segments = 28
                let amp = CGFloat(studio.vibrationEnergy) * 7.5
                for s in 1...segments {
                    let t = CGFloat(s) / CGFloat(segments)
                    let y = peg.bottomPoint.y + (peg.nutPoint.y - peg.bottomPoint.y) * t
                    let baseX = peg.bottomPoint.x + (peg.nutPoint.x - peg.bottomPoint.x) * t
                    let standingEnv = sin(t * .pi)
                    let wave = sin(CGFloat(time * 48.0) + t * .pi * 3.0) * amp * standingEnv
                    strPath.addLine(to: CGPoint(x: baseX + wave, y: y))
                }
            } else {
                strPath.addLine(to: peg.nutPoint)
            }
            strPath.addLine(to: peg.postCenter)

            let strokeColor: Color = if isMatched {
                isInTune ? StudioPalette.emerald : StudioPalette.amber
            } else {
                Color.white.opacity(0.78)
            }
            let lineWidth = CGFloat(1.4 + spec.gauge * 2.4) + (isMatched ? 1.1 : 0.0)
            ctx.stroke(strPath, with: .color(strokeColor), lineWidth: lineWidth)
        }
    }
}

struct TunerGaugeCard: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        let cents = max(-50.0, min(50.0, studio.smoothedCents))
        let absCents = abs(cents)
        let isLockedGreen = studio.liveReading != nil && absCents <= 3.5
        let noteText: String = {
            if studio.tunerMode == .pro {
                return studio.liveReading?.nearestNote.sharpLabel ?? "—"
            }
            return studio.matchedString?.string.noteName ?? "—"
        }()
        let octaveText: String = {
            if studio.tunerMode == .pro {
                return studio.liveReading.map { "\($0.octave)" } ?? ""
            }
            return studio.matchedString.map { "\(MusicMath.octave(forMidi: $0.string.midi))" } ?? ""
        }()

        VStack(spacing: 18) {
            if studio.tunerMode == .pro {
                // PRO STROBE RACK BANDS
                ProStrobeBandsView(phase: studio.strobePhase, isInTune: isLockedGreen, active: studio.liveReading != nil)
                    .frame(height: 82)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            // Precision Arc Gauge + GuitarTuna-style Dynamic Floating Reticle
            ZStack {
                Canvas { ctx, size in
                    let cx = size.width * 0.5
                    let cy = size.height * 0.84
                    let r = min(size.width * 0.42, size.height * 0.74)

                    // Tick marks -50 to +50 cents
                    for tick in stride(from: -50, through: 50, by: 5) {
                        let norm = Double(tick) / 50.0 // -1 ... +1
                        let angle = -Double.pi * 0.5 + norm * (.pi * 0.40)
                        let isMajor = tick % 10 == 0
                        let isZero = tick == 0
                        let r1 = r - (isZero ? 18 : (isMajor ? 12 : 7))
                        let r2 = r + (isZero ? 10 : 2)
                        let p1 = CGPoint(x: cx + CGFloat(cos(angle)) * r1, y: cy + CGFloat(sin(angle)) * r1)
                        let p2 = CGPoint(x: cx + CGFloat(cos(angle)) * r2, y: cy + CGFloat(sin(angle)) * r2)
                        var line = Path()
                        line.move(to: p1)
                        line.addLine(to: p2)
                        let col: Color = isZero ? StudioPalette.emerald : (abs(tick) <= 5 ? StudioPalette.emerald.opacity(0.6) : Color.white.opacity(isMajor ? 0.42 : 0.20))
                        ctx.stroke(line, with: .color(col), style: StrokeStyle(lineWidth: isZero ? 4 : (isMajor ? 2 : 1.2), lineCap: .round))
                    }

                    // Needle
                    let normCents = cents / 50.0
                    let needleAngle = -Double.pi * 0.5 + normCents * (.pi * 0.40)
                    let tip = CGPoint(x: cx + CGFloat(cos(needleAngle)) * (r - 22), y: cy + CGFloat(sin(needleAngle)) * (r - 22))
                    var needle = Path()
                    needle.move(to: CGPoint(x: cx, y: cy))
                    needle.addLine(to: tip)
                    let needleCol: Color = isLockedGreen ? StudioPalette.emerald : (absCents < 14 ? StudioPalette.amber : StudioPalette.coral)
                    ctx.stroke(needle, with: .color(needleCol), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))

                    // Reticle Bubble at tip
                    let tipRect = CGRect(x: tip.x - 11, y: tip.y - 11, width: 22, height: 22)
                    ctx.fill(Path(ellipseIn: tipRect), with: .color(needleCol))
                }
                .frame(height: 230)

                // Center Note Readout
                VStack(spacing: 4) {
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(noteText)
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .foregroundStyle(isLockedGreen ? StudioPalette.emerald : StudioPalette.textPrimary)
                        Text(octaveText)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioPalette.cyan)
                    }
                    HStack(spacing: 14) {
                        Text(String(format: "%+.1f cents", cents))
                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                            .foregroundStyle(isLockedGreen ? StudioPalette.emerald : (absCents < 14 ? StudioPalette.amber : StudioPalette.coral))
                        if let reading = studio.liveReading {
                            Text(String(format: "%.2f Hz", reading.frequency))
                                .font(.system(size: 15, weight: .medium, design: .monospaced))
                                .foregroundStyle(StudioPalette.textMuted)
                        }
                    }
                }
                .padding(.bottom, 10)
            }

            // Flat / In-Tune / Sharp Status Bar
            HStack(spacing: 24) {
                Label("FLAT (♭)", systemImage: "arrow.up.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(cents < -3.5 && studio.liveReading != nil ? StudioPalette.amber : StudioPalette.textMuted.opacity(0.45))

                Text(isLockedGreen ? "PERFECT PITCH ✓" : (studio.matchedString?.instruction ?? "PLAY A STRING"))
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isLockedGreen ? StudioPalette.emerald : StudioPalette.bgDeep)
                    )
                    .foregroundStyle(isLockedGreen ? Color.black : StudioPalette.textPrimary)

                Label("SHARP (♯)", systemImage: "arrow.down.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(cents > 3.5 && studio.liveReading != nil ? StudioPalette.coral : StudioPalette.textMuted.opacity(0.45))
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(StudioPalette.bgPanel)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(isLockedGreen ? StudioPalette.emerald.opacity(0.75) : Color.white.opacity(0.08), lineWidth: isLockedGreen ? 2 : 1)
                )
        )
    }
}

struct ProStrobeBandsView: View {
    let phase: Double
    let isInTune: Bool
    let active: Bool

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color.black.opacity(0.55)))
            let rows = 3
            let rowH = size.height / CGFloat(rows)
            for row in 0..<rows {
                let cells = 14 * (row + 1)
                let cellW = size.width / CGFloat(cells)
                let shift = CGFloat(phase * Double(row + 1) * 40.0).truncatingRemainder(dividingBy: cellW * 2)
                for c in -2...(cells + 2) {
                    if c % 2 == 0 {
                        let rect = CGRect(
                            x: CGFloat(c) * cellW + shift,
                            y: CGFloat(row) * rowH + 3,
                            width: cellW * 0.85,
                            height: rowH - 6
                        )
                        let color = !active
                            ? Color.white.opacity(0.10)
                            : (isInTune ? StudioPalette.emerald : StudioPalette.cyan.opacity(0.80))
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(color))
                    }
                }
            }
        }
    }
}
