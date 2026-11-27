# Changelog

## v1.0.0 — Initial Multi-Platform Release

### Highlights
- **4-Platform Guitar Studio**:
  - **macOS (`v1.0.0`)**: Native **Swift 6 + SwiftUI + AppKit + AVAudioEngine** desktop app (`.dmg` & `.zip`).
  - **Windows (`v1.0.0`)**: Native **C# / .NET 11 + WinUI 3 (`MicaBackdrop`) + Win32 `winmm` Audio** desktop app (`x64 .zip`).
  - **Android (`v1.0.0`)**: Native **Kotlin 2.0 + Jetpack Compose (Material 3) + `AudioRecord`/`AudioTrack`** offline app (`.apk`, zero `INTERNET` permission).
  - **iOS & Web PWA (`v1.0.0`)**: Zero-dependency **Web Audio + Add-to-Home-Screen PWA** hosted on GitHub Pages.
- **Animated Guitar Tuner (Auto, Manual, Pro Strobe)**:
  - Interactive **3+3 Acoustic/PRS** and **6-in-Line Fender Strat** guitar headstocks with 60 FPS damped sinusoidal string vibration.
  - YIN CMNDF + parabolic interpolation pitch engine with automatic target-string detection, snap-to-emerald feedback, `A4` calibration (`415–465 Hz`), Karplus-Strong physical-modeling reference plucks, and moving Pro Strobe bands.
- **Visual & Sound Metronome**:
  - 60 FPS swinging physical pendulum, downbeat ambient flash halo, customizable Beat Accent orbs (`Accent`, `Normal`, `Soft`, `Mute`), Tap Tempo, subdivisions, 5 studio voices, and Speed Trainer warmup mode.
- **Rhythm Drum Beats & Play-Along Jam Backing Tracks**:
  - Multi-genre 16-step editable drum sequencer (`Rock`, `Blues Shuffle`, `Funk Pocket`, `Acoustic Pop`, `Jazz Swing`, `Metal`, `Bossa`, `Reggae`, `Country`, `Indie`) + transposable backing jam progressions (`12-Bar Blues`, `Stadium Anthem`, `Midnight Neo-Soul`, `Spanish Andalusian`, `Jazz Turnaround`, `Campfire Folk`) with live bassline, chord comping, and strumming pattern arrows.
- **Chord Library & Reverse Chord Finder**:
  - `168` chord sets across all `12` roots with Open & Barre voicings, arpeggiated strums, and an interactive neck **Reverse Chord Finder**.
- **Scale Library & Scale Finder**:
  - Interactive fretboard explorer across `14` scales & modes with CAGED box filters, interval/note toggles, scale audio runs, compatible diatonic chords, and a **Scale Finder**.
