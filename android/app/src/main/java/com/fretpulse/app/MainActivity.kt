package com.fretpulse.app

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MicOff
import androidx.compose.material.icons.filled.MusicNote
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.fretpulse.app.audio.AndroidAudioStudio
import com.fretpulse.app.domain.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.sin

private val BgDeep = Color(0xFF0B0E18)
private val BgPanel = Color(0xFF141929)
private val BgCard = Color(0xFF1D2438)
private val Emerald = Color(0xFF1CEFA5)
private val CyanGlow = Color(0xFF2ED8FA)
private val Amber = Color(0xFFFABF48)
private val Coral = Color(0xFFFA6470)
private val TextMain = Color(0xFFF2F6FF)
private val TextMuted = Color(0xFF94A3C4)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            MaterialTheme(colorScheme = darkColorScheme(background = BgDeep, surface = BgPanel, primary = Emerald)) {
                FretPulseRootApp()
            }
        }
    }
}

@Composable
fun FretPulseRootApp() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val audio = remember { AndroidAudioStudio(scope) }
    DisposableEffect(Unit) { onDispose { audio.releaseAll() } }

    var selectedTab by remember { mutableIntStateOf(0) }
    var tuning by remember { mutableStateOf(TuningPreset.ALL[0]) }
    var headstock by remember { mutableStateOf(HeadstockStyle.THREE_BY_THREE) }
    var tunerMode by remember { mutableStateOf(TunerMode.AUTO) }
    var a4Hz by remember { mutableDoubleStateOf(440.0) }
    var isMicOn by remember { mutableStateOf(false) }
    var reading by remember { mutableStateOf<PitchReading?>(null) }
    var match by remember { mutableStateOf<StringMatch?>(null) }
    var vibratingIndex by remember { mutableIntStateOf(-1) }
    var vibrationEnergy by remember { mutableFloatStateOf(0f) }
    var animTime by remember { mutableFloatStateOf(0f) }

    // Metronome & Rhythm state
    var bpm by remember { mutableIntStateOf(110) }
    var isMetronomePlaying by remember { mutableStateOf(false) }
    var currentBeat by remember { mutableIntStateOf(0) }
    var beatFlash by remember { mutableFloatStateOf(0f) }
    var groove by remember { mutableStateOf(DrumGroove.ALL[0]) }
    var jamKey by remember { mutableStateOf(NoteName.A) }
    var isRhythmPlaying by remember { mutableStateOf(false) }
    var step16 by remember { mutableIntStateOf(0) }
    var barIdx by remember { mutableIntStateOf(0) }

    // 60 FPS frame ticker for vibrating strings, strobe & pendulum
    LaunchedEffect(Unit) {
        while (isActive) {
            delay(16)
            animTime += 0.016f
            if (vibrationEnergy > 0.01f) vibrationEnergy *= 0.94f else vibrationEnergy = 0f
            if (beatFlash > 0.01f) beatFlash *= 0.85f else beatFlash = 0f
        }
    }

    // Metronome loop
    LaunchedEffect(isMetronomePlaying, bpm) {
        if (!isMetronomePlaying) return@LaunchedEffect
        currentBeat = 0
        while (isActive && isMetronomePlaying) {
            val accent = currentBeat == 0
            audio.playPcm16(PitchAndSynth.metronomeClickPcm16(accent))
            beatFlash = if (accent) 1f else 0.45f
            delay((60_000L / bpm.coerceAtLeast(30)))
            currentBeat = (currentBeat + 1) % 4
        }
    }

    // Rhythm & Backing Jam loop
    LaunchedEffect(isRhythmPlaying, bpm, groove, jamKey) {
        if (!isRhythmPlaying) return@LaunchedEffect
        step16 = 0
        val bluesOffsets = intArrayOf(0, 5, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7)
        while (isActive && isRhythmPlaying) {
            val chordRootPc = (jamKey.pc + bluesOffsets[barIdx % bluesOffsets.size]) % 12
            val bass = if (step16 == 0) 36 + chordRootPc else if (step16 == 8) 43 + chordRootPc else null
            val chord = if (step16 == 0 || step16 == 6 || step16 == 10) {
                intArrayOf(48 + chordRootPc, 52 + chordRootPc, 55 + chordRootPc, 58 + chordRootPc)
            } else null
            audio.playPcm16(
                PitchAndSynth.drumAndBassStepPcm16(
                    groove.kick[step16],
                    groove.snare[step16],
                    groove.hiHat[step16],
                    bass,
                    chord
                )
            )
            if (step16 % 4 == 0) beatFlash = if (step16 == 0) 0.85f else 0.35f
            delay((15_000L / bpm.coerceAtLeast(30)))
            step16 = (step16 + 1) % 16
            if (step16 == 0) barIdx = (barIdx + 1) % bluesOffsets.size
        }
    }

    val micPermLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) {
            isMicOn = audio.startMicCapture({ a4Hz }) { r ->
                reading = r
                val m = PitchAndSynth.matchString(r.frequency, tuning, a4Hz)
                match = m
                if (m != null) {
                    vibratingIndex = m.spec.index
                    vibrationEnergy = 0.9f
                }
            }
        }
    }

    val smoothedCents by animateFloatAsState(
        targetValue = (if (tunerMode == TunerMode.PRO) reading?.chromaticCents else match?.cents)?.toFloat() ?: 0f,
        label = "cents"
    )

    Scaffold(
        containerColor = BgDeep,
        topBar = {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .background(BgPanel)
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("FretPulse", color = TextMain, fontSize = 19.sp, fontWeight = FontWeight.Black)
                    Text(
                        "v1.0.0",
                        color = Emerald,
                        fontSize = 11.sp,
                        fontFamily = FontFamily.Monospace,
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .background(Emerald.copy(alpha = 0.16f))
                            .padding(horizontal = 7.dp, vertical = 2.dp)
                    )
                }

                IconButton(
                    onClick = {
                        if (isMicOn) {
                            audio.stopMicCapture()
                            isMicOn = false
                        } else if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                            isMicOn = audio.startMicCapture({ a4Hz }) { r ->
                                reading = r
                                match = PitchAndSynth.matchString(r.frequency, tuning, a4Hz)?.also {
                                    vibratingIndex = it.spec.index
                                    vibrationEnergy = 0.9f
                                }
                            }
                        } else {
                            micPermLauncher.launch(Manifest.permission.RECORD_AUDIO)
                        }
                    }
                ) {
                    Icon(
                        imageVector = if (isMicOn) Icons.Default.Mic else Icons.Default.MicOff,
                        contentDescription = "Microphone",
                        tint = if (isMicOn) Emerald else TextMuted
                    )
                }
            }
        },
        bottomBar = {
            NavigationBar(containerColor = BgPanel) {
                val items = listOf(
                    "Tuner" to Icons.Default.Tune,
                    "Metronome" to Icons.Default.Speed,
                    "Rhythm" to Icons.Default.GraphicEq,
                    "Chords" to Icons.Default.MusicNote,
                    "Scales" to Icons.Default.PlayArrow
                )
                items.forEachIndexed { idx, (label, icon) ->
                    NavigationBarItem(
                        selected = selectedTab == idx,
                        onClick = { selectedTab = idx },
                        icon = { Icon(icon, contentDescription = label) },
                        label = { Text(label, fontSize = 11.sp) }
                    )
                }
            }
        }
    ) { innerPadding ->
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .background(
                    if (beatFlash > 0.02f) {
                        Brush.verticalGradient(listOf(Emerald.copy(alpha = 0.22f * beatFlash), BgDeep))
                    } else {
                        Brush.verticalGradient(listOf(BgDeep, BgDeep))
                    }
                )
        ) {
            when (selectedTab) {
                0 -> TunerTabAndroid(
                    tuning = tuning,
                    onTuningChange = { tuning = it; headstock = it.defaultHeadstock },
                    headstock = headstock,
                    onHeadstockToggle = {
                        headstock = if (headstock == HeadstockStyle.THREE_BY_THREE) HeadstockStyle.SIX_IN_LINE else HeadstockStyle.THREE_BY_THREE
                    },
                    mode = tunerMode,
                    onModeChange = { tunerMode = it },
                    smoothedCents = smoothedCents,
                    reading = reading,
                    match = match,
                    vibratingIndex = vibratingIndex,
                    vibrationEnergy = vibrationEnergy,
                    animTime = animTime,
                    onPluckString = { idx ->
                        val spec = tuning.strings[idx]
                        val hz = spec.frequency(a4Hz)
                        audio.playPcm16(PitchAndSynth.guitarPluckPcm16(hz, 1.9))
                        vibratingIndex = idx
                        vibrationEnergy = 1f
                        reading = PitchReading(hz, 0.99, 0.85, spec.midi, NoteName.fromMidi(spec.midi), MusicMath.octave(spec.midi), 0.0)
                        match = StringMatch(spec, hz, 0.0)
                    },
                    onRunDemo = {
                        scope.launch {
                            val idx = (tuning.strings.indices).random()
                            val spec = tuning.strings[idx]
                            val targetHz = spec.frequency(a4Hz)
                            val startCents = -24.0
                            audio.playPcm16(PitchAndSynth.guitarPluckPcm16(targetHz * 2.0.pow(startCents / 1200.0), 1.5))
                            for (step in 1..55) {
                                val p = step / 55.0
                                val c = startCents * (1.0 - p).pow(3.0)
                                val hz = targetHz * 2.0.pow(c / 1200.0)
                                reading = PitchReading(hz, 0.98, 0.8, spec.midi, NoteName.fromMidi(spec.midi), MusicMath.octave(spec.midi), c)
                                match = StringMatch(spec, targetHz, c)
                                vibratingIndex = idx
                                vibrationEnergy = 0.9f
                                delay(35)
                            }
                            audio.playPcm16(PitchAndSynth.guitarPluckPcm16(targetHz, 1.8))
                        }
                    }
                )
                1 -> MetronomeTabAndroid(
                    bpm = bpm,
                    onBpmChange = { bpm = it.coerceIn(30, 260) },
                    isPlaying = isMetronomePlaying,
                    onToggle = { isRhythmPlaying = false; isMetronomePlaying = !isMetronomePlaying },
                    currentBeat = currentBeat,
                    animTime = animTime
                )
                2 -> RhythmTabAndroid(
                    bpm = bpm,
                    groove = groove,
                    onGrooveChange = { groove = it; bpm = it.bpm },
                    jamKey = jamKey,
                    onKeyChange = { jamKey = it },
                    isPlaying = isRhythmPlaying,
                    onToggle = { isMetronomePlaying = false; isRhythmPlaying = !isRhythmPlaying },
                    step16 = step16,
                    barIdx = barIdx
                )
                3 -> ChordsTabAndroid(audio = audio)
                else -> ScalesTabAndroid(audio = audio)
            }
        }
    }
}

@Composable
private fun TunerTabAndroid(
    tuning: TuningPreset,
    onTuningChange: (TuningPreset) -> Unit,
    headstock: HeadstockStyle,
    onHeadstockToggle: () -> Unit,
    mode: TunerMode,
    onModeChange: (TunerMode) -> Unit,
    smoothedCents: Float,
    reading: PitchReading?,
    match: StringMatch?,
    vibratingIndex: Int,
    vibrationEnergy: Float,
    animTime: Float,
    onPluckString: (Int) -> Unit,
    onRunDemo: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Mode Selector + Headstock Toggle
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
            TunerMode.entries.forEach { m ->
                FilterChip(
                    selected = mode == m,
                    onClick = { onModeChange(m) },
                    label = { Text(m.title) }
                )
            }
            Spacer(Modifier.weight(1f))
            AssistChip(onClick = onHeadstockToggle, label = { Text(headstock.title, fontSize = 11.sp) })
        }

        // Tuning Horizontal Pills
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            TuningPreset.ALL.forEach { preset ->
                FilterChip(
                    selected = tuning.id == preset.id,
                    onClick = { onTuningChange(preset) },
                    label = { Text(preset.name, fontSize = 12.sp) }
                )
            }
        }

        // Precision Gauge + Optional Pro Strobe
        val inTune = reading != null && abs(smoothedCents) <= 3.5f
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(20.dp))
                .background(BgPanel)
                .padding(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            if (mode == TunerMode.PRO) {
                Canvas(modifier = Modifier.fillMaxWidth().height(34.dp).clip(RoundedCornerShape(8.dp)).background(Color.Black)) {
                    val shift = ((animTime * smoothedCents * 18f) % 44f + 44f) % 44f
                    for (i in -1..16) {
                        drawRoundRect(
                            color = if (inTune) Emerald else CyanGlow,
                            topLeft = Offset(i * 44f + shift, 5f),
                            size = Size(22f, size.height - 10f),
                            cornerRadius = CornerRadius(6f, 6f)
                        )
                    }
                }
                Spacer(Modifier.height(8.dp))
            }

            Text(
                text = match?.spec?.fullLabel ?: "—",
                color = if (inTune) Emerald else TextMain,
                fontSize = 52.sp,
                fontWeight = FontWeight.Black
            )
            Text(
                text = if (reading == null) "Tap a string or enable Mic" else "%+.1f¢ · %.1f Hz · %s".format(smoothedCents, reading.frequency, match?.instruction ?: ""),
                color = if (inTune) Emerald else Amber,
                fontSize = 13.sp,
                fontFamily = FontFamily.Monospace
            )
        }

        // Animated Guitar Headstock Canvas with Vibrating Strings
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(265.dp)
                .clip(RoundedCornerShape(20.dp))
                .background(BgPanel)
                .padding(12.dp)
        ) {
            Canvas(modifier = Modifier.fillMaxSize()) {
                val w = size.width
                val h = size.height
                val nutY = h * 0.68f
                val head = Path().apply {
                    moveTo(w * 0.34f, nutY)
                    lineTo(w * 0.27f, h * 0.14f)
                    lineTo(w * 0.50f, h * 0.05f)
                    lineTo(w * 0.73f, h * 0.14f)
                    lineTo(w * 0.66f, nutY)
                    close()
                }
                drawPath(head, Color(0xFF3A271F))
                drawRoundRect(Color(0xFFF2E8D1), Offset(w * 0.33f, nutY - 4f), Size(w * 0.34f, 8f), CornerRadius(4f, 4f))

                val cnt = tuning.strings.size
                val half = cnt / 2
                tuning.strings.forEachIndexed { i, spec ->
                    val frac = if (cnt > 1) i.toFloat() / (cnt - 1) else 0.5f
                    val nutX = w * (0.36f + 0.28f * frac)
                    val botX = w * (0.34f + 0.32f * frac)
                    val postY: Float
                    val postX: Float
                    if (headstock == HeadstockStyle.THREE_BY_THREE) {
                        if (i < half) {
                            val r = if (half > 1) i.toFloat() / (half - 1) else 0.5f
                            postY = h * (0.50f - r * 0.30f)
                            postX = w * (0.38f + r * 0.04f)
                        } else {
                            val r = if (cnt - half > 1) (cnt - 1 - i).toFloat() / (cnt - half - 1) else 0.5f
                            postY = h * (0.50f - r * 0.30f)
                            postX = w * (0.62f - r * 0.04f)
                        }
                    } else {
                        postY = h * (0.54f - frac * 0.40f)
                        postX = nutX - 5f
                    }

                    val isMatched = match?.spec?.index == i
                    val col = if (isMatched) (if (inTune) Emerald else Amber) else TextMain
                    drawCircle(col, radius = if (isMatched) 11f else 8f, center = Offset(postX, postY))

                    val strPath = Path().apply {
                        moveTo(botX, h)
                        if (vibratingIndex == i && vibrationEnergy > 0.02f) {
                            for (seg in 1..20) {
                                val t = seg / 20f
                                val y = h + (nutY - h) * t
                                val wave = sin(animTime * 48f + t * PI.toFloat() * 3f) * sin(t * PI.toFloat()) * 9f * vibrationEnergy
                                lineTo(botX + (nutX - botX) * t + wave, y)
                            }
                        } else {
                            lineTo(nutX, nutY)
                        }
                        lineTo(postX, postY)
                    }
                    drawPath(strPath, col, style = androidx.compose.ui.graphics.drawscope.Stroke(width = 2.5f + spec.gauge * 3.5f, cap = StrokeCap.Round))
                }
            }
        }

        // Interactive String Pluck Buttons + Demo Button
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
            tuning.strings.forEach { spec ->
                val active = match?.spec?.index == spec.index
                Button(
                    onClick = { onPluckString(spec.index) },
                    modifier = Modifier.weight(1f),
                    contentPadding = PaddingValues(vertical = 8.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = if (active) Emerald else BgCard)
                ) {
                    Text(spec.fullLabel, color = if (active) BgDeep else TextMain, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                }
            }
        }

        Button(
            onClick = onRunDemo,
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = CyanGlow)
        ) {
            Text("✨ Simulate Detuned Pluck -> Auto Tune-In", color = BgDeep, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun MetronomeTabAndroid(
    bpm: Int,
    onBpmChange: (Int) -> Unit,
    isPlaying: Boolean,
    onToggle: () -> Unit,
    currentBeat: Int,
    animTime: Float
) {
    Column(
        modifier = Modifier.fillMaxSize().padding(18.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(16.dp)
    ) {
        Text("$bpm BPM", color = TextMain, fontSize = 54.sp, fontWeight = FontWeight.Black)

        Canvas(modifier = Modifier.fillMaxWidth().height(210.dp).clip(RoundedCornerShape(20.dp)).background(BgPanel)) {
            val px = size.width * 0.5f
            val py = size.height * 0.88f
            val arm = size.height * 0.72f
            val ang = -PI.toFloat() * 0.5f + (if (isPlaying) sin(animTime * bpm / 60f * PI.toFloat()) * 0.6f else 0f)
            val tx = px + cos(ang) * arm
            val ty = py + sin(ang) * arm
            drawLine(Emerald, Offset(px, py), Offset(tx, ty), strokeWidth = 10f, cap = StrokeCap.Round)
            drawCircle(CyanGlow, radius = 22f, center = Offset(px + cos(ang) * arm * 0.65f, py + sin(ang) * arm * 0.65f))
        }

        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            for (b in 0..3) {
                val active = isPlaying && currentBeat == b
                Box(
                    modifier = Modifier
                        .size(if (active) 54.dp else 46.dp)
                        .clip(CircleShape)
                        .background(if (active) Emerald else BgCard),
                    contentAlignment = Alignment.Center
                ) {
                    Text("${b + 1}", color = if (active) BgDeep else TextMain, fontWeight = FontWeight.Black)
                }
            }
        }

        Slider(value = bpm.toFloat(), onValueChange = { onBpmChange(it.toInt()) }, valueRange = 30f..260f)

        Button(
            onClick = onToggle,
            modifier = Modifier.fillMaxWidth().height(54.dp),
            colors = ButtonDefaults.buttonColors(containerColor = if (isPlaying) Coral else Emerald)
        ) {
            Icon(if (isPlaying) Icons.Default.Stop else Icons.Default.PlayArrow, contentDescription = null, tint = BgDeep)
            Spacer(Modifier.width(8.dp))
            Text(if (isPlaying) "STOP METRONOME" else "START METRONOME", color = BgDeep, fontWeight = FontWeight.Black)
        }
    }
}

@Composable
private fun RhythmTabAndroid(
    bpm: Int,
    groove: DrumGroove,
    onGrooveChange: (DrumGroove) -> Unit,
    jamKey: NoteName,
    onKeyChange: (NoteName) -> Unit,
    isPlaying: Boolean,
    onToggle: () -> Unit,
    step16: Int,
    barIdx: Int
) {
    Column(
        modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Text("Rhythm Drum Beats & 12-Bar Jam Track", color = TextMain, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            DrumGroove.ALL.forEach { g ->
                FilterChip(selected = groove.id == g.id, onClick = { onGrooveChange(g) }, label = { Text(g.name) })
            }
        }
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            NoteName.entries.forEach { n ->
                FilterChip(selected = jamKey == n, onClick = { onKeyChange(n) }, label = { Text("Key ${n.label}") })
            }
        }

        Button(
            onClick = onToggle,
            modifier = Modifier.fillMaxWidth().height(52.dp),
            colors = ButtonDefaults.buttonColors(containerColor = if (isPlaying) Coral else Emerald)
        ) {
            Text(if (isPlaying) "⏹ Stop Jam ($bpm BPM · Bar ${barIdx + 1})" else "▶ Play Groove + Bass & Chords ($bpm BPM)", color = BgDeep, fontWeight = FontWeight.Black)
        }

        // Strumming Pattern Bar
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.fillMaxWidth()) {
            groove.strum.forEachIndexed { idx, arrow ->
                val hit = isPlaying && (step16 / 2 == idx)
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (hit) Emerald else BgPanel)
                        .padding(vertical = 10.dp),
                    contentAlignment = Alignment.Center
                ) {
                    Text(arrow, color = if (hit) BgDeep else CyanGlow, fontSize = 18.sp, fontWeight = FontWeight.Black)
                }
            }
        }

        // 16-Step Matrix Preview
        Column(modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(BgPanel).padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("KICK" to groove.kick, "SNARE" to groove.snare, "HI-HAT" to groove.hiHat).forEach { (name, arr) ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text(name, color = TextMuted, fontSize = 10.sp, modifier = Modifier.width(44.dp))
                    for (s in 0 until 16) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(22.dp)
                                .clip(RoundedCornerShape(4.dp))
                                .background(if (arr[s]) Emerald else BgCard)
                                .border(if (isPlaying && step16 == s) 1.5.dp else 0.dp, Color.White, RoundedCornerShape(4.dp))
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ChordsTabAndroid(audio: AndroidAudioStudio) {
    var root by remember { mutableStateOf(NoteName.C) }
    var quality by remember { mutableStateOf(ChordQuality.MAJOR) }
    val voicings = remember(root, quality) { ChordLibrary.voicings(root, quality) }

    Column(modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            NoteName.entries.forEach { n ->
                FilterChip(selected = root == n, onClick = { root = n }, label = { Text(n.label) })
            }
        }
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            ChordQuality.entries.forEach { q ->
                FilterChip(selected = quality == q, onClick = { quality = q }, label = { Text("${root.label}${q.suffix}") })
            }
        }
        voicings.forEach { v ->
            Column(
                modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(BgPanel).padding(16.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Text("${root.label}${quality.suffix} — ${v.title}", color = TextMain, fontSize = 17.sp, fontWeight = FontWeight.Bold)
                Text("Frets: ${v.frets.joinToString(" ") { if (it < 0) "X" else it.toString() }}", color = Emerald, fontFamily = FontFamily.Monospace)
                Spacer(Modifier.height(8.dp))
                Button(onClick = { audio.playPcm16(PitchAndSynth.chordStrumPcm16(v.midiNotes())) }) {
                    Text("🔊 Strum Voicing", color = BgDeep, fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

@Composable
private fun ScalesTabAndroid(audio: AndroidAudioStudio) {
    var root by remember { mutableStateOf(NoteName.A) }
    var scale by remember { mutableStateOf(ScaleDef.ALL[2]) }
    val std = intArrayOf(40, 45, 50, 55, 59, 64)

    Column(modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            NoteName.entries.forEach { n ->
                FilterChip(selected = root == n, onClick = { root = n }, label = { Text(n.label) })
            }
        }
        Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            ScaleDef.ALL.forEach { s ->
                FilterChip(selected = scale.id == s.id, onClick = { scale = s }, label = { Text(s.name) })
            }
        }
        Button(
            onClick = {
                val base = 48 + root.pc
                val notes = scale.intervals.map { base + it }.plus(base + 12).toIntArray()
                audio.playPcm16(PitchAndSynth.chordStrumPcm16(notes, spreadMs = 160.0))
            },
            modifier = Modifier.fillMaxWidth()
        ) {
            Text("▶ Play ${root.label} ${scale.name}", color = BgDeep, fontWeight = FontWeight.Bold)
        }

        // Scrollable 12-Fret Interactive Neck
        Column(modifier = Modifier.horizontalScroll(rememberScrollState()).clip(RoundedCornerShape(16.dp)).background(BgPanel).padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            for (sIdx in 5 downTo 0) {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    for (fret in 0..12) {
                        val midi = std[sIdx] + fret
                        val deg = scale.degreeForMidi(midi, root)
                        val isRoot = (midi % 12) == root.pc
                        Box(
                            modifier = Modifier
                                .size(34.dp)
                                .clip(CircleShape)
                                .background(if (deg != null) (if (isRoot) Emerald else CyanGlow) else BgCard)
                                .clickable { audio.playPcm16(PitchAndSynth.guitarPluckPcm16(MusicMath.frequencyForMidi(midi.toDouble()), 1.4)) },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(deg?.let { NoteName.fromMidi(midi).label } ?: "$fret", color = if (deg != null) BgDeep else TextMuted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }
}
