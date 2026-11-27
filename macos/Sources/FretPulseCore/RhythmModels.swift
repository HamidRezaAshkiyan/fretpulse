import Foundation

public enum TimeSignature: String, CaseIterable, Sendable, Identifiable {
    case fourFour = "4/4"
    case threeFour = "3/4"
    case twoFour = "2/4"
    case sixEight = "6/8"
    case fiveFour = "5/4"
    case sevenEight = "7/8"

    public var id: String { rawValue }

    public var beatsPerBar: Int {
        switch self {
        case .fourFour: 4
        case .threeFour: 3
        case .twoFour: 2
        case .sixEight: 6
        case .fiveFour: 5
        case .sevenEight: 7
        }
    }

    public var defaultAccents: [BeatAccent] {
        switch self {
        case .fourFour: [.accent, .normal, .normal, .normal]
        case .threeFour: [.accent, .normal, .normal]
        case .twoFour: [.accent, .normal]
        case .sixEight: [.accent, .ghost, .ghost, .normal, .ghost, .ghost]
        case .fiveFour: [.accent, .normal, .normal, .accent, .normal]
        case .sevenEight: [.accent, .ghost, .normal, .ghost, .accent, .ghost, .ghost]
        }
    }
}

public enum Subdivision: String, CaseIterable, Sendable, Identifiable {
    case quarter = "Quarter (1x)"
    case eighth = "Eighths (2x)"
    case triplet = "Triplets (3x)"
    case sixteenth = "Sixteenths (4x)"
    case swing = "Swing 8ths"

    public var id: String { rawValue }

    public var pulsesPerBeat: Int {
        switch self {
        case .quarter: 1
        case .eighth, .swing: 2
        case .triplet: 3
        case .sixteenth: 4
        }
    }
}

public enum BeatAccent: Int, CaseIterable, Sendable {
    case accent = 3
    case normal = 2
    case ghost = 1
    case mute = 0

    public func next() -> BeatAccent {
        switch self {
        case .accent: .normal
        case .normal: .ghost
        case .ghost: .mute
        case .mute: .accent
        }
    }

    public var label: String {
        switch self {
        case .accent: "Accent"
        case .normal: "Normal"
        case .ghost: "Soft"
        case .mute: "Mute"
        }
    }
}

public enum ClickVoice: String, CaseIterable, Sendable, Identifiable {
    case woodblock = "Woodblock"
    case studioClick = "Studio Click"
    case digitalBeep = "Digital Quartz"
    case rimshot = "Drumstick Rim"
    case cowbell = "Warm Cowbell"

    public var id: String { rawValue }
}

public enum TempoMarkings {
    public static func title(for bpm: Int) -> String {
        switch bpm {
        case ..<45: "Grave"
        case 45..<60: "Largo"
        case 60..<72: "Adagio"
        case 72..<96: "Andante"
        case 96..<116: "Moderato"
        case 116..<144: "Allegro"
        case 144..<176: "Vivace"
        case 176..<208: "Presto"
        default: "Prestissimo"
        }
    }
}

// MARK: - Drum Beats & Play-Along Backing Tracks

public struct DrumPattern: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let genre: String
    public let recommendedBpm: Int
    public let swingAmount: Double
    /// 16 steps (1 bar of 16th notes): `true` = trigger hit
    public var kick: [Bool]
    public var snare: [Bool]
    public var hiHat: [Bool]
    public var perc: [Bool]
    /// 8-step eighth-note guitar strumming guide (`D`, `U`, `x`, `·`)
    public let strumGuide: [String]

    public static let presets: [DrumPattern] = [
        DrumPattern(
            id: "rock-backbeat",
            name: "Classic Rock Backbeat",
            genre: "Rock",
            recommendedBpm: 112,
            swingAmount: 0.0,
            kick:  s("X... ..X. X.X. ...."),
            snare: s(".... X... .... X..."),
            hiHat: s("X.X. X.X. X.X. X.X."),
            perc:  s("X... .... .... ...."),
            strumGuide: ["↓", "·", "↓", "↑", "·", "↑", "↓", "↑"]
        ),
        DrumPattern(
            id: "blues-shuffle",
            name: "Texas Blues Shuffle",
            genre: "Blues",
            recommendedBpm: 96,
            swingAmount: 0.32,
            kick:  s("X... .... X..X ...."),
            snare: s(".... X..X .... X..."),
            hiHat: s("X.X. X.X. X.X. X.X."),
            perc:  s(".... .... .... ..X."),
            strumGuide: ["↓", "↑", "↓", "↑", "↓", "↑", "↓", "↑"]
        ),
        DrumPattern(
            id: "funk-pocket",
            name: "Tight Funk Pocket",
            genre: "Funk / R&B",
            recommendedBpm: 102,
            swingAmount: 0.08,
            kick:  s("X..X .... ..X. .X.."),
            snare: s(".... X..X .X.. X..X"),
            hiHat: s("XXXX XXXX XXXX XXXX"),
            perc:  s(".... .... X... ...."),
            strumGuide: ["↓", "↑", "✕", "↑", "↓", "✕", "↓", "↑"]
        ),
        DrumPattern(
            id: "pop-acoustic",
            name: "Unplugged Pop Groove",
            genre: "Acoustic / Pop",
            recommendedBpm: 106,
            swingAmount: 0.0,
            kick:  s("X... .... ..X. ...."),
            snare: s(".... X... .... X..X"),
            hiHat: s("X.XX X.XX X.XX X.XX"),
            perc:  s(".... ..X. .... ...."),
            strumGuide: ["↓", "·", "↓", "↑", "↑", "↓", "·", "↑"]
        ),
        DrumPattern(
            id: "jazz-swing",
            name: "Midnight Jazz Ride",
            genre: "Jazz",
            recommendedBpm: 124,
            swingAmount: 0.34,
            kick:  s("X... .... .... ..X."),
            snare: s(".... .... .X.. ...."),
            hiHat: s(".... X... .... X..."),
            perc:  s("X... X.X. X... X.X."),
            strumGuide: ["↓", "·", "✕", "↑", "·", "↑", "✕", "·"]
        ),
        DrumPattern(
            id: "metal-drive",
            name: "Modern Metal Double-Kick",
            genre: "Metal",
            recommendedBpm: 138,
            swingAmount: 0.0,
            kick:  s("XXXX ..XX XXXX ..XX"),
            snare: s(".... X... .... X..."),
            hiHat: s("X.X. X.X. X.X. X.X."),
            perc:  s("X... .... X... ...."),
            strumGuide: ["↓", "↓", "↓", "↓", "↓", "↓", "↓", "↓"]
        ),
        DrumPattern(
            id: "bossa-nova",
            name: "Rio Bossa Clave",
            genre: "Latin / Bossa",
            recommendedBpm: 118,
            swingAmount: 0.0,
            kick:  s("X..X X..X X..X X..X"),
            snare: s(".... .... .... ...."),
            hiHat: s("X.X. X.X. X.X. X.X."),
            perc:  s("X..X ..X. ..X. X..."),
            strumGuide: ["↓", "·", "↑", "↑", "·", "↑", "↓", "·"]
        ),
        DrumPattern(
            id: "reggae-onedrop",
            name: "Kingston One-Drop",
            genre: "Reggae",
            recommendedBpm: 82,
            swingAmount: 0.16,
            kick:  s(".... .... X... ...."),
            snare: s(".... .... X... ...."),
            hiHat: s("X.X. X.X. X.X. X.X."),
            perc:  s(".... ..X. .... ..X."),
            strumGuide: ["·", "·", "↓", "↑", "·", "·", "↓", "↑"]
        ),
        DrumPattern(
            id: "country-train",
            name: "Nashville Train Beat",
            genre: "Country",
            recommendedBpm: 128,
            swingAmount: 0.06,
            kick:  s("X... .... X... ...."),
            snare: s(".XX. X.XX .XX. X.XX"),
            hiHat: s(".... X... .... X..."),
            perc:  s("X... .... .... ...."),
            strumGuide: ["↓", "·", "↓", "↑", "↓", "·", "↓", "↑"]
        ),
        DrumPattern(
            id: "indie-motorik",
            name: "Indie Motorik Pulse",
            genre: "Indie / Post-Punk",
            recommendedBpm: 132,
            swingAmount: 0.0,
            kick:  s("X.X. ..X. X.X. ...."),
            snare: s(".... X... .... X..."),
            hiHat: s("XXXX XXXX XXXX XXXX"),
            perc:  s("X... .... .... ..X."),
            strumGuide: ["↓", "↑", "↓", "↑", "↓", "↑", "↓", "↑"]
        )
    ]

    private static func s(_ pattern: String) -> [Bool] {
        pattern.filter { $0 != " " }.map { $0 == "X" }
    }
}

public struct BackingChordStep: Sendable, Equatable {
    public let semitoneOffset: Int
    public let quality: ChordQuality
    public let romanLabel: String
}

public struct BackingTrackPreset: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let defaultPatternId: String
    public let recommendedScaleId: String
    public let bars: [BackingChordStep]

    public func resolvedChords(in key: NoteName) -> [(barIndex: Int, root: NoteName, quality: ChordQuality, roman: String, symbol: String)] {
        bars.enumerated().map { idx, step in
            let chordRoot = NoteName.from(midi: key.rawValue + step.semitoneOffset)
            let sym = ChordLibrary.symbol(root: chordRoot, quality: step.quality)
            return (idx, chordRoot, step.quality, step.romanLabel, sym)
        }
    }

    public static let all: [BackingTrackPreset] = [
        BackingTrackPreset(
            id: "blues-12bar",
            name: "12-Bar Blues Jam",
            subtitle: "Classic I7 · IV7 · V7 shuffle — solo with Minor Pentatonic or Blues Scale",
            defaultPatternId: "blues-shuffle",
            recommendedScaleId: "blues",
            bars: [
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 5, quality: .dom7, romanLabel: "IV7"),
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 5, quality: .dom7, romanLabel: "IV7"),
                BackingChordStep(semitoneOffset: 5, quality: .dom7, romanLabel: "IV7"),
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 7, quality: .dom7, romanLabel: "V7"),
                BackingChordStep(semitoneOffset: 5, quality: .dom7, romanLabel: "IV7"),
                BackingChordStep(semitoneOffset: 0, quality: .dom7, romanLabel: "I7"),
                BackingChordStep(semitoneOffset: 7, quality: .dom7, romanLabel: "V7")
            ]
        ),
        BackingTrackPreset(
            id: "pop-anthem",
            name: "Stadium Anthem (I–V–vi–IV)",
            subtitle: "Timeless 4-bar modern rock & acoustic pop progression",
            defaultPatternId: "rock-backbeat",
            recommendedScaleId: "major",
            bars: [
                BackingChordStep(semitoneOffset: 0, quality: .major, romanLabel: "I"),
                BackingChordStep(semitoneOffset: 7, quality: .major, romanLabel: "V"),
                BackingChordStep(semitoneOffset: 9, quality: .minor, romanLabel: "vi"),
                BackingChordStep(semitoneOffset: 5, quality: .major, romanLabel: "IV")
            ]
        ),
        BackingTrackPreset(
            id: "neosoul-minor",
            name: "Midnight Neo-Soul (im7–IV7–bVIImaj7–V7)",
            subtitle: "Lush Dorian pocket groove for expressive phrasing",
            defaultPatternId: "funk-pocket",
            recommendedScaleId: "dorian",
            bars: [
                BackingChordStep(semitoneOffset: 0, quality: .min7, romanLabel: "im7"),
                BackingChordStep(semitoneOffset: 5, quality: .dom7, romanLabel: "IV7"),
                BackingChordStep(semitoneOffset: 10, quality: .maj7, romanLabel: "bVIImaj7"),
                BackingChordStep(semitoneOffset: 7, quality: .dom7, romanLabel: "V7")
            ]
        ),
        BackingTrackPreset(
            id: "andalusian",
            name: "Spanish Andalusian Cadence (im–bVII–bVI–V7)",
            subtitle: "Fiery flamenco & harmonic minor guitar vamp",
            defaultPatternId: "bossa-nova",
            recommendedScaleId: "phrygian-dominant",
            bars: [
                BackingChordStep(semitoneOffset: 0, quality: .minor, romanLabel: "im"),
                BackingChordStep(semitoneOffset: 10, quality: .major, romanLabel: "bVII"),
                BackingChordStep(semitoneOffset: 8, quality: .major, romanLabel: "bVI"),
                BackingChordStep(semitoneOffset: 7, quality: .dom7, romanLabel: "V7")
            ]
        ),
        BackingTrackPreset(
            id: "jazz-251",
            name: "Jazz Club Turnaround (iim7–V7–Imaj7–vi7)",
            subtitle: "Smooth swing comping over classic jazz changes",
            defaultPatternId: "jazz-swing",
            recommendedScaleId: "major",
            bars: [
                BackingChordStep(semitoneOffset: 2, quality: .min7, romanLabel: "iim7"),
                BackingChordStep(semitoneOffset: 7, quality: .dom7, romanLabel: "V7"),
                BackingChordStep(semitoneOffset: 0, quality: .maj7, romanLabel: "Imaj7"),
                BackingChordStep(semitoneOffset: 9, quality: .min7, romanLabel: "vi7")
            ]
        ),
        BackingTrackPreset(
            id: "folk-campfire",
            name: "Acoustic Campfire (I–IV–I–V)",
            subtitle: "Warm open-chord strumming & Major Pentatonic fills",
            defaultPatternId: "pop-acoustic",
            recommendedScaleId: "major-pentatonic",
            bars: [
                BackingChordStep(semitoneOffset: 0, quality: .major, romanLabel: "I"),
                BackingChordStep(semitoneOffset: 5, quality: .major, romanLabel: "IV"),
                BackingChordStep(semitoneOffset: 0, quality: .major, romanLabel: "I"),
                BackingChordStep(semitoneOffset: 7, quality: .major, romanLabel: "V")
            ]
        )
    ]
}
