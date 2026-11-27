import AppKit
import FretPulseCore
import SwiftUI

public enum StudioPalette {
    static let bgDeep = Color(red: 0.045, green: 0.055, blue: 0.095)
    static let bgPanel = Color(red: 0.085, green: 0.105, blue: 0.165)
    static let bgCard = Color(red: 0.115, green: 0.138, blue: 0.215)
    static let emerald = Color(red: 0.11, green: 0.94, blue: 0.65)
    static let cyan = Color(red: 0.18, green: 0.78, blue: 0.98)
    static let amber = Color(red: 0.98, green: 0.75, blue: 0.28)
    static let coral = Color(red: 0.98, green: 0.39, blue: 0.44)
    static let textPrimary = Color(red: 0.95, green: 0.97, blue: 1.0)
    static let textMuted = Color(red: 0.62, green: 0.68, blue: 0.80)
}

@MainActor
final class FretPulseAppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private let studio = AudioStudioEngine()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.appearance = NSAppearance(named: .darkAqua)

        if let iconPath = Bundle.main.path(forResource: "AppIcon", ofType: "icns"),
           let iconImage = NSImage(contentsOfFile: iconPath) {
            NSApp.applicationIconImage = iconImage
        }

        setupMainMenu()

        let rootView = RootStudioView(studio: studio)
            .preferredColorScheme(.dark)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1220, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "FretPulse v1.0.0 — Guitar Tuner, Rhythm, Chords & Scales"
        win.titlebarAppearsTransparent = true
        win.backgroundColor = NSColor(calibratedRed: 0.045, green: 0.055, blue: 0.095, alpha: 1.0)
        win.minSize = NSSize(width: 1020, height: 700)
        win.contentView = NSHostingView(rootView: rootView)
        win.center()
        win.makeKeyAndOrderFront(nil)
        self.window = win

        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About FretPulse v1.0.0", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit FretPulse", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu

        let studioMenuItem = NSMenuItem()
        mainMenu.addItem(studioMenuItem)
        let studioMenu = NSMenu(title: "Studio")
        for (idx, tab) in AudioStudioEngine.StudioTab.allCases.enumerated() {
            let item = NSMenuItem(title: tab.rawValue, action: #selector(selectStudioTab(_:)), keyEquivalent: "\(idx + 1)")
            item.tag = idx
            item.target = self
            studioMenu.addItem(item)
        }
        studioMenu.addItem(.separator())
        let demoItem = NSMenuItem(title: "Run Animated Tuning Demo", action: #selector(triggerDemo(_:)), keyEquivalent: "d")
        demoItem.target = self
        studioMenu.addItem(demoItem)
        studioMenuItem.submenu = studioMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func selectStudioTab(_ sender: NSMenuItem) {
        let all = AudioStudioEngine.StudioTab.allCases
        if all.indices.contains(sender.tag) {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                studio.activeTab = all[sender.tag]
            }
        }
    }

    @objc private func triggerDemo(_ sender: Any?) {
        studio.activeTab = .tuner
        studio.runInteractiveTuningDemo()
    }
}

@main
struct FretPulseMain {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = FretPulseAppDelegate()
        app.delegate = delegate
        app.run()
    }
}

struct RootStudioView: View {
    @Bindable var studio: AudioStudioEngine

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [StudioPalette.bgDeep, Color(red: 0.06, green: 0.08, blue: 0.14), StudioPalette.bgDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if studio.flashIntensity > 0.01 {
                RadialGradient(
                    colors: [
                        StudioPalette.emerald.opacity(0.24 * studio.flashIntensity),
                        StudioPalette.cyan.opacity(0.08 * studio.flashIntensity),
                        .clear
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: 620
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            VStack(spacing: 0) {
                topNavigationHeader
                Divider().overlay(Color.white.opacity(0.08))

                Group {
                    switch studio.activeTab {
                    case .tuner:
                        TunerStudioView(studio: studio)
                    case .metronome:
                        MetronomeStudioView(studio: studio)
                    case .rhythm:
                        RhythmJamView(studio: studio)
                    case .chords:
                        ChordLibraryView(studio: studio)
                    case .scales:
                        ScaleLibraryView(studio: studio)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.22), value: studio.activeTab)
            }
        }
    }

    private var topNavigationHeader: some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [StudioPalette.emerald, StudioPalette.cyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)
                        .shadow(color: StudioPalette.emerald.opacity(0.35), radius: 8)
                    Image(systemName: "guitars.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.88))
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("FretPulse")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(StudioPalette.textPrimary)
                        Text("v1.0.0")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                            .foregroundStyle(StudioPalette.emerald)
                    }
                    Text("Guitar Tuner · Rhythm · Chords & Scales")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(StudioPalette.textMuted)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(AudioStudioEngine.StudioTab.allCases) { tab in
                    let isSelected = studio.activeTab == tab
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                            studio.activeTab = tab
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 13, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(isSelected ? Color.black : StudioPalette.textPrimary.opacity(0.86))
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [StudioPalette.emerald, StudioPalette.cyan],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .shadow(color: StudioPalette.emerald.opacity(0.35), radius: 8)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
            .background(Capsule().fill(StudioPalette.bgPanel).overlay(Capsule().stroke(Color.white.opacity(0.09), lineWidth: 1)))

            Spacer()

            HStack(spacing: 10) {
                if studio.isMetronomePlaying || studio.isRhythmPlaying {
                    Button {
                        studio.stopTransport()
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(StudioPalette.emerald)
                                .frame(width: 8, height: 8)
                            Text("\(studio.bpm) BPM · Stop")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(StudioPalette.textPrimary)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(StudioPalette.emerald.opacity(0.18)))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    studio.toggleMicrophone()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: studio.isMicListening ? "mic.fill" : "mic.slash")
                            .foregroundStyle(studio.isMicListening ? StudioPalette.emerald : StudioPalette.textMuted)
                        Text(studio.isMicListening ? "Live Mic" : "Mic Off")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(StudioPalette.textPrimary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(studio.isMicListening ? StudioPalette.emerald.opacity(0.18) : StudioPalette.bgPanel)
                            .overlay(Capsule().stroke(studio.isMicListening ? StudioPalette.emerald.opacity(0.6) : Color.white.opacity(0.1), lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 26)
        .padding(.bottom, 13)
        .background(StudioPalette.bgPanel.opacity(0.65))
    }
}
