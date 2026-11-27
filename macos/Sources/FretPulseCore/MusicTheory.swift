import Foundation

public enum NoteName: Int, CaseIterable, Sendable, Identifiable, Codable {
    case c = 0, cSharp, d, dSharp, e, f, fSharp, g, gSharp, a, aSharp, b

    public var id: Int { rawValue }

    public var sharpLabel: String {
        switch self {
        case .c: "C"
        case .cSharp: "C#"
        case .d: "D"
        case .dSharp: "D#"
        case .e: "E"
        case .f: "F"
        case .fSharp: "F#"
        case .g: "G"
        case .gSharp: "G#"
        case .a: "A"
        case .aSharp: "A#"
        case .b: "B"
        }
    }

    public var displayPair: String {
        switch self {
        case .cSharp: "C# / Db"
        case .dSharp: "D# / Eb"
        case .fSharp: "F# / Gb"
        case .gSharp: "G# / Ab"
        case .aSharp: "A# / Bb"
        default: sharpLabel
        }
    }

    public static func from(midi: Int) -> NoteName {
        let pc = ((midi % 12) + 12) % 12
        return NoteName(rawValue: pc) ?? .c
    }
}

public enum MusicMath {
    public static func frequency(forMidi midi: Double, a4Hz: Double = 440.0) -> Double {
        a4Hz * pow(2.0, (midi - 69.0) / 12.0)
    }

    public static func midiFloat(forFrequency freq: Double, a4Hz: Double = 440.0) -> Double {
        69.0 + 12.0 * log2(max(freq, 1.0) / a4Hz)
    }

    public static func octave(forMidi midi: Int) -> Int {
        (midi / 12) - 1
    }

    public static func noteWithOctave(midi: Int) -> String {
        "\(NoteName.from(midi: midi).sharpLabel)\(octave(forMidi: midi))"
    }

    public static func centsDifference(frequency: Double, targetFrequency: Double) -> Double {
        guard frequency > 0, targetFrequency > 0 else { return 0 }
        return 1200.0 * log2(frequency / targetFrequency)
    }
}

public enum HeadstockStyle: String, CaseIterable, Sendable, Identifiable {
    case threeByThree = "3+3 Acoustic / Modern"
    case sixInLine = "6-in-Line Strat"

    public var id: String { rawValue }
}

public enum TunerMode: String, CaseIterable, Sendable, Identifiable {
    case auto = "Auto"
    case manual = "Manual"
    case pro = "Pro Strobe"

    public var id: String { rawValue }
}

public struct GuitarStringSpec: Sendable, Identifiable, Equatable {
    public let index: Int          // 0 = lowest string (String 6 on standard guitar)
    public let stringNumber: Int   // 6 down to 1
    public let midi: Int
    public let gauge: Double       // Normalized visual thickness 0.35...1.0

    public var id: Int { index }
    public var noteName: String { NoteName.from(midi: midi).sharpLabel }
    public var fullLabel: String { MusicMath.noteWithOctave(midi: midi) }
    public func frequency(a4Hz: Double = 440.0) -> Double {
        MusicMath.frequency(forMidi: Double(midi), a4Hz: a4Hz)
    }

    public init(index: Int, stringNumber: Int, midi: Int, gauge: Double) {
        self.index = index
        self.stringNumber = stringNumber
        self.midi = midi
        self.gauge = gauge
    }
}

public struct TuningPreset: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let category: String
    public let subtitle: String
    public let defaultHeadstock: HeadstockStyle
    public let strings: [GuitarStringSpec]

    public static let all: [TuningPreset] = [
        Self.make("standard", "Standard", "Guitar 6-String", "E2 · A2 · D3 · G3 · B3 · E4", .threeByThree, [40, 45, 50, 55, 59, 64]),
        Self.make("drop-d", "Drop D", "Guitar 6-String", "D2 · A2 · D3 · G3 · B3 · E4", .sixInLine, [38, 45, 50, 55, 59, 64]),
        Self.make("eb-standard", "Half-Step Down (Eb)", "Guitar 6-String", "Eb2 · Ab2 · Db3 · Gb3 · Bb3 · Eb4", .sixInLine, [39, 44, 49, 54, 58, 63]),
        Self.make("d-standard", "Full-Step Down (D)", "Guitar 6-String", "D2 · G2 · C3 · F3 · A3 · D4", .threeByThree, [38, 43, 48, 53, 57, 62]),
        Self.make("double-drop-d", "Double Drop D", "Alternate", "D2 · A2 · D3 · G3 · B3 · D4", .threeByThree, [38, 45, 50, 55, 59, 62]),
        Self.make("dadgad", "DADGAD", "Celtic / Fingerstyle", "D2 · A2 · D3 · G3 · A3 · D4", .threeByThree, [38, 45, 50, 55, 57, 62]),
        Self.make("open-g", "Open G", "Slide / Blues", "D2 · G2 · D3 · G3 · B3 · D4", .threeByThree, [38, 43, 50, 55, 59, 62]),
        Self.make("open-d", "Open D", "Slide / Folk", "D2 · A2 · D3 · F#3 · A3 · D4", .threeByThree, [38, 45, 50, 54, 57, 62]),
        Self.make("open-e", "Open E", "Slide / Blues", "E2 · B2 · E3 · G#3 · B3 · E4", .sixInLine, [40, 47, 52, 56, 59, 64]),
        Self.make("open-a", "Open A", "Delta Slide", "E2 · A2 · E3 · A3 · C#4 · E4", .threeByThree, [40, 45, 52, 57, 61, 64]),
        Self.make("bass-4", "Bass Standard", "4-String Bass", "E1 · A1 · D2 · G2", .sixInLine, [28, 33, 38, 43]),
        Self.make("ukulele", "Ukulele Standard", "Soprano / Tenor", "G4 · C4 · E4 · A4", .threeByThree, [67, 60, 64, 69])
    ]

    private static func make(_ id: String, _ name: String, _ category: String, _ subtitle: String, _ headstock: HeadstockStyle, _ midis: [Int]) -> TuningPreset {
        let count = midis.count
        let specs = midis.enumerated().map { idx, midi in
            let frac = count > 1 ? Double(idx) / Double(count - 1) : 0.5
            let gauge = 1.0 - frac * 0.62
            return GuitarStringSpec(index: idx, stringNumber: count - idx, midi: midi, gauge: gauge)
        }
        return TuningPreset(id: id, name: name, category: category, subtitle: subtitle, defaultHeadstock: headstock, strings: specs)
    }
}

// MARK: - Chord Library & Reverse Chord Finder

public enum ChordQuality: String, CaseIterable, Sendable, Identifiable {
    case major = "Maj"
    case minor = "m"
    case dom7 = "7"
    case maj7 = "maj7"
    case min7 = "m7"
    case sus2 = "sus2"
    case sus4 = "sus4"
    case add9 = "add9"
    case dim = "dim"
    case aug = "aug"
    case sixth = "6"
    case min6 = "m6"
    case ninth = "9"
    case power5 = "5"

    public var id: String { rawValue }

    public var fullTitle: String {
        switch self {
        case .major: "Major"
        case .minor: "Minor"
        case .dom7: "Dominant 7th"
        case .maj7: "Major 7th"
        case .min7: "Minor 7th"
        case .sus2: "Suspended 2nd"
        case .sus4: "Suspended 4th"
        case .add9: "Add 9"
        case .dim: "Diminished"
        case .aug: "Augmented"
        case .sixth: "Major 6th"
        case .min6: "Minor 6th"
        case .ninth: "Dominant 9th"
        case .power5: "Power Chord (5)"
        }
    }

    public var suffix: String {
        self == .major ? "" : rawValue
    }

    public var intervals: [Int] {
        switch self {
        case .major: [0, 4, 7]
        case .minor: [0, 3, 7]
        case .dom7: [0, 4, 7, 10]
        case .maj7: [0, 4, 7, 11]
        case .min7: [0, 3, 7, 10]
        case .sus2: [0, 2, 7]
        case .sus4: [0, 5, 7]
        case .add9: [0, 2, 4, 7]
        case .dim: [0, 3, 6]
        case .aug: [0, 4, 8]
        case .sixth: [0, 4, 7, 9]
        case .min6: [0, 3, 7, 9]
        case .ninth: [0, 2, 4, 7, 10]
        case .power5: [0, 7]
        }
    }

    public var formulaText: String {
        switch self {
        case .major: "1 · 3 · 5"
        case .minor: "1 · b3 · 5"
        case .dom7: "1 · 3 · 5 · b7"
        case .maj7: "1 · 3 · 5 · 7"
        case .min7: "1 · b3 · 5 · b7"
        case .sus2: "1 · 2 · 5"
        case .sus4: "1 · 4 · 5"
        case .add9: "1 · 3 · 5 · 9"
        case .dim: "1 · b3 · b5"
        case .aug: "1 · 3 · #5"
        case .sixth: "1 · 3 · 5 · 6"
        case .min6: "1 · b3 · 5 · 6"
        case .ninth: "1 · 3 · 5 · b7 · 9"
        case .power5: "1 · 5"
        }
    }
}

public struct BarreSpan: Sendable, Equatable {
    public let fret: Int
    public let fromString: Int // 0 = low E
    public let toString: Int   // 5 = high E
    public let finger: Int
}

public struct ChordVoicing: Sendable, Identifiable, Equatable {
    public let id: String
    public let positionTitle: String
    /// 6 values from Low E (0) to High E (5). `-1` = muted, `0` = open, `1...` = fret
    public let frets: [Int]
    public let fingers: [Int]
    public let barre: BarreSpan?

    public var baseFret: Int {
        let fretted = frets.filter { $0 > 0 }
        guard let minFret = fretted.min(), let maxFret = fretted.max() else { return 1 }
        return maxFret <= 4 ? 1 : minFret
    }

    public func midiNotes(standardTuning: [Int] = [40, 45, 50, 55, 59, 64]) -> [Int] {
        zip(standardTuning, frets).compactMap { openMidi, fret in
            fret >= 0 ? openMidi + fret : nil
        }
    }
}

public struct DetectedChord: Sendable, Identifiable, Equatable {
    public let id: String
    public let symbol: String
    public let subtitle: String
    public let score: Int
}

public enum ChordLibrary {
    public static func symbol(root: NoteName, quality: ChordQuality) -> String {
        "\(root.sharpLabel)\(quality.suffix)"
    }

    public static func chordNotes(root: NoteName, quality: ChordQuality) -> [NoteName] {
        quality.intervals.map { NoteName.from(midi: root.rawValue + $0) }
    }

    public static func voicings(for root: NoteName, quality: ChordQuality) -> [ChordVoicing] {
        var result: [ChordVoicing] = []

        // Curated iconic open shapes first when applicable
        if let open = curatedOpenVoicing(root: root, quality: quality) {
            result.append(open)
        }

        // Movable 6th-string E-shape barre voicing
        let eRootFret = ((root.rawValue - NoteName.e.rawValue) + 12) % 12
        let f6 = eRootFret == 0 ? 12 : eRootFret
        result.append(makeEShapeVoicing(fret: f6, quality: quality))

        // Movable 5th-string A-shape barre voicing
        let aRootFret = ((root.rawValue - NoteName.a.rawValue) + 12) % 12
        let f5 = aRootFret == 0 ? 12 : aRootFret
        result.append(makeAShapeVoicing(fret: f5, quality: quality))

        // Deduplicate identical fret arrays
        var seen = Set<[Int]>()
        return result.filter { seen.insert($0.frets).inserted }
    }

    private static func curatedOpenVoicing(root: NoteName, quality: ChordQuality) -> ChordVoicing? {
        switch (root, quality) {
        case (.c, .major): return ChordVoicing(id: "C-open", positionTitle: "Open Position", frets: [-1, 3, 2, 0, 1, 0], fingers: [0, 3, 2, 0, 1, 0], barre: nil)
        case (.c, .maj7):  return ChordVoicing(id: "Cmaj7-open", positionTitle: "Open Position", frets: [-1, 3, 2, 0, 0, 0], fingers: [0, 3, 2, 0, 0, 0], barre: nil)
        case (.c, .dom7):  return ChordVoicing(id: "C7-open", positionTitle: "Open Position", frets: [-1, 3, 2, 3, 1, 0], fingers: [0, 3, 2, 4, 1, 0], barre: nil)
        case (.c, .add9):  return ChordVoicing(id: "Cadd9-open", positionTitle: "Open Position", frets: [-1, 3, 2, 0, 3, 0], fingers: [0, 2, 1, 0, 3, 0], barre: nil)
        case (.d, .major): return ChordVoicing(id: "D-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 3, 2], fingers: [0, 0, 0, 1, 3, 2], barre: nil)
        case (.d, .minor): return ChordVoicing(id: "Dm-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 3, 1], fingers: [0, 0, 0, 2, 3, 1], barre: nil)
        case (.d, .dom7):  return ChordVoicing(id: "D7-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 1, 2], fingers: [0, 0, 0, 2, 1, 3], barre: nil)
        case (.d, .maj7):  return ChordVoicing(id: "Dmaj7-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 2, 2], fingers: [0, 0, 0, 1, 1, 1], barre: BarreSpan(fret: 2, fromString: 3, toString: 5, finger: 1))
        case (.d, .min7):  return ChordVoicing(id: "Dm7-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 1, 1], fingers: [0, 0, 0, 2, 1, 1], barre: BarreSpan(fret: 1, fromString: 4, toString: 5, finger: 1))
        case (.d, .sus2):  return ChordVoicing(id: "Dsus2-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 3, 0], fingers: [0, 0, 0, 1, 3, 0], barre: nil)
        case (.d, .sus4):  return ChordVoicing(id: "Dsus4-open", positionTitle: "Open Position", frets: [-1, -1, 0, 2, 3, 3], fingers: [0, 0, 0, 1, 3, 4], barre: nil)
        case (.e, .major): return ChordVoicing(id: "E-open", positionTitle: "Open Position", frets: [0, 2, 2, 1, 0, 0], fingers: [0, 2, 3, 1, 0, 0], barre: nil)
        case (.e, .minor): return ChordVoicing(id: "Em-open", positionTitle: "Open Position", frets: [0, 2, 2, 0, 0, 0], fingers: [0, 2, 3, 0, 0, 0], barre: nil)
        case (.e, .dom7):  return ChordVoicing(id: "E7-open", positionTitle: "Open Position", frets: [0, 2, 0, 1, 0, 0], fingers: [0, 2, 0, 1, 0, 0], barre: nil)
        case (.e, .min7):  return ChordVoicing(id: "Em7-open", positionTitle: "Open Position", frets: [0, 2, 2, 0, 3, 0], fingers: [0, 1, 2, 0, 4, 0], barre: nil)
        case (.f, .maj7):  return ChordVoicing(id: "Fmaj7-open", positionTitle: "Open Voicing", frets: [-1, -1, 3, 2, 1, 0], fingers: [0, 0, 3, 2, 1, 0], barre: nil)
        case (.g, .major): return ChordVoicing(id: "G-open", positionTitle: "Open Position", frets: [3, 2, 0, 0, 0, 3], fingers: [2, 1, 0, 0, 0, 3], barre: nil)
        case (.g, .dom7):  return ChordVoicing(id: "G7-open", positionTitle: "Open Position", frets: [3, 2, 0, 0, 0, 1], fingers: [3, 2, 0, 0, 0, 1], barre: nil)
        case (.a, .major): return ChordVoicing(id: "A-open", positionTitle: "Open Position", frets: [-1, 0, 2, 2, 2, 0], fingers: [0, 0, 1, 2, 3, 0], barre: nil)
        case (.a, .minor): return ChordVoicing(id: "Am-open", positionTitle: "Open Position", frets: [-1, 0, 2, 2, 1, 0], fingers: [0, 0, 2, 3, 1, 0], barre: nil)
        case (.a, .dom7):  return ChordVoicing(id: "A7-open", positionTitle: "Open Position", frets: [-1, 0, 2, 0, 2, 0], fingers: [0, 0, 2, 0, 3, 0], barre: nil)
        case (.a, .maj7):  return ChordVoicing(id: "Amaj7-open", positionTitle: "Open Position", frets: [-1, 0, 2, 1, 2, 0], fingers: [0, 0, 2, 1, 3, 0], barre: nil)
        case (.a, .min7):  return ChordVoicing(id: "Am7-open", positionTitle: "Open Position", frets: [-1, 0, 2, 0, 1, 0], fingers: [0, 0, 2, 0, 1, 0], barre: nil)
        case (.a, .sus2):  return ChordVoicing(id: "Asus2-open", positionTitle: "Open Position", frets: [-1, 0, 2, 2, 0, 0], fingers: [0, 0, 1, 2, 0, 0], barre: nil)
        case (.a, .sus4):  return ChordVoicing(id: "Asus4-open", positionTitle: "Open Position", frets: [-1, 0, 2, 2, 3, 0], fingers: [0, 0, 1, 2, 3, 0], barre: nil)
        case (.b, .dom7):  return ChordVoicing(id: "B7-open", positionTitle: "Open Position", frets: [-1, 2, 1, 2, 0, 2], fingers: [0, 2, 1, 3, 0, 4], barre: nil)
        default: return nil
        }
    }

    private static func makeEShapeVoicing(fret f: Int, quality: ChordQuality) -> ChordVoicing {
        let title = "6th-String Barre (Fret \(f))"
        switch quality {
        case .major:
            return ChordVoicing(id: "E-\(f)-maj", positionTitle: title, frets: [f, f+2, f+2, f+1, f, f], fingers: [1, 3, 4, 2, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .minor:
            return ChordVoicing(id: "E-\(f)-min", positionTitle: title, frets: [f, f+2, f+2, f, f, f], fingers: [1, 3, 4, 1, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .dom7:
            return ChordVoicing(id: "E-\(f)-7", positionTitle: title, frets: [f, f+2, f, f+1, f, f], fingers: [1, 3, 1, 2, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .maj7:
            return ChordVoicing(id: "E-\(f)-maj7", positionTitle: "6th-String Jazz Voicing (Fret \(f))", frets: [f, -1, f+1, f+1, f, -1], fingers: [1, 0, 3, 4, 2, 0], barre: nil)
        case .min7:
            return ChordVoicing(id: "E-\(f)-m7", positionTitle: title, frets: [f, f+2, f, f, f, f], fingers: [1, 3, 1, 1, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .sus2:
            return ChordVoicing(id: "E-\(f)-sus2", positionTitle: title, frets: [f, f+2, f+4, f+4, f, f], fingers: [1, 2, 3, 4, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .sus4:
            return ChordVoicing(id: "E-\(f)-sus4", positionTitle: title, frets: [f, f+2, f+2, f+2, f, f], fingers: [1, 2, 3, 4, 1, 1], barre: BarreSpan(fret: f, fromString: 0, toString: 5, finger: 1))
        case .add9:
            return ChordVoicing(id: "E-\(f)-add9", positionTitle: title, frets: [f, f+2, f+2, f+1, f, f+2], fingers: [1, 2, 3, 1, 1, 4], barre: BarreSpan(fret: f, fromString: 0, toString: 4, finger: 1))
        case .dim:
            return ChordVoicing(id: "E-\(f)-dim", positionTitle: "6th-String Diminished (Fret \(f))", frets: [f, f+1, f+2, f, -1, -1], fingers: [1, 2, 4, 1, 0, 0], barre: nil)
        case .aug:
            return ChordVoicing(id: "E-\(f)-aug", positionTitle: "6th-String Augmented (Fret \(f))", frets: [f, -1, f+2, f+1, f+1, -1], fingers: [1, 0, 4, 2, 3, 0], barre: nil)
        case .sixth:
            return ChordVoicing(id: "E-\(f)-6", positionTitle: "6th-String 6th (Fret \(f))", frets: [f, -1, f, f+1, f+2, -1], fingers: [1, 0, 2, 3, 4, 0], barre: nil)
        case .min6:
            return ChordVoicing(id: "E-\(f)-m6", positionTitle: "6th-String Minor 6th (Fret \(f))", frets: [f, -1, f, f, f+2, -1], fingers: [1, 0, 2, 3, 4, 0], barre: nil)
        case .ninth:
            return ChordVoicing(id: "E-\(f)-9", positionTitle: "6th-String 9th (Fret \(f))", frets: [f, f+2, f, f+1, f, f+2], fingers: [1, 3, 1, 2, 1, 4], barre: BarreSpan(fret: f, fromString: 0, toString: 4, finger: 1))
        case .power5:
            return ChordVoicing(id: "E-\(f)-5", positionTitle: "6th-String Power Chord (Fret \(f))", frets: [f, f+2, f+2, -1, -1, -1], fingers: [1, 3, 4, 0, 0, 0], barre: nil)
        }
    }

    private static func makeAShapeVoicing(fret f: Int, quality: ChordQuality) -> ChordVoicing {
        let title = "5th-String Barre (Fret \(f))"
        switch quality {
        case .major:
            return ChordVoicing(id: "A-\(f)-maj", positionTitle: title, frets: [-1, f, f+2, f+2, f+2, f], fingers: [0, 1, 3, 3, 3, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .minor:
            return ChordVoicing(id: "A-\(f)-min", positionTitle: title, frets: [-1, f, f+2, f+2, f+1, f], fingers: [0, 1, 3, 4, 2, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .dom7:
            return ChordVoicing(id: "A-\(f)-7", positionTitle: title, frets: [-1, f, f+2, f, f+2, f], fingers: [0, 1, 3, 1, 4, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .maj7:
            return ChordVoicing(id: "A-\(f)-maj7", positionTitle: title, frets: [-1, f, f+2, f+1, f+2, f], fingers: [0, 1, 3, 2, 4, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .min7:
            return ChordVoicing(id: "A-\(f)-m7", positionTitle: title, frets: [-1, f, f+2, f, f+1, f], fingers: [0, 1, 3, 1, 2, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .sus2:
            return ChordVoicing(id: "A-\(f)-sus2", positionTitle: title, frets: [-1, f, f+2, f+2, f, f], fingers: [0, 1, 3, 4, 1, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .sus4:
            return ChordVoicing(id: "A-\(f)-sus4", positionTitle: title, frets: [-1, f, f+2, f+2, f+3, f], fingers: [0, 1, 2, 3, 4, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .add9:
            return ChordVoicing(id: "A-\(f)-add9", positionTitle: "5th-String Add9 (Fret \(f))", frets: [-1, f, f+2, f+4, f+2, f], fingers: [0, 1, 2, 4, 1, 1], barre: BarreSpan(fret: f, fromString: 1, toString: 5, finger: 1))
        case .dim:
            return ChordVoicing(id: "A-\(f)-dim", positionTitle: "5th-String Diminished (Fret \(f))", frets: [-1, f, f+1, f+2, f+1, -1], fingers: [0, 1, 2, 4, 3, 0], barre: nil)
        case .aug:
            return ChordVoicing(id: "A-\(f)-aug", positionTitle: "5th-String Augmented (Fret \(f))", frets: [-1, f, f+3, f+2, f+2, -1], fingers: [0, 1, 4, 2, 3, 0], barre: nil)
        case .sixth:
            return ChordVoicing(id: "A-\(f)-6", positionTitle: "5th-String 6th (Fret \(f))", frets: [-1, f, f+2, f+2, f+2, f+2], fingers: [0, 1, 3, 3, 3, 3], barre: BarreSpan(fret: f+2, fromString: 2, toString: 5, finger: 3))
        case .min6:
            return ChordVoicing(id: "A-\(f)-m6", positionTitle: "5th-String Minor 6th (Fret \(f))", frets: [-1, f, f+2, f+2, f+1, f+2], fingers: [0, 1, 3, 3, 2, 4], barre: nil)
        case .ninth:
            let dFret = max(1, f - 1)
            return ChordVoicing(id: "A-\(f)-9", positionTitle: "Funk 9th Voicing (Fret \(f))", frets: [-1, f, dFret, f, f, f], fingers: [0, 2, 1, 3, 3, 3], barre: BarreSpan(fret: f, fromString: 3, toString: 5, finger: 3))
        case .power5:
            return ChordVoicing(id: "A-\(f)-5", positionTitle: "5th-String Power Chord (Fret \(f))", frets: [-1, f, f+2, f+2, -1, -1], fingers: [0, 1, 3, 4, 0, 0], barre: nil)
        }
    }

    /// Reverse Chord Finder: Identifies chord symbols from fretted/open strings.
    public static func identifyChords(frets: [Int], tuningMidi: [Int] = [40, 45, 50, 55, 59, 64]) -> [DetectedChord] {
        let midiNotes = zip(tuningMidi, frets).compactMap { open, f in f >= 0 ? open + f : nil }
        guard let lowestMidi = midiNotes.min(), midiNotes.count >= 2 else { return [] }
        let bassPC = ((lowestMidi % 12) + 12) % 12
        let pitchClasses = Set(midiNotes.map { (($0 % 12) + 12) % 12 })
        guard pitchClasses.count >= 2 else { return [] }

        var matches: [DetectedChord] = []
        for root in NoteName.allCases {
            for quality in ChordQuality.allCases {
                let template = Set(quality.intervals.map { (root.rawValue + $0) % 12 })
                let fifthPC = (root.rawValue + 7) % 12
                let templateNoFifth = template.subtracting([fifthPC])

                let exact = pitchClasses == template
                let fifthOmitted = quality.intervals.count >= 4 && pitchClasses == templateNoFifth

                if exact || fifthOmitted {
                    let isSlash = bassPC != root.rawValue
                    let bassName = NoteName.from(midi: bassPC).sharpLabel
                    let baseSym = symbol(root: root, quality: quality)
                    let fullSym = isSlash ? "\(baseSym)/\(bassName)" : baseSym
                    var score = exact ? 100 : 84
                    if !isSlash { score += 25 }
                    if quality == .major || quality == .minor { score += 6 }
                    matches.append(
                        DetectedChord(
                            id: "\(root.rawValue)-\(quality.rawValue)-\(bassPC)",
                            symbol: fullSym,
                            subtitle: "\(root.sharpLabel) \(quality.fullTitle) (\(quality.formulaText))",
                            score: score
                        )
                    )
                }
            }
        }
        return matches.sorted { $0.score > $1.score }
    }
}

// MARK: - Scale Library & Scale Finder

public struct ScaleType: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let mood: String
    public let intervals: [Int]
    public let degrees: [String]

    public static let all: [ScaleType] = [
        ScaleType(id: "major", name: "Major (Ionian)", mood: "Bright, uplifting, foundational", intervals: [0, 2, 4, 5, 7, 9, 11], degrees: ["R", "2", "3", "4", "5", "6", "7"]),
        ScaleType(id: "natural-minor", name: "Natural Minor (Aeolian)", mood: "Melancholic, expressive, rock/pop", intervals: [0, 2, 3, 5, 7, 8, 10], degrees: ["R", "2", "b3", "4", "5", "b6", "b7"]),
        ScaleType(id: "minor-pentatonic", name: "Minor Pentatonic", mood: "Essential rock, blues & lead soloing", intervals: [0, 3, 5, 7, 10], degrees: ["R", "b3", "4", "5", "b7"]),
        ScaleType(id: "major-pentatonic", name: "Major Pentatonic", mood: "Country, soul, warm melodic leads", intervals: [0, 2, 4, 7, 9], degrees: ["R", "2", "3", "5", "6"]),
        ScaleType(id: "blues", name: "Blues Scale", mood: "Gritty soulful bends with blue b5", intervals: [0, 3, 5, 6, 7, 10], degrees: ["R", "b3", "4", "b5", "5", "b7"]),
        ScaleType(id: "dorian", name: "Dorian Mode", mood: "Funk, Santana Latin rock, minor jazz", intervals: [0, 2, 3, 5, 7, 9, 10], degrees: ["R", "2", "b3", "4", "5", "6", "b7"]),
        ScaleType(id: "mixolydian", name: "Mixolydian Mode", mood: "Classic rock, jam band, dominant V7", intervals: [0, 2, 4, 5, 7, 9, 10], degrees: ["R", "2", "3", "4", "5", "6", "b7"]),
        ScaleType(id: "phrygian", name: "Phrygian Mode", mood: "Spanish, metal, dark exotic tension", intervals: [0, 1, 3, 5, 7, 8, 10], degrees: ["R", "b2", "b3", "4", "5", "b6", "b7"]),
        ScaleType(id: "lydian", name: "Lydian Mode", mood: "Dreamy, cinematic, Satriani/Vai #4", intervals: [0, 2, 4, 6, 7, 9, 11], degrees: ["R", "2", "3", "#4", "5", "6", "7"]),
        ScaleType(id: "harmonic-minor", name: "Harmonic Minor", mood: "Neoclassical shred, dramatic V7->i", intervals: [0, 2, 3, 5, 7, 8, 11], degrees: ["R", "2", "b3", "4", "5", "b6", "7"]),
        ScaleType(id: "melodic-minor", name: "Melodic Minor", mood: "Modern jazz fusion, sophisticated", intervals: [0, 2, 3, 5, 7, 9, 11], degrees: ["R", "2", "b3", "4", "5", "6", "7"]),
        ScaleType(id: "phrygian-dominant", name: "Phrygian Dominant", mood: "Flamenco, Middle Eastern, fiery", intervals: [0, 1, 4, 5, 7, 8, 10], degrees: ["R", "b2", "3", "4", "5", "b6", "b7"]),
        ScaleType(id: "whole-tone", name: "Whole Tone", mood: "Floating, impressionist, dreamlike", intervals: [0, 2, 4, 6, 8, 10], degrees: ["R", "2", "3", "#4", "#5", "b7"]),
        ScaleType(id: "diminished", name: "Half-Whole Diminished", mood: "Symmetrical altered dominant jazz", intervals: [0, 1, 3, 4, 6, 7, 9, 10], degrees: ["R", "b2", "b3", "3", "b5", "5", "6", "b7"])
    ]
}

public struct ScaleMatch: Sendable, Identifiable, Equatable {
    public let id: String
    public let root: NoteName
    public let scale: ScaleType
    public let coveragePercent: Int
}

public enum ScaleLibrary {
    public static func pitchClasses(root: NoteName, scale: ScaleType) -> Set<Int> {
        Set(scale.intervals.map { (root.rawValue + $0) % 12 })
    }

    public static func degreeLabel(for midi: Int, root: NoteName, scale: ScaleType) -> String? {
        let rel = (((midi % 12) + 12) % 12 - root.rawValue + 12) % 12
        guard let idx = scale.intervals.firstIndex(of: rel) else { return nil }
        return scale.degrees[idx]
    }

    public static func fretRangeForCagedBox(_ box: Int, root: NoteName) -> ClosedRange<Int>? {
        guard (1...5).contains(box) else { return nil }
        let eRootFret = ((root.rawValue - NoteName.e.rawValue) + 12) % 12
        let offsets = [0, 2, 4, 7, 9]
        let start = (eRootFret + offsets[box - 1]) % 12
        return start...(start + 4)
    }

    public static func diatonicChords(root: NoteName, scale: ScaleType) -> [(NoteName, ChordQuality)] {
        let pcs = pitchClasses(root: root, scale: scale)
        var chords: [(NoteName, ChordQuality)] = []
        for interval in scale.intervals {
            let chordRoot = NoteName.from(midi: root.rawValue + interval)
            let candidates: [ChordQuality] = [.major, .minor, .dim, .aug]
            if let q = candidates.first(where: { q in
                q.intervals.allSatisfy { pcs.contains((chordRoot.rawValue + $0) % 12) }
            }) {
                chords.append((chordRoot, q))
            }
        }
        return chords
    }

    public static func findScales(matching selectedNotes: Set<Int>) -> [ScaleMatch] {
        guard !selectedNotes.isEmpty else { return [] }
        var results: [ScaleMatch] = []
        for root in NoteName.allCases {
            for scale in ScaleType.all {
                let pcs = pitchClasses(root: root, scale: scale)
                let hits = selectedNotes.intersection(pcs).count
                let pct = Int((Double(hits) / Double(selectedNotes.count)) * 100.0)
                if pct >= 75 {
                    results.append(
                        ScaleMatch(
                            id: "\(root.sharpLabel)-\(scale.id)",
                            root: root,
                            scale: scale,
                            coveragePercent: pct
                        )
                    )
                }
            }
        }
        return results.sorted {
            if $0.coveragePercent != $1.coveragePercent { return $0.coveragePercent > $1.coveragePercent }
            return $0.scale.intervals.count < $1.scale.intervals.count
        }
    }
}
