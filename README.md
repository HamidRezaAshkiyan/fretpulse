<p align="center">
  <img src="./assets/icon-1024.png" width="136" height="136" alt="FretPulse App Icon" />
</p>

<h1 align="center">FretPulse <code>v1.0.0</code></h1>

<p align="center">
  <strong>Native Multi-Platform Guitar Tuner, Visual Metronome, Rhythm &amp; Backing Jam Studio, Chord Finder &amp; Scale Explorer</strong><br/>
  Built natively for <strong>macOS</strong> (Swift 6), <strong>Windows</strong> (.NET 11 + WinUI 3), <strong>Android</strong> (Kotlin + Jetpack Compose), and <strong>iOS / Web</strong> (GitHub Pages PWA).
</p>

<p align="center">
  <a href="https://hamidrezaashkiyan.github.io/fretpulse/"><strong>🌐 Launch Live iOS / Web App (GitHub Pages)</strong></a> ·
  <a href="https://github.com/HamidRezaAshkiyan/fretpulse/releases/latest"><strong>📦 Download Native Releases (macOS · Windows · Android)</strong></a>
</p>

---

## ✨ Features

### 🎯 Animated Auto, Manual & Pro Strobe Tuner
- **Interactive Guitar Headstock**: Switch between **3+3 Acoustic/PRS** and **6-in-Line Stratocaster** headstocks with graded string gauges, clickable tuning pegs, and **60 FPS sinusoidal string vibration**.
- **Automatic String Detection**: YIN Cumulative Mean Normalized Difference Function (CMNDF) + parabolic interpolation automatically detects which string you plucked and guides you (`Tune Up ▲` / `In Tune ✓` / `Tune Down ▼`).
- **Manual Ear Mode**: Tap any peg or string to trigger a physical-modeling **Karplus-Strong guitar pluck** with optional auto-repeat loop.
- **Pro Strobe Mode**: Studio rack moving strobe bands, `0.1¢` precision arc gauge, and `A4` calibration (`415–465 Hz`).
- **12+ Instrument & Alternate Tunings**: Standard, Drop D, Eb, D Standard, Double Drop D, DADGAD, Open G, Open D, Open E, Open A, 4-String Bass, and Ukulele.

### ⏱ Visual & Sound Metronome
- **60 FPS Physical Pendulum** + **Downbeat Ambient Screen Flash** toggle.
- **Interactive Beat Accent Orbs**: Tap any beat (`1..N`) to cycle `Accent → Normal → Soft → Mute`.
- **Tap Tempo**, Italian tempo markings, Time Signatures (`4/4`, `3/4`, `2/4`, `6/8`, `5/4`, `7/8`), Subdivisions (Quarter, 8th, Triplet, 16th, Swing), 5 Click Voices, and **Speed Trainer** auto-acceleration.

### 🥁 Rhythm Drum Beats & Play-Along Backing Tracks
- **10 Genre Drum Grooves** + live editable **16-Step Drum Sequencer** (`Kick`, `Snare`, `Hi-Hat`, `Perc/Ride`).
- **Transposable Jam Backing Tracks** (`12-Bar Blues`, `Stadium I–V–vi–IV`, `Midnight Neo-Soul`, `Spanish Andalusian`, `Jazz Turnaround`, `Campfire Folk`) with real-time synthesized bassline, chord comping, active chord diagrams, and **8th-note Strumming Pattern Arrows (`↓ · ↓ ↑ · ↑ ↓ ↑`)**.

### 🎸 Chord Library & Reverse Chord Finder
- **168 Chord Sets** (`12` roots × `14` qualities) with Open, 6th-String Barre, and 5th-String Barre voicings plus Downstroke, Upstroke, and Arpeggio audio previews.
- **Interactive Reverse Chord Finder**: Place fingers anywhere on the guitar neck to identify chord symbols and slash voicings on the fly.

### 🎼 Scale Library & Scale Finder
- **14 Scales & Modes** across a **15-Fret Interactive Rosewood Neck** with CAGED Box `1–5` position highlighting, Note/Interval (`R, b3, 4, 5, b7`) toggle, compatible diatonic chords, and **Scale Finder by Notes**.

---

## 🚀 Quick Start & Native Builds

### macOS (macOS 14+, Swift 6)
```bash
# Run self-tests, build release FretPulse.app + .dmg + .zip
./scripts/build.sh 1.0.0

# Install FretPulse.app into /Applications
./scripts/install.sh
open /Applications/FretPulse.app
```

### Windows (Windows 10/11, .NET 11 + WinUI 3, PowerShell 7)
```powershell
# Run xUnit tests, build & package FretPulse-v1.0.0-Windows-x64.zip + Setup.exe (requires Inno Setup 6 for .exe)
pwsh ./scripts/build.ps1 -Configuration Release -Platform x64

# Install locally and create Start Menu shortcut
pwsh ./scripts/install.ps1 -Platform x64
```

### Android (Kotlin 2.0, Jetpack Compose, SDK 35)
```bash
cd android
gradle testDebugUnitTest --stacktrace
gradle assembleRelease --stacktrace
```

### iOS & Web PWA (`docs/`)
Open **[hamidrezaashkiyan.github.io/fretpulse](https://hamidrezaashkiyan.github.io/fretpulse/)** in Safari on iPhone or iPad → tap **Share → Add to Home Screen** for a full-screen offline-capable guitar studio.

---

## 📄 License
[MIT](./LICENSE) © HamidReza Ashkiyan
