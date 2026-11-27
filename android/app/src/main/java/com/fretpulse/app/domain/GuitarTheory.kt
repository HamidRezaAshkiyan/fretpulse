package com.fretpulse.app.domain

import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.pow
import kotlin.math.roundToInt

enum class NoteName(val pc: Int, val label: String) {
    C(0, "C"), C_SHARP(1, "C#"), D(2, "D"), D_SHARP(3, "D#"),
    E(4, "E"), F(5, "F"), F_SHARP(6, "F#"), G(7, "G"),
    G_SHARP(8, "G#"), A(9, "A"), A_SHARP(10, "A#"), B(11, "B");

    companion object {
        fun fromMidi(midi: Int): NoteName = entries[((midi % 12) + 12) % 12]
    }
}

object MusicMath {
    fun frequencyForMidi(midi: Double, a4Hz: Double = 440.0): Double =
        a4Hz * 2.0.pow((midi - 69.0) / 12.0)

    fun midiFloatForFreq(freq: Double, a4Hz: Double = 440.0): Double =
        69.0 + 12.0 * (ln(freq.coerceAtLeast(1.0) / a4Hz) / ln(2.0))

    fun octave(midi: Int): Int = (midi / 12) - 1

    fun centsDiff(freq: Double, target: Double): Double =
        if (freq > 0.0 && target > 0.0) 1200.0 * (ln(freq / target) / ln(2.0)) else 0.0
}

enum class HeadstockStyle(val title: String) {
    THREE_BY_THREE("3+3 Acoustic"),
    SIX_IN_LINE("6-in-Line Strat")
}

enum class TunerMode(val title: String) {
    AUTO("Auto"), MANUAL("Manual"), PRO("Pro Strobe")
}

data class GuitarStringSpec(
    val index: Int,
    val stringNumber: Int,
    val midi: Int,
    val gauge: Float
) {
    val noteLabel: String get() = NoteName.fromMidi(midi).label
    val fullLabel: String get() = "${noteLabel}${MusicMath.octave(midi)}"
    fun frequency(a4Hz: Double = 440.0): Double = MusicMath.frequencyForMidi(midi.toDouble(), a4Hz)
}

data class TuningPreset(
    val id: String,
    val name: String,
    val subtitle: String,
    val defaultHeadstock: HeadstockStyle,
    val strings: List<GuitarStringSpec>
) {
    companion object {
        val ALL: List<TuningPreset> = listOf(
            make("standard", "Standard", "E2 · A2 · D3 · G3 · B3 · E4", HeadstockStyle.THREE_BY_THREE, intArrayOf(40, 45, 50, 55, 59, 64)),
            make("drop-d", "Drop D", "D2 · A2 · D3 · G3 · B3 · E4", HeadstockStyle.SIX_IN_LINE, intArrayOf(38, 45, 50, 55, 59, 64)),
            make("eb", "Half-Step Down (Eb)", "Eb2 · Ab2 · Db3 · Gb3 · Bb3 · Eb4", HeadstockStyle.SIX_IN_LINE, intArrayOf(39, 44, 49, 54, 58, 63)),
            make("dadgad", "DADGAD", "D2 · A2 · D3 · G3 · A3 · D4", HeadstockStyle.THREE_BY_THREE, intArrayOf(38, 45, 50, 55, 57, 62)),
            make("open-g", "Open G", "D2 · G2 · D3 · G3 · B3 · D4", HeadstockStyle.THREE_BY_THREE, intArrayOf(38, 43, 50, 55, 59, 62)),
            make("open-d", "Open D", "D2 · A2 · D3 · F#3 · A3 · D4", HeadstockStyle.THREE_BY_THREE, intArrayOf(38, 45, 50, 54, 57, 62)),
            make("bass", "Bass 4-String", "E1 · A1 · D2 · G2", HeadstockStyle.SIX_IN_LINE, intArrayOf(28, 33, 38, 43)),
            make("ukulele", "Ukulele", "G4 · C4 · E4 · A4", HeadstockStyle.THREE_BY_THREE, intArrayOf(67, 60, 64, 69))
        )

        private fun make(id: String, name: String, sub: String, hs: HeadstockStyle, midis: IntArray): TuningPreset {
            val list = midis.mapIndexed { idx, m ->
                val frac = if (midis.size > 1) idx.toFloat() / (midis.size - 1) else 0.5f
                GuitarStringSpec(idx, midis.size - idx, m, 1.0f - frac * 0.6f)
            }
            return TuningPreset(id, name, sub, hs, list)
        }
    }
}

enum class ChordQuality(val suffix: String, val fullName: String, val intervals: IntArray) {
    MAJOR("", "Major", intArrayOf(0, 4, 7)),
    MINOR("m", "Minor", intArrayOf(0, 3, 7)),
    DOM7("7", "Dominant 7th", intArrayOf(0, 4, 7, 10)),
    MAJ7("maj7", "Major 7th", intArrayOf(0, 4, 7, 11)),
    MIN7("m7", "Minor 7th", intArrayOf(0, 3, 7, 10)),
    SUS2("sus2", "Suspended 2nd", intArrayOf(0, 2, 7)),
    SUS4("sus4", "Suspended 4th", intArrayOf(0, 5, 7)),
    ADD9("add9", "Add 9", intArrayOf(0, 2, 4, 7)),
    DIM("dim", "Diminished", intArrayOf(0, 3, 6)),
    POWER5("5", "Power Chord", intArrayOf(0, 7))
}

data class ChordVoicing(val title: String, val frets: IntArray) {
    val baseFret: Int
        get() {
            val pos = frets.filter { it > 0 }
            if (pos.isEmpty()) return 1
            return if (pos.max() <= 4) 1 else pos.min()
        }

    fun midiNotes(): IntArray {
        val std = intArrayOf(40, 45, 50, 55, 59, 64)
        return frets.toList().mapIndexedNotNull { idx, f -> if (f >= 0) std[idx] + f else null }.toIntArray()
    }
}

object ChordLibrary {
    fun voicings(root: NoteName, q: ChordQuality): List<ChordVoicing> {
        val list = mutableListOf<ChordVoicing>()
        openVoicing(root, q)?.let { list.add(it) }
        val eFret = ((root.pc - NoteName.E.pc + 12) % 12).let { if (it == 0) 12 else it }
        list.add(
            when (q) {
                ChordQuality.MINOR -> ChordVoicing("6th-Str Barre (${eFret}fr)", intArrayOf(eFret, eFret + 2, eFret + 2, eFret, eFret, eFret))
                ChordQuality.DOM7 -> ChordVoicing("6th-Str Barre (${eFret}fr)", intArrayOf(eFret, eFret + 2, eFret, eFret + 1, eFret, eFret))
                ChordQuality.MIN7 -> ChordVoicing("6th-Str Barre (${eFret}fr)", intArrayOf(eFret, eFret + 2, eFret, eFret, eFret, eFret))
                else -> ChordVoicing("6th-Str Barre (${eFret}fr)", intArrayOf(eFret, eFret + 2, eFret + 2, eFret + 1, eFret, eFret))
            }
        )
        return list
    }

    private fun openVoicing(root: NoteName, q: ChordQuality): ChordVoicing? = when (root to q) {
        NoteName.C to ChordQuality.MAJOR -> ChordVoicing("Open Position", intArrayOf(-1, 3, 2, 0, 1, 0))
        NoteName.D to ChordQuality.MAJOR -> ChordVoicing("Open Position", intArrayOf(-1, -1, 0, 2, 3, 2))
        NoteName.D to ChordQuality.MINOR -> ChordVoicing("Open Position", intArrayOf(-1, -1, 0, 2, 3, 1))
        NoteName.E to ChordQuality.MAJOR -> ChordVoicing("Open Position", intArrayOf(0, 2, 2, 1, 0, 0))
        NoteName.E to ChordQuality.MINOR -> ChordVoicing("Open Position", intArrayOf(0, 2, 2, 0, 0, 0))
        NoteName.G to ChordQuality.MAJOR -> ChordVoicing("Open Position", intArrayOf(3, 2, 0, 0, 0, 3))
        NoteName.A to ChordQuality.MAJOR -> ChordVoicing("Open Position", intArrayOf(-1, 0, 2, 2, 2, 0))
        NoteName.A to ChordQuality.MINOR -> ChordVoicing("Open Position", intArrayOf(-1, 0, 2, 2, 1, 0))
        else -> null
    }

    fun identifyChords(frets: IntArray): List<String> {
        val std = intArrayOf(40, 45, 50, 55, 59, 64)
        val midis = frets.toList().mapIndexedNotNull { idx, f -> if (idx < 6 && f >= 0) std[idx] + f else null }
        if (midis.size < 2) return emptyList()
        val bassPc = ((midis.min() % 12) + 12) % 12
        val pcs = midis.map { ((it % 12) + 12) % 12 }.toSet()
        if (pcs.size < 2) return emptyList()

        val matches = mutableListOf<Pair<String, Int>>()
        for (r in NoteName.entries) {
            for (q in ChordQuality.entries) {
                val template = q.intervals.map { (r.pc + it) % 12 }.toSet()
                if (pcs == template) {
                    val slash = bassPc != r.pc
                    val sym = if (slash) "${r.label}${q.suffix}/${NoteName.fromMidi(bassPc).label}" else "${r.label}${q.suffix}"
                    matches.add(sym to (if (slash) 80 else 110))
                }
            }
        }
        return matches.sortedByDescending { it.second }.map { it.first }
    }
}

data class ScaleDef(val id: String, val name: String, val mood: String, val intervals: IntArray, val degrees: List<String>) {
    companion object {
        val ALL = listOf(
            ScaleDef("major", "Major (Ionian)", "Bright & uplifting", intArrayOf(0, 2, 4, 5, 7, 9, 11), listOf("R", "2", "3", "4", "5", "6", "7")),
            ScaleDef("minor", "Natural Minor", "Expressive & modern rock", intArrayOf(0, 2, 3, 5, 7, 8, 10), listOf("R", "2", "b3", "4", "5", "b6", "b7")),
            ScaleDef("min-pent", "Minor Pentatonic", "Essential guitar soloing", intArrayOf(0, 3, 5, 7, 10), listOf("R", "b3", "4", "5", "b7")),
            ScaleDef("maj-pent", "Major Pentatonic", "Warm soul & country", intArrayOf(0, 2, 4, 7, 9), listOf("R", "2", "3", "5", "6")),
            ScaleDef("blues", "Blues Scale", "Soulful bends with b5", intArrayOf(0, 3, 5, 6, 7, 10), listOf("R", "b3", "4", "b5", "5", "b7")),
            ScaleDef("dorian", "Dorian Mode", "Funk & Latin minor groove", intArrayOf(0, 2, 3, 5, 7, 9, 10), listOf("R", "2", "b3", "4", "5", "6", "b7")),
            ScaleDef("phrygian-dom", "Phrygian Dominant", "Spanish Flamenco fire", intArrayOf(0, 1, 4, 5, 7, 8, 10), listOf("R", "b2", "3", "4", "5", "b6", "b7"))
        )
    }

    fun degreeForMidi(midi: Int, root: NoteName): String? {
        val rel = (((midi % 12) + 12) % 12 - root.pc + 12) % 12
        val idx = intervals.indexOf(rel)
        return if (idx >= 0) degrees[idx] else null
    }
}

data class DrumGroove(
    val id: String,
    val name: String,
    val bpm: Int,
    val kick: BooleanArray,
    val snare: BooleanArray,
    val hiHat: BooleanArray,
    val strum: List<String>
) {
    companion object {
        private fun p(s: String) = s.filter { it != ' ' }.map { it == 'X' }.toBooleanArray()
        val ALL = listOf(
            DrumGroove("rock", "Rock Backbeat", 112, p("X... ..X. X.X. ...."), p(".... X... .... X..."), p("X.X. X.X. X.X. X.X."), listOf("↓", "·", "↓", "↑", "·", "↑", "↓", "↑")),
            DrumGroove("blues", "Blues Shuffle", 96, p("X... .... X..X ...."), p(".... X..X .... X..."), p("X.X. X.X. X.X. X.X."), listOf("↓", "↑", "↓", "↑", "↓", "↑", "↓", "↑")),
            DrumGroove("funk", "Funk Pocket", 102, p("X..X .... ..X. .X.."), p(".... X..X .X.. X..X"), p("XXXX XXXX XXXX XXXX"), listOf("↓", "↑", "✕", "↑", "↓", "✕", "↓", "↑")),
            DrumGroove("bossa", "Bossa Acoustic", 116, p("X..X X..X X..X X..X"), p(".... ..X. .... X..."), p("X.X. X.X. X.X. X.X."), listOf("↓", "·", "↑", "↑", "·", "↑", "↓", "·"))
        )
    }
}
