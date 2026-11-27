# AGENTS.md — FretPulse

## Overview
**FretPulse** (`v1.0.0`, `HamidRezaAshkiyan/fretpulse`) is a multi-platform native guitar studio featuring an **Animated Tuner** (`Auto`, `Manual`, `Pro Strobe` with `3+3` & `6-in-Line` vibrating headstocks), **Visual & Sound Metronome**, **Rhythm Drum Beats & Play-Along Backing Jam Tracks**, **Chord Library + Reverse Chord Finder**, and **Scale Library + Scale Finder**.

## Tech Stack & Architecture
- **`macos/`**: Swift `6.0` (SwiftPM), SwiftUI + AppKit (`NSApplicationDelegate`, `NSHostingView`), `AVAudioEngine` real-time microphone pitch tap + multi-voice PCM player (`FretPulseCore`, `FretPulse`, `FretPulseSelfTest`).
- **`windows/`**: C# / `.NET 11` (`FretPulse.Core` on `net11.0`, `FretPulse.App` on `net11.0-windows10.0.19041.0`), WinUI 3 (`Microsoft.WindowsAppSDK 2.7.0`, `MicaBackdrop`), native Win32 `winmm.dll` (`waveInOpen` + `waveOutOpen`), and `xUnit` tests (`FretPulse.Core.Tests`).
- **`android/`**: Kotlin `2.0.21` (JVM 17), Jetpack Compose (`compose-bom:2024.12.01`, Material 3), Gradle `8.11.1`, Android SDK `35` (`minSdk = 26`), `AudioRecord` + `AudioTrack` PCM synthesis, strictly offline (zero `INTERNET` permission; only `RECORD_AUDIO` for mic pitch detection).
- **`docs/`**: Zero-dependency iOS & Web PWA (`index.html`, `styles.css`, `app.js`, `manifest.webmanifest`, `sw.js`) deployed to GitHub Pages (`https://hamidrezaashkiyan.github.io/fretpulse/`).
- **`scripts/`**: Paired macOS Bash (`build.sh`, `install.sh`) and Windows PowerShell 7 (`build.ps1`, `install.ps1` with `#Requires -Version 7.0`) scripts.

## Development & Verification Commands
```bash
# macOS — self-tests, release app bundle, .dmg/.zip & /Applications install
./scripts/build.sh 1.0.0
./scripts/install.sh

# Windows — xUnit tests, self-contained WinUI 3 publish (.zip) & Inno Setup installer (.exe)
pwsh ./scripts/build.ps1 -Configuration Release -Platform x64

# Android — JVM unit tests & APK build (zero INTERNET permission enforced in CI)
cd android && gradle testDebugUnitTest assembleRelease --stacktrace
```

## Conventions & Gotchas
- **CommandLineTools Swift Compatibility (`macos/`)**: Avoid `@State` (`SwiftUIMacros` requires full Xcode.app) and `XCTest` targets; keep reactive UI state on `@Observable` classes bound via `@Bindable` and place automated checks in `FretPulseSelfTest`.
- **Android Privacy Invariant**: Never add dependencies that merge `android.permission.INTERNET`; CI audits the built APK with `aapt2 dump permissions`.
- **Windows Platform Flag**: Always pass `-p:Platform=x64` or `-p:Platform=ARM64` when building or publishing `FretPulse.App.csproj`.
