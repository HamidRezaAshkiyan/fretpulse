// FretPulse v1.0.0 — Web Audio Guitar Studio & iOS PWA Engine

const NOTES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];

const TUNINGS = [
  { id: 'standard', name: 'Standard (E A D G B E)', hs: '3x3', midis: [40, 45, 50, 55, 59, 64] },
  { id: 'drop-d', name: 'Drop D (D A D G B E)', hs: 'strat', midis: [38, 45, 50, 55, 59, 64] },
  { id: 'eb', name: 'Half-Step Down (Eb)', hs: 'strat', midis: [39, 44, 49, 54, 58, 63] },
  { id: 'dadgad', name: 'DADGAD Celtic', hs: '3x3', midis: [38, 45, 50, 55, 57, 62] },
  { id: 'open-g', name: 'Open G Slide', hs: '3x3', midis: [38, 43, 50, 55, 59, 62] },
  { id: 'open-d', name: 'Open D Folk', hs: '3x3', midis: [38, 45, 50, 54, 57, 62] },
  { id: 'bass', name: '4-String Bass (E A D G)', hs: 'strat', midis: [28, 33, 38, 43] },
  { id: 'ukulele', name: 'Ukulele (G C E A)', hs: '3x3', midis: [67, 60, 64, 69] }
];

const CHORD_QUALITIES = [
  { id: 'maj', suffix: '', name: 'Major', iv: [0, 4, 7] },
  { id: 'min', suffix: 'm', name: 'Minor', iv: [0, 3, 7] },
  { id: '7', suffix: '7', name: 'Dominant 7th', iv: [0, 4, 7, 10] },
  { id: 'maj7', suffix: 'maj7', name: 'Major 7th', iv: [0, 4, 7, 11] },
  { id: 'm7', suffix: 'm7', name: 'Minor 7th', iv: [0, 3, 7, 10] },
  { id: 'sus2', suffix: 'sus2', name: 'Sus 2', iv: [0, 2, 7] },
  { id: 'sus4', suffix: 'sus4', name: 'Sus 4', iv: [0, 5, 7] },
  { id: '5', suffix: '5', name: 'Power 5', iv: [0, 7] }
];

const SCALES = [
  { id: 'min-pent', name: 'Minor Pentatonic', iv: [0, 3, 5, 7, 10] },
  { id: 'major', name: 'Major (Ionian)', iv: [0, 2, 4, 5, 7, 9, 11] },
  { id: 'minor', name: 'Natural Minor (Aeolian)', iv: [0, 2, 3, 5, 7, 8, 10] },
  { id: 'blues', name: 'Blues Scale', iv: [0, 3, 5, 6, 7, 10] },
  { id: 'dorian', name: 'Dorian Mode', iv: [0, 2, 3, 5, 7, 9, 10] },
  { id: 'mixolydian', name: 'Mixolydian Mode', iv: [0, 2, 4, 5, 7, 9, 10] },
  { id: 'phrygian-dom', name: 'Phrygian Dominant', iv: [0, 1, 4, 5, 7, 8, 10] }
];

const GROOVES = [
  { id: 'rock', name: 'Classic Rock Backbeat', bpm: 112, k: 'X.....X.X.X.....', s: '....X.......X...', h: 'X.X.X.X.X.X.X.X.', strum: ['↓', '·', '↓', '↑', '·', '↑', '↓', '↑'] },
  { id: 'blues', name: 'Texas Blues Shuffle', bpm: 96, k: 'X.......X..X....', s: '....X..X....X...', h: 'X.X.X.X.X.X.X.X.', strum: ['↓', '↑', '↓', '↑', '↓', '↑', '↓', '↑'] },
  { id: 'funk', name: 'Tight Funk Pocket', bpm: 102, k: 'X..X......X..X..', s: '....X..X.X..X..X', h: 'XXXXXXXXXXXXXXXX', strum: ['↓', '↑', '✕', '↑', '↓', '✕', '↓', '↑'] },
  { id: 'bossa', name: 'Rio Acoustic Bossa', bpm: 116, k: 'X..XX..XX..XX..X', s: '......X.....X...', h: 'X.X.X.X.X.X.X.X.', strum: ['↓', '·', '↑', '↑', '·', '↑', '↓', '·'] }
].map((g) => ({
  ...g,
  kick: [...g.k].map((c) => c === 'X'),
  snare: [...g.s].map((c) => c === 'X'),
  hihat: [...g.h].map((c) => c === 'X')
}));

const BACKING_TRACKS = [
  { id: 'blues12', name: '12-Bar Blues (I7–IV7–V7)', steps: [[0, '7'], [5, '7'], [0, '7'], [0, '7'], [5, '7'], [5, '7'], [0, '7'], [0, '7'], [7, '7'], [5, '7'], [0, '7'], [7, '7']] },
  { id: 'anthem', name: 'Stadium Anthem (I–V–vi–IV)', steps: [[0, 'maj'], [7, 'maj'], [9, 'min'], [5, 'maj']] },
  { id: 'neosoul', name: 'Midnight Neo-Soul (im7–IV7–bVIImaj7–V7)', steps: [[0, 'm7'], [5, '7'], [10, 'maj7'], [7, '7']] },
  { id: 'andalusian', name: 'Spanish Andalusian (im–bVII–bVI–V7)', steps: [[0, 'min'], [10, 'maj'], [8, 'maj'], [7, '7']] }
];

const midiToFreq = (midi, a4 = 440) => a4 * Math.pow(2, (midi - 69) / 12);
const midiName = (midi) => `${NOTES[((midi % 12) + 12) % 12]}${Math.floor(midi / 12) - 1}`;
const centsBetween = (f, target) => 1200 * Math.log2(f / target);

// Web Audio Context (unlocked cleanly on first user gesture on iOS Safari)
let audioCtx = null;
function ensureAudio() {
  if (!audioCtx) {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    audioCtx = new Ctx();
  }
  if (audioCtx.state === 'suspended') {
    audioCtx.resume();
  }
  return audioCtx;
}

function playGuitarPluck(freq, duration = 2.0) {
  const ctx = ensureAudio();
  const sr = ctx.sampleRate;
  const total = Math.floor(duration * sr);
  const delayLen = Math.max(4, Math.round(sr / Math.max(freq, 27.5)));
  const buf = ctx.createBuffer(1, total, sr);
  const data = buf.getChannelData(0);

  const ring = new Float32Array(delayLen);
  for (let i = 0; i < delayLen; i++) {
    const ph = i / delayLen;
    ring[i] = (Math.random() * 2 - 1) * 0.45 + (Math.sin(2 * Math.PI * ph) * 0.65 + Math.sin(4 * Math.PI * ph) * 0.22) * 0.55;
  }

  let idx = 0;
  let prev = ring[0];
  const fadeStart = Math.floor(total * 0.82);
  for (let n = 0; n < total; n++) {
    const cur = ring[idx];
    const next = (idx + 1) % delayLen;
    ring[idx] = 0.5 * (cur + ring[next]) * 0.9962;
    idx = next;
    const body = 0.72 * cur + 0.28 * prev;
    prev = cur;
    const env = n < 48 ? n / 48 : (n > fadeStart ? Math.max(0, 1 - (n - fadeStart) / (total - fadeStart)) : 1);
    data[n] = body * env * 0.5;
  }

  const src = ctx.createBufferSource();
  src.buffer = buf;
  src.connect(ctx.destination);
  src.start();
}

function strumMidis(midis, spreadMs = 28) {
  ensureAudio();
  midis.forEach((m, i) => {
    setTimeout(() => playGuitarPluck(midiToFreq(m, state.a4Hz), 1.9), i * spreadMs);
  });
}

function playMetronomeTick(accent, voice = 'woodblock') {
  if (accent === 0) return;
  const ctx = ensureAudio();
  const now = ctx.currentTime;
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  const hi = accent === 2;
  const baseFreq = voice === 'digital' ? (hi ? 1760 : 880) : voice === 'cowbell' ? (hi ? 800 : 540) : voice === 'studio' ? (hi ? 1900 : 1350) : (hi ? 1180 : 860);
  osc.type = voice === 'cowbell' ? 'triangle' : 'sine';
  osc.frequency.setValueAtTime(baseFreq, now);
  gain.gain.setValueAtTime(hi ? 0.55 : 0.32, now);
  gain.gain.exponentialRampToValueAtTime(0.001, now + 0.065);
  osc.connect(gain).connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.07);
}

function playDrumAndBackingStep(kick, snare, hihat, bassMidi, chordMidis) {
  const ctx = ensureAudio();
  const now = ctx.currentTime;

  if (kick) {
    const osc = ctx.createOscillator();
    const g = ctx.createGain();
    osc.frequency.setValueAtTime(155, now);
    osc.frequency.exponentialRampToValueAtTime(48, now + 0.11);
    g.gain.setValueAtTime(0.7, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.24);
    osc.connect(g).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.25);
  }

  if (snare || hihat) {
    const len = Math.floor(ctx.sampleRate * (snare ? 0.16 : 0.05));
    const nBuf = ctx.createBuffer(1, len, ctx.sampleRate);
    const ch = nBuf.getChannelData(0);
    for (let i = 0; i < len; i++) ch[i] = (Math.random() * 2 - 1) * Math.exp(-i / (ctx.sampleRate * (snare ? 0.045 : 0.012)));
    const src = ctx.createBufferSource();
    src.buffer = nBuf;
    const filter = ctx.createBiquadFilter();
    filter.type = snare ? 'bandpass' : 'highpass';
    filter.frequency.value = snare ? 1800 : 6500;
    const g = ctx.createGain();
    g.gain.value = snare ? 0.45 : 0.22;
    src.connect(filter).connect(g).connect(ctx.destination);
    src.start(now);
  }

  if (bassMidi !== null) {
    const osc = ctx.createOscillator();
    const g = ctx.createGain();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(midiToFreq(bassMidi), now);
    g.gain.setValueAtTime(0.28, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
    osc.connect(g).connect(ctx.destination);
    osc.start(now);
    osc.stop(now + 0.30);
  }

  if (chordMidis && chordMidis.length) {
    chordMidis.forEach((m) => {
      const osc = ctx.createOscillator();
      const g = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(midiToFreq(m), now);
      g.gain.setValueAtTime(0.09, now);
      g.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
      osc.connect(g).connect(ctx.destination);
      osc.start(now);
      osc.stop(now + 0.30);
    });
  }
}

// YIN Pitch Detector for Web Audio Float32Array
function detectYinPitch(samples, sampleRate) {
  const n = samples.length;
  let sumSq = 0;
  for (let i = 0; i < n; i++) sumSq += samples[i] * samples[i];
  const rms = Math.sqrt(sumSq / n);
  if (rms < 0.008) return null;

  const minTau = Math.max(2, Math.floor(sampleRate / 1100));
  const maxTau = Math.min(Math.floor(n / 2) - 1, Math.floor(sampleRate / 35));
  const win = Math.min(Math.floor(n / 2), 1536);
  const cmndf = new Float64Array(maxTau + 1);
  cmndf[0] = 1;
  let running = 0;

  for (let tau = 1; tau <= maxTau; tau++) {
    let acc = 0;
    for (let i = 0; i < win; i++) {
      const d = samples[i] - samples[i + tau];
      acc += d * d;
    }
    running += acc;
    cmndf[tau] = running > 0 ? (acc * tau) / running : 1;
  }

  let chosen = -1;
  for (let tau = minTau; tau < maxTau; tau++) {
    if (cmndf[tau] < 0.14) {
      while (tau + 1 < maxTau && cmndf[tau + 1] < cmndf[tau]) tau++;
      chosen = tau;
      break;
    }
  }
  if (chosen < 0) return null;

  const t0 = Math.max(1, chosen - 1);
  const t2 = Math.min(maxTau, chosen + 1);
  const denom = 2 * (2 * cmndf[chosen] - cmndf[t2] - cmndf[t0]);
  const shift = Math.abs(denom) > 1e-9 ? Math.max(-0.99, Math.min(0.99, (cmndf[t2] - cmndf[t0]) / denom)) : 0;
  return sampleRate / (chosen + shift);
}

// Application State
const state = {
  tuning: TUNINGS[0],
  headstock: '3x3',
  tunerMode: 'auto',
  a4Hz: 440,
  micStream: null,
  analyser: null,
  micBuf: null,
  liveFreq: null,
  matchedIdx: -1,
  targetCents: 0,
  smoothedCents: 0,
  strobePhase: 0,
  vibratingIdx: -1,
  vibrationEnergy: 0,
  pegHitBoxes: [],

  bpm: 110,
  beatsPerBar: 4,
  accents: [2, 1, 1, 1],
  currentBeat: 0,
  metroTimer: null,
  pendulumPhase: 0,
  tapTimes: [],

  groove: GROOVES[0],
  backing: BACKING_TRACKS[0],
  jamKey: 9, // A
  rhythmTimer: null,
  step16: 0,
  barIdx: 0,

  chordRoot: 0,
  chordQuality: CHORD_QUALITIES[0],
  finderFrets: [-1, 3, 2, 0, 1, 0],
  scaleRoot: 9,
  scale: SCALES[0]
};

// Accessible Tabs + View Transitions + Scroll-Driven Mask Fallback
const tablist = document.getElementById('studioTablist');
const tabs = [...tablist.querySelectorAll('[role="tab"]')];
const panels = tabs.map((t) => document.getElementById(t.id.replace('tab-', 'panel-')));

function selectTab(nextTab, moveFocus = false) {
  const applyDOM = () => {
    tabs.forEach((t, i) => {
      const sel = t === nextTab;
      t.setAttribute('aria-selected', String(sel));
      t.toggleAttribute('focusgroupstart', sel);
      if (sel) {
        panels[i].removeAttribute('hidden');
      } else {
        panels[i].setAttribute('hidden', 'until-found');
      }
    });
    nextTab.scrollIntoView({ block: 'nearest', inline: 'nearest', container: 'nearest' });
  };

  const activePanel = panels[tabs.indexOf(nextTab)];
  const heading = activePanel?.querySelector('.panel-heading');

  if (!document.startViewTransition) {
    applyDOM();
    if (moveFocus) nextTab.focus();
    else heading?.focus({ preventScroll: true });
    return;
  }
  const vt = document.startViewTransition(applyDOM);
  vt.finished.finally(() => {
    if (moveFocus) nextTab.focus();
    else heading?.focus({ preventScroll: true });
  });
}

tabs.forEach((tab, idx) => {
  tab.addEventListener('click', () => selectTab(tab, false));
  tab.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') {
      e.preventDefault();
      const nextIdx = (idx + (e.key === 'ArrowRight' ? 1 : -1) + tabs.length) % tabs.length;
      selectTab(tabs[nextIdx], true);
    }
  });
});

panels.forEach((panel, idx) => {
  panel.addEventListener('beforematch', () => selectTab(tabs[idx], false));
});

if (!CSS.supports('animation-timeline', 'scroll()')) {
  const [first, last] = [tablist.firstElementChild, tablist.lastElementChild];
  const obs = new IntersectionObserver((entries) => {
    for (const { target, intersectionRatio } of entries) {
      tablist.classList.toggle(target === first ? 'more-start' : 'more-end', intersectionRatio < 1);
    }
  }, { root: tablist, threshold: 1, rootMargin: '1px' });
  if (first && last) {
    obs.observe(first);
    obs.observe(last);
  }
}

// Sync custom slider CSS variables (--attr-min, --attr-max, --control-value)
function bindRangeSlider(slider, unitSuffix, onInput) {
  const sync = () => {
    slider.style.setProperty('--attr-min', slider.min || 0);
    slider.style.setProperty('--attr-max', slider.max || 100);
    slider.style.setProperty('--control-value', slider.value);
    slider.setAttribute('aria-valuetext', `${slider.value} ${unitSuffix}`);
  };
  sync();
  slider.addEventListener('input', () => {
    sync();
    onInput(Number(slider.value));
  });
}

// Tuner Setup
const tuningSelect = document.getElementById('tuningPresetSelect');
TUNINGS.forEach((t, i) => {
  const opt = document.createElement('option');
  opt.value = i;
  opt.textContent = t.name;
  tuningSelect.appendChild(opt);
});

function renderStringStrip() {
  document.getElementById('tuningNameLabel').textContent = state.tuning.name;
  document.getElementById('tuningNotesLabel').textContent = state.tuning.midis.map(midiName).join(' · ');
  const strip = document.getElementById('stringButtonsStrip');
  strip.innerHTML = '';
  state.tuning.midis.forEach((m, idx) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `string-pill${state.matchedIdx === idx ? ' matched' : ''}`;
    btn.textContent = midiName(m);
    btn.addEventListener('click', () => pluckTuningIndex(idx));
    strip.appendChild(btn);
  });
}

function pluckTuningIndex(idx) {
  const midi = state.tuning.midis[idx];
  const freq = midiToFreq(midi, state.a4Hz);
  playGuitarPluck(freq, 2.0);
  ingestFrequency(freq);
  state.vibratingIdx = idx;
  state.vibrationEnergy = 1.0;
}

function ingestFrequency(freq) {
  state.liveFreq = freq;
  let bestIdx = 0;
  let bestAbs = Infinity;
  let bestCents = 0;
  state.tuning.midis.forEach((m, i) => {
    const c = centsBetween(freq, midiToFreq(m, state.a4Hz));
    if (Math.abs(c) < bestAbs) {
      bestAbs = Math.abs(c);
      bestCents = c;
      bestIdx = i;
    }
  });
  state.matchedIdx = bestIdx;
  state.targetCents = Math.max(-50, Math.min(50, bestCents));
  state.vibratingIdx = bestIdx;
  state.vibrationEnergy = Math.max(state.vibrationEnergy, 0.78);

  const label = midiName(state.tuning.midis[bestIdx]);
  const inTune = Math.abs(bestCents) <= 3.5;
  const action = inTune ? 'In Tune ✓' : bestCents < 0 ? 'Tune Up ▲' : 'Tune Down ▼';
  document.getElementById('autoDetectBanner').textContent =
    `Auto-Detected String ${state.tuning.midis.length - bestIdx} (${label}) — ${action}`;
  renderStringStrip();
}

tuningSelect.addEventListener('change', () => {
  state.tuning = TUNINGS[Number(tuningSelect.value)];
  state.headstock = state.tuning.hs;
  updateHeadstockButtons();
  renderStringStrip();
});

function updateHeadstockButtons() {
  document.getElementById('hs3x3Btn').classList.toggle('active', state.headstock === '3x3');
  document.getElementById('hsStratBtn').classList.toggle('active', state.headstock === 'strat');
}
document.getElementById('hs3x3Btn').addEventListener('click', () => { state.headstock = '3x3'; updateHeadstockButtons(); });
document.getElementById('hsStratBtn').addEventListener('click', () => { state.headstock = 'strat'; updateHeadstockButtons(); });

document.querySelectorAll('[data-tmode]').forEach((btn) => {
  btn.addEventListener('click', () => {
    state.tunerMode = btn.dataset.tmode;
    document.querySelectorAll('[data-tmode]').forEach((b) => b.classList.toggle('active', b === btn));
    document.getElementById('strobeCanvas').hidden = state.tunerMode !== 'pro';
  });
});

bindRangeSlider(document.getElementById('a4Slider'), 'Hz', (val) => {
  state.a4Hz = val;
  document.getElementById('a4ValueText').textContent = `${val} Hz`;
});

// Headstock Canvas Click-to-Pluck Pegs
const hsCanvas = document.getElementById('headstockCanvas');
hsCanvas.addEventListener('click', (e) => {
  const rect = hsCanvas.getBoundingClientRect();
  const sx = ((e.clientX - rect.left) / rect.width) * hsCanvas.width;
  const sy = ((e.clientY - rect.top) / rect.height) * hsCanvas.height;
  for (const peg of state.pegHitBoxes) {
    if (Math.hypot(sx - peg.x, sy - peg.y) <= 22) {
      pluckTuningIndex(peg.idx);
      break;
    }
  }
});

// Live Microphone Capture (Works on macOS, Windows, Android & iOS Safari)
document.getElementById('micToggleBtn').addEventListener('click', async () => {
  const btn = document.getElementById('micToggleBtn');
  if (state.micStream) {
    state.micStream.getTracks().forEach((t) => t.stop());
    state.micStream = null;
    state.analyser = null;
    btn.textContent = '🎙 Start Live Mic';
    return;
  }
  try {
    const ctx = ensureAudio();
    const stream = await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false }
    });
    const src = ctx.createMediaStreamSource(stream);
    const analyser = ctx.createAnalyser();
    analyser.fftSize = 4096;
    src.connect(analyser);
    state.micStream = stream;
    state.analyser = analyser;
    state.micBuf = new Float32Array(analyser.fftSize);
    btn.textContent = '⏹ Stop Live Mic';
  } catch {
    document.getElementById('autoDetectBanner').textContent =
      'Microphone permission unavailable — tap any Peg or Demo Tune-In!';
  }
});

// Simulated Detuned Pluck -> Smooth Tune-In Demo
document.getElementById('demoTuneBtn').addEventListener('click', () => {
  const idx = Math.floor(Math.random() * state.tuning.midis.length);
  const targetHz = midiToFreq(state.tuning.midis[idx], state.a4Hz);
  const startCents = Math.random() < 0.5 ? -25 : 24;
  playGuitarPluck(targetHz * Math.pow(2, startCents / 1200), 1.6);
  let step = 0;
  const total = 70;
  const timer = setInterval(() => {
    step++;
    const p = step / total;
    const cents = startCents * Math.pow(1 - p, 3);
    ingestFrequency(targetHz * Math.pow(2, cents / 1200));
    if (step === total - 5) playGuitarPluck(targetHz, 1.9);
    if (step >= total) clearInterval(timer);
  }, 34);
});

// Metronome Controls
function renderBeatOrbs() {
  const row = document.getElementById('beatOrbsRow');
  row.innerHTML = '';
  for (let i = 0; i < state.beatsPerBar; i++) {
    const orb = document.createElement('button');
    orb.type = 'button';
    orb.className = `beat-orb${state.metroTimer && state.currentBeat === i ? ' current' : ''}`;
    orb.textContent = `${i + 1}`;
    orb.title = state.accents[i] === 2 ? 'Accent' : state.accents[i] === 1 ? 'Normal' : 'Mute';
    orb.addEventListener('click', () => {
      state.accents[i] = state.accents[i] === 2 ? 1 : state.accents[i] === 1 ? 0 : 2;
      renderBeatOrbs();
    });
    row.appendChild(orb);
  }
}

function flashDownbeat(strong) {
  if (!document.getElementById('visualFlashCheck').checked) return;
  const layer = document.getElementById('beatFlashLayer');
  layer.style.opacity = strong ? '1' : '0.45';
  setTimeout(() => { layer.style.opacity = '0'; }, 110);
}

function stopAllTransports() {
  if (state.metroTimer) { clearInterval(state.metroTimer); state.metroTimer = null; }
  if (state.rhythmTimer) { clearInterval(state.rhythmTimer); state.rhythmTimer = null; }
  document.getElementById('metroPlayBtn').textContent = '▶ START METRONOME';
  document.getElementById('rhythmPlayBtn').textContent = '▶ Play Groove & Backing Track';
}

function startMetronome() {
  stopAllTransports();
  state.currentBeat = 0;
  const tick = () => {
    const acc = state.accents[state.currentBeat];
    playMetronomeTick(acc, document.getElementById('clickVoiceSelect').value);
    if (acc > 0) flashDownbeat(acc === 2);
    renderBeatOrbs();
    state.currentBeat = (state.currentBeat + 1) % state.beatsPerBar;
  };
  tick();
  state.metroTimer = setInterval(tick, (60 / state.bpm) * 1000);
  document.getElementById('metroPlayBtn').textContent = '⏹ STOP METRONOME';
}

document.getElementById('metroPlayBtn').addEventListener('click', () => {
  if (state.metroTimer) stopAllTransports();
  else startMetronome();
});

bindRangeSlider(document.getElementById('bpmSlider'), 'BPM', (val) => {
  state.bpm = val;
  document.getElementById('bpmBigReadout').textContent = `${val} BPM`;
  document.getElementById('bpmSliderVal').textContent = `${val} BPM`;
  document.getElementById('tempoItalianLabel').textContent =
    val < 72 ? 'ADAGIO' : val < 108 ? 'MODERATO' : val < 144 ? 'ALLEGRO' : 'VIVACE';
  if (state.metroTimer) startMetronome();
});

document.getElementById('timeSigSelect').addEventListener('change', (e) => {
  state.beatsPerBar = Number(e.target.value);
  state.accents = Array.from({ length: state.beatsPerBar }, (_, i) => (i === 0 ? 2 : 1));
  renderBeatOrbs();
});

document.getElementById('tapTempoBtn').addEventListener('click', () => {
  const now = performance.now();
  state.tapTimes.push(now);
  state.tapTimes = state.tapTimes.filter((t) => now - t < 3500);
  if (state.tapTimes.length >= 2) {
    const avg = (state.tapTimes.at(-1) - state.tapTimes[0]) / (state.tapTimes.length - 1);
    const nextBpm = Math.max(30, Math.min(260, Math.round(60000 / avg)));
    const slider = document.getElementById('bpmSlider');
    slider.value = nextBpm;
    slider.dispatchEvent(new Event('input'));
  }
});

// Rhythm Drum Beats & Play-Along Backing Tracks
const grooveSel = document.getElementById('drumGrooveSelect');
GROOVES.forEach((g, i) => {
  const o = document.createElement('option');
  o.value = i;
  o.textContent = `${g.name} (${g.bpm} BPM)`;
  grooveSel.appendChild(o);
});

const backingSel = document.getElementById('backingTrackSelect');
BACKING_TRACKS.forEach((b, i) => {
  const o = document.createElement('option');
  o.value = i;
  o.textContent = b.name;
  backingSel.appendChild(o);
});

const jamKeySel = document.getElementById('jamKeySelect');
NOTES.forEach((n, i) => {
  const o = document.createElement('option');
  o.value = i;
  o.textContent = `Key of ${n}`;
  if (i === 9) o.selected = true;
  jamKeySel.appendChild(o);
});

function renderRhythmUI() {
  const prog = document.getElementById('progressionStrip');
  prog.innerHTML = '';
  state.backing.steps.forEach(([semi, qId], idx) => {
    const q = CHORD_QUALITIES.find((x) => x.id === qId) || CHORD_QUALITIES[0];
    const sym = `${NOTES[(state.jamKey + semi) % 12]}${q.suffix}`;
    const chip = document.createElement('span');
    chip.className = `chip-btn${state.rhythmTimer && state.barIdx % state.backing.steps.length === idx ? ' active' : ''}`;
    chip.textContent = `Bar ${idx + 1}: ${sym}`;
    prog.appendChild(chip);
  });

  const strumStrip = document.getElementById('strumPatternStrip');
  strumStrip.innerHTML = '';
  state.groove.strum.forEach((arrow, idx) => {
    const chip = document.createElement('span');
    chip.className = `chip-btn${state.rhythmTimer && Math.floor(state.step16 / 2) === idx ? ' active' : ''}`;
    chip.textContent = `${idx % 2 === 0 ? idx / 2 + 1 : '&'} ${arrow}`;
    strumStrip.appendChild(chip);
  });

  const seq = document.getElementById('sequencerContainer');
  seq.innerHTML = '';
  [['KICK', 'kick'], ['SNARE', 'snare'], ['HI-HAT', 'hihat']].forEach(([label, prop]) => {
    const row = document.createElement('div');
    row.className = 'seq-row';
    const lbl = document.createElement('span');
    lbl.style.fontSize = '0.74rem';
    lbl.style.fontWeight = '800';
    lbl.textContent = label;
    row.appendChild(lbl);
    for (let s = 0; s < 16; s++) {
      const cell = document.createElement('button');
      cell.type = 'button';
      cell.className = `seq-step${state.groove[prop][s] ? ' on' : ''}${state.rhythmTimer && state.step16 === s ? ' playhead' : ''}`;
      cell.setAttribute('aria-label', `${label} step ${s + 1}`);
      cell.addEventListener('click', () => {
        state.groove[prop][s] = !state.groove[prop][s];
        renderRhythmUI();
      });
      row.appendChild(cell);
    }
    seq.appendChild(row);
  });
}

grooveSel.addEventListener('change', () => { state.groove = GROOVES[Number(grooveSel.value)]; renderRhythmUI(); });
backingSel.addEventListener('change', () => { state.backing = BACKING_TRACKS[Number(backingSel.value)]; state.barIdx = 0; renderRhythmUI(); });
jamKeySel.addEventListener('change', () => { state.jamKey = Number(jamKeySel.value); renderRhythmUI(); });

document.getElementById('rhythmPlayBtn').addEventListener('click', () => {
  if (state.rhythmTimer) {
    stopAllTransports();
    renderRhythmUI();
    return;
  }
  stopAllTransports();
  state.step16 = 0;
  state.barIdx = 0;
  const stepFn = () => {
    const [semi, qId] = state.backing.steps[state.barIdx % state.backing.steps.length];
    const q = CHORD_QUALITIES.find((x) => x.id === qId) || CHORD_QUALITIES[0];
    const rootPc = (state.jamKey + semi) % 12;
    const bass = state.step16 === 0 ? 36 + rootPc : state.step16 === 8 ? 43 + rootPc : null;
    const chord = (state.step16 === 0 || state.step16 === 6 || state.step16 === 10) ? q.iv.map((i) => 48 + rootPc + i) : null;
    playDrumAndBackingStep(state.groove.kick[state.step16], state.groove.snare[state.step16], state.groove.hihat[state.step16], bass, chord);
    if (state.step16 % 4 === 0) flashDownbeat(state.step16 === 0);
    renderRhythmUI();
    state.step16 = (state.step16 + 1) % 16;
    if (state.step16 === 0) state.barIdx++;
  };
  stepFn();
  state.rhythmTimer = setInterval(stepFn, (15 / state.bpm) * 1000);
  document.getElementById('rhythmPlayBtn').textContent = '⏹ Stop Groove & Track';
});

// Chord Library & Reverse Chord Finder
function getChordFrets(root, qId) {
  const openMap = {
    '0-maj': [-1, 3, 2, 0, 1, 0],
    '2-maj': [-1, -1, 0, 2, 3, 2],
    '2-min': [-1, -1, 0, 2, 3, 1],
    '4-maj': [0, 2, 2, 1, 0, 0],
    '4-min': [0, 2, 2, 0, 0, 0],
    '7-maj': [3, 2, 0, 0, 0, 3],
    '9-maj': [-1, 0, 2, 2, 2, 0],
    '9-min': [-1, 0, 2, 2, 1, 0]
  };
  const key = `${root}-${qId}`;
  if (openMap[key]) return openMap[key];
  const f = ((root - 4 + 12) % 12) || 12;
  if (qId === 'min') return [f, f + 2, f + 2, f, f, f];
  if (qId === '7') return [f, f + 2, f, f + 1, f, f];
  if (qId === 'm7') return [f, f + 2, f, f, f, f];
  if (qId === '5') return [f, f + 2, f + 2, -1, -1, -1];
  return [f, f + 2, f + 2, f + 1, f, f];
}

function renderChordsSection() {
  const rWrap = document.getElementById('chordRootPills');
  rWrap.innerHTML = '';
  NOTES.forEach((n, i) => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = `chip-btn${state.chordRoot === i ? ' active' : ''}`;
    b.textContent = n;
    b.addEventListener('click', () => { state.chordRoot = i; renderChordsSection(); playSelectedChord(); });
    rWrap.appendChild(b);
  });

  const qWrap = document.getElementById('chordQualityPills');
  qWrap.innerHTML = '';
  CHORD_QUALITIES.forEach((q) => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = `chip-btn${state.chordQuality.id === q.id ? ' active' : ''}`;
    b.textContent = `${NOTES[state.chordRoot]}${q.suffix}`;
    b.addEventListener('click', () => { state.chordQuality = q; renderChordsSection(); playSelectedChord(); });
    qWrap.appendChild(b);
  });

  document.getElementById('chordTitleLabel').textContent = `${NOTES[state.chordRoot]}${state.chordQuality.suffix} — ${state.chordQuality.name}`;
  drawChordCanvas();
}

function drawChordCanvas() {
  const c = document.getElementById('chordDiagramCanvas');
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, c.width, c.height);
  const frets = getChordFrets(state.chordRoot, state.chordQuality.id);
  const pos = frets.filter((f) => f > 0);
  const baseFret = pos.length && Math.max(...pos) > 4 ? Math.min(...pos) : 1;

  const left = 58, top = 34, gw = 200, gh = 185;
  ctx.strokeStyle = 'rgba(255,255,255,0.35)';
  ctx.lineWidth = baseFret === 1 ? 5 : 1.5;
  ctx.beginPath();
  ctx.moveTo(left, top);
  ctx.lineTo(left + gw, top);
  ctx.stroke();

  if (baseFret > 1) {
    ctx.fillStyle = '#2ed8fa';
    ctx.font = 'bold 13px monospace';
    ctx.fillText(`${baseFret}fr`, 16, top + 24);
  }

  ctx.lineWidth = 1.4;
  for (let r = 1; r <= 5; r++) {
    const y = top + r * (gh / 5);
    ctx.beginPath();
    ctx.moveTo(left, y);
    ctx.lineTo(left + gw, y);
    ctx.stroke();
  }
  for (let s = 0; s < 6; s++) {
    const x = left + s * (gw / 5);
    ctx.beginPath();
    ctx.moveTo(x, top);
    ctx.lineTo(x, top + gh);
    ctx.stroke();
    const f = frets[s];
    ctx.textAlign = 'center';
    if (f < 0) {
      ctx.fillStyle = '#fa6470';
      ctx.font = 'bold 14px sans-serif';
      ctx.fillText('✕', x, top - 10);
    } else if (f === 0) {
      ctx.fillStyle = '#1cefa5';
      ctx.font = 'bold 14px sans-serif';
      ctx.fillText('○', x, top - 10);
    } else {
      const rel = f - baseFret + 1;
      const y = top + (rel - 0.5) * (gh / 5);
      ctx.fillStyle = '#1cefa5';
      ctx.beginPath();
      ctx.arc(x, y, 11, 0, Math.PI * 2);
      ctx.fill();
    }
  }
}

function playSelectedChord() {
  const std = [40, 45, 50, 55, 59, 64];
  const frets = getChordFrets(state.chordRoot, state.chordQuality.id);
  const midis = frets.map((f, i) => (f >= 0 ? std[i] + f : null)).filter((x) => x !== null);
  strumMidis(midis);
}
document.getElementById('strumChordBtn').addEventListener('click', playSelectedChord);

function renderReverseFinder() {
  const std = [40, 45, 50, 55, 59, 64];
  const neck = document.getElementById('reverseFinderNeck');
  neck.innerHTML = '';
  for (let s = 5; s >= 0; s--) {
    const row = document.createElement('div');
    row.style.display = 'grid';
    row.style.gridTemplateColumns = 'repeat(9, 1fr)';
    row.style.gap = '4px';

    const muteBtn = document.createElement('button');
    muteBtn.type = 'button';
    muteBtn.className = `chip-btn${state.finderFrets[s] === 0 ? ' active' : ''}`;
    muteBtn.textContent = state.finderFrets[s] < 0 ? '✕' : '○';
    muteBtn.addEventListener('click', () => {
      state.finderFrets[s] = state.finderFrets[s] < 0 ? 0 : -1;
      renderReverseFinder();
    });
    row.appendChild(muteBtn);

    for (let f = 1; f <= 8; f++) {
      const fb = document.createElement('button');
      fb.type = 'button';
      const active = state.finderFrets[s] === f;
      fb.className = `chip-btn${active ? ' active' : ''}`;
      fb.textContent = active ? NOTES[(std[s] + f) % 12] : `${f}`;
      fb.addEventListener('click', () => {
        state.finderFrets[s] = active ? 0 : f;
        playGuitarPluck(midiToFreq(std[s] + Math.max(0, state.finderFrets[s]), state.a4Hz), 1.4);
        renderReverseFinder();
      });
      row.appendChild(fb);
    }
    neck.appendChild(row);
  }

  const midis = state.finderFrets.map((f, i) => (f >= 0 ? std[i] + f : null)).filter((x) => x !== null);
  const pcs = [...new Set(midis.map((m) => m % 12))];
  const hits = [];
  if (pcs.length >= 2) {
    const bassPc = Math.min(...midis) % 12;
    NOTES.forEach((n, r) => {
      CHORD_QUALITIES.forEach((q) => {
        const tmpl = q.iv.map((iv) => (r + iv) % 12);
        if (tmpl.length === pcs.length && tmpl.every((p) => pcs.includes(p))) {
          hits.push(bassPc === r ? `${n}${q.suffix} (${q.name})` : `${n}${q.suffix}/${NOTES[bassPc]}`);
        }
      });
    });
  }
  document.getElementById('finderResultBadge').textContent =
    hits.length ? `Detected: ${hits.slice(0, 3).join(' · ')}` : 'Select 2+ chord tones on the neck';
}

document.getElementById('strumFinderBtn').addEventListener('click', () => {
  const std = [40, 45, 50, 55, 59, 64];
  const midis = state.finderFrets.map((f, i) => (f >= 0 ? std[i] + f : null)).filter((x) => x !== null);
  strumMidis(midis);
});

// Scale Explorer
const scaleSel = document.getElementById('scaleTypeSelect');
SCALES.forEach((sc, i) => {
  const o = document.createElement('option');
  o.value = i;
  o.textContent = sc.name;
  scaleSel.appendChild(o);
});
scaleSel.addEventListener('change', () => { state.scale = SCALES[Number(scaleSel.value)]; renderScaleSection(); });

function renderScaleSection() {
  const rWrap = document.getElementById('scaleRootPills');
  rWrap.innerHTML = '';
  NOTES.forEach((n, i) => {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = `chip-btn${state.scaleRoot === i ? ' active' : ''}`;
    b.textContent = n;
    b.addEventListener('click', () => { state.scaleRoot = i; renderScaleSection(); });
    rWrap.appendChild(b);
  });

  const std = [40, 45, 50, 55, 59, 64];
  const pcs = new Set(state.scale.iv.map((iv) => (state.scaleRoot + iv) % 12));
  const neck = document.getElementById('scaleNeckContainer');
  neck.innerHTML = '';

  for (let s = 5; s >= 0; s--) {
    const row = document.createElement('div');
    row.className = 'fret-row';
    for (let f = 0; f <= 13; f++) {
      const midi = std[s] + f;
      const pc = midi % 12;
      const inScale = pcs.has(pc);
      const isRoot = pc === state.scaleRoot;
      const cell = document.createElement('button');
      cell.type = 'button';
      cell.className = `fret-cell${isRoot ? ' is-root' : inScale ? ' in-scale' : ''}`;
      cell.textContent = inScale ? NOTES[pc] : `${f}`;
      cell.addEventListener('click', () => playGuitarPluck(midiToFreq(midi, state.a4Hz), 1.5));
      row.appendChild(cell);
    }
    neck.appendChild(row);
  }
}

document.getElementById('playScaleBtn').addEventListener('click', () => {
  const base = 48 + state.scaleRoot;
  const run = [...state.scale.iv.map((i) => base + i), base + 12];
  strumMidis(run, 165);
});

// iOS Add-to-Home-Screen Dialog
const iosDialog = document.getElementById('iosDialog');
document.getElementById('iosInstallBtn').addEventListener('click', () => iosDialog.showModal());
document.getElementById('closeIosDialogBtn').addEventListener('click', () => iosDialog.close());

// 60 FPS Animation Loop (Headstock, Vibrating Strings, Gauge, Strobe & Pendulum)
let lastTs = performance.now();
function renderFrame(ts) {
  const dt = Math.min(0.05, (ts - lastTs) / 1000);
  lastTs = ts;

  if (state.analyser && state.micBuf) {
    state.analyser.getFloatTimeDomainData(state.micBuf);
    const detected = detectYinPitch(state.micBuf, audioCtx.sampleRate);
    if (detected) ingestFrequency(detected);
  }

  state.smoothedCents += (state.targetCents - state.smoothedCents) * 0.22;
  if (state.vibrationEnergy > 0.005) state.vibrationEnergy *= 0.945;
  else state.vibrationEnergy = 0;
  if (state.liveFreq) state.strobePhase += state.smoothedCents * dt * 0.45;
  if (state.metroTimer) state.pendulumPhase += (Math.PI * state.bpm / 60) * dt;

  drawHeadstock(ts / 1000);
  drawGaugeAndStrobe();
  drawPendulum();

  requestAnimationFrame(renderFrame);
}

function drawHeadstock(timeSec) {
  const c = hsCanvas;
  const ctx = c.getContext('2d');
  const w = c.width, h = c.height, nutY = h * 0.68;
  ctx.clearRect(0, 0, w, h);

  // Headstock Body
  ctx.fillStyle = '#38251e';
  ctx.strokeStyle = 'rgba(250,191,72,0.5)';
  ctx.lineWidth = 2;
  ctx.beginPath();
  if (state.headstock === '3x3') {
    ctx.moveTo(w * 0.35, nutY);
    ctx.lineTo(w * 0.28, h * 0.52);
    ctx.lineTo(w * 0.30, h * 0.13);
    ctx.quadraticCurveTo(w * 0.50, h * 0.03, w * 0.70, h * 0.13);
    ctx.lineTo(w * 0.72, h * 0.52);
    ctx.lineTo(w * 0.65, nutY);
  } else {
    ctx.moveTo(w * 0.35, nutY);
    ctx.lineTo(w * 0.28, h * 0.54);
    ctx.lineTo(w * 0.34, h * 0.09);
    ctx.quadraticCurveTo(w * 0.56, h * 0.02, w * 0.67, h * 0.12);
    ctx.quadraticCurveTo(w * 0.74, h * 0.28, w * 0.65, nutY);
  }
  ctx.closePath();
  ctx.fill();
  ctx.stroke();

  // Fretboard + Nut
  ctx.fillStyle = '#221714';
  ctx.beginPath();
  ctx.moveTo(w * 0.35, nutY);
  ctx.lineTo(w * 0.65, nutY);
  ctx.lineTo(w * 0.68, h);
  ctx.lineTo(w * 0.32, h);
  ctx.closePath();
  ctx.fill();

  ctx.fillStyle = '#f2e8d1';
  ctx.fillRect(w * 0.345, nutY - 4, w * 0.31, 8);

  const count = state.tuning.midis.length;
  const half = Math.floor(count / 2);
  const inTune = state.liveFreq !== null && Math.abs(state.smoothedCents) <= 3.5;
  state.pegHitBoxes = [];

  for (let i = 0; i < count; i++) {
    const frac = count > 1 ? i / (count - 1) : 0.5;
    const nutX = w * (0.37 + 0.26 * frac);
    const botX = w * (0.35 + 0.30 * frac);
    let postX, postY, knobX;
    if (state.headstock === '3x3') {
      if (i < half) {
        const r = half > 1 ? i / (half - 1) : 0.5;
        postY = h * (0.50 - r * 0.30);
        postX = w * (0.39 + r * 0.045);
        knobX = w * 0.17;
      } else {
        const rCnt = count - half;
        const r = rCnt > 1 ? (count - 1 - i) / (rCnt - 1) : 0.5;
        postY = h * (0.50 - r * 0.30);
        postX = w * (0.61 - r * 0.045);
        knobX = w * 0.83;
      }
    } else {
      postY = h * (0.54 - frac * 0.40);
      postX = nutX - 5;
      knobX = w * (0.17 + frac * 0.06);
    }

    const matched = state.matchedIdx === i;
    const col = matched ? (inTune ? '#1cefa5' : '#fabf48') : '#e2e8f0';

    // Shaft & Knob
    ctx.strokeStyle = '#fabf48';
    ctx.lineWidth = 3.5;
    ctx.beginPath();
    ctx.moveTo(knobX, postY);
    ctx.lineTo(postX, postY);
    ctx.stroke();

    ctx.fillStyle = matched ? col : '#1c243a';
    ctx.beginPath();
    ctx.arc(knobX, postY, 17, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = matched ? '#06120e' : '#f2f6ff';
    ctx.font = 'bold 11px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(NOTES[state.tuning.midis[i] % 12], knobX, postY);
    state.pegHitBoxes.push({ idx: i, x: knobX, y: postY });

    // String + Sinusoidal Vibration
    ctx.strokeStyle = col;
    ctx.lineWidth = 3.2 - frac * 1.6;
    ctx.beginPath();
    ctx.moveTo(botX, h);
    if (state.vibratingIdx === i && state.vibrationEnergy > 0.01) {
      for (let seg = 1; seg <= 22; seg++) {
        const t = seg / 22;
        const y = h + (nutY - h) * t;
        const wave = Math.sin(timeSec * 48 + t * Math.PI * 3) * Math.sin(t * Math.PI) * 7.5 * state.vibrationEnergy;
        ctx.lineTo(botX + (nutX - botX) * t + wave, y);
      }
    } else {
      ctx.lineTo(nutX, nutY);
    }
    ctx.lineTo(postX, postY);
    ctx.stroke();
  }
}

function drawGaugeAndStrobe() {
  const c = document.getElementById('gaugeCanvas');
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, c.width, c.height);
  const cx = c.width * 0.5, cy = c.height * 0.9, r = 155;
  const inTune = state.liveFreq !== null && Math.abs(state.smoothedCents) <= 3.5;

  for (let tick = -50; tick <= 50; tick += 5) {
    const ang = -Math.PI * 0.5 + (tick / 50) * (Math.PI * 0.4);
    const r1 = r - (tick === 0 ? 18 : tick % 10 === 0 ? 11 : 6);
    const r2 = r + (tick === 0 ? 8 : 0);
    ctx.strokeStyle = tick === 0 ? '#1cefa5' : 'rgba(148,163,196,0.45)';
    ctx.lineWidth = tick === 0 ? 4 : 1.6;
    ctx.beginPath();
    ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1);
    ctx.lineTo(cx + Math.cos(ang) * r2, cy + Math.sin(ang) * r2);
    ctx.stroke();
  }

  const nAng = -Math.PI * 0.5 + (state.smoothedCents / 50) * (Math.PI * 0.4);
  const tx = cx + Math.cos(nAng) * (r - 22);
  const ty = cy + Math.sin(nAng) * (r - 22);
  const col = inTune ? '#1cefa5' : Math.abs(state.smoothedCents) < 14 ? '#fabf48' : '#fa6470';
  ctx.strokeStyle = col;
  ctx.lineWidth = 4.5;
  ctx.beginPath();
  ctx.moveTo(cx, cy);
  ctx.lineTo(tx, ty);
  ctx.stroke();
  ctx.fillStyle = col;
  ctx.beginPath();
  ctx.arc(tx, ty, 10, 0, Math.PI * 2);
  ctx.fill();

  const noteEl = document.getElementById('detectedNoteBig');
  noteEl.textContent = state.matchedIdx >= 0 ? midiName(state.tuning.midis[state.matchedIdx]) : '—';
  noteEl.style.color = inTune ? 'var(--accent)' : 'var(--text)';
  document.getElementById('detectedCentsText').textContent = state.liveFreq
    ? `${state.smoothedCents >= 0 ? '+' : ''}${state.smoothedCents.toFixed(1)} cents · ${state.liveFreq.toFixed(2)} Hz`
    : `0.0 cents · A4 = ${state.a4Hz} Hz`;

  const sc = document.getElementById('strobeCanvas');
  if (!sc.hidden) {
    const sctx = sc.getContext('2d');
    sctx.clearRect(0, 0, sc.width, sc.height);
    const shift = ((state.strobePhase * 70) % 40 + 40) % 40;
    sctx.fillStyle = inTune ? '#1cefa5' : '#2ed8fa';
    for (let x = -40; x < sc.width + 40; x += 40) {
      sctx.fillRect(x + shift, 8, 20, sc.height - 16);
    }
  }
}

function drawPendulum() {
  const c = document.getElementById('pendulumCanvas');
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, c.width, c.height);
  const px = c.width * 0.5, py = c.height * 0.9, arm = 175;
  const ang = -Math.PI * 0.5 + (state.metroTimer ? Math.sin(state.pendulumPhase) * 0.62 : 0);
  const tx = px + Math.cos(ang) * arm, ty = py + Math.sin(ang) * arm;
  ctx.strokeStyle = '#1cefa5';
  ctx.lineWidth = 5;
  ctx.beginPath();
  ctx.moveTo(px, py);
  ctx.lineTo(tx, ty);
  ctx.stroke();

  ctx.fillStyle = '#2ed8fa';
  ctx.beginPath();
  ctx.arc(px + Math.cos(ang) * arm * 0.65, py + Math.sin(ang) * arm * 0.65, 13, 0, Math.PI * 2);
  ctx.fill();
}

// Initialize views & Service Worker
renderStringStrip();
renderBeatOrbs();
renderRhythmUI();
renderChordsSection();
renderReverseFinder();
renderScaleSection();
requestAnimationFrame(renderFrame);

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('./sw.js').catch(() => {});
}
