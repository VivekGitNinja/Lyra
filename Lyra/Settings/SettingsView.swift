import AppKit
import SwiftUI

/// Settings window (system-managed via the `Settings` scene; opens with
/// Cmd-, and from the menu-bar menu).
struct SettingsView: View {

    @EnvironmentObject var settings: SettingsStore
    @State private var launchAtLoginState: Bool = LoginItemManager.isEnabled

    var body: some View {
        Form {
            Section("Scenes") {
                HStack(spacing: 10) {
                    ForEach(LyraScene.allCases) { scene in
                        Button {
                            settings.applyScene(scene)
                        } label: {
                            VStack(spacing: 4) {
                                Image(systemName: scene.symbolName)
                                    .font(.system(size: 16))
                                Text(scene.displayName)
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Apply \(scene.displayName) scene")
                    }
                }
                Text("One tap sets the visualizer, glow, lyrics, speed and clock together.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Night Mode") {
                Toggle("Show clock", isOn: $settings.showClock)
                Picker("Clock style", selection: $settings.clockStyle) {
                    ForEach(ClockStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                Toggle("Show seconds", isOn: $settings.showSeconds)
                Toggle("Show visualizer", isOn: $settings.showVisualizer)
                Picker("Visualizer style", selection: $settings.visualizerStyle) {
                    ForEach(VisualizerStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                Picker("Visualizer colours", selection: $settings.visualizerColorMode) {
                    ForEach(VisualizerColorMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Toggle("Show lyrics", isOn: $settings.showLyrics)
                Picker("Lyric style", selection: $settings.lyricStyle) {
                    ForEach(LyricStyle.allCases) { style in
                        Text(style.displayName).tag(style)
                    }
                }
                Toggle("Show album art", isOn: $settings.showAlbumArt)
            }

            Section("Glow & Ambience") {
                Toggle("Glow", isOn: $settings.edgeGlowEnabled)
                Picker("Glow effect", selection: $settings.glowEffect) {
                    ForEach(GlowEffect.allCases) { effect in
                        Text(effect.displayName).tag(effect)
                    }
                }
                HStack {
                    Text("Glow intensity")
                    Slider(value: $settings.glowIntensity, in: 0...1)
                        .accessibilityLabel("Glow intensity")
                }
                Picker("Gradient colours", selection: $settings.gradientColorCount) {
                    Text("1 colour").tag(1)
                    Text("2 colours").tag(2)
                }
            }

            Section("Animation") {
                Picker("Visualizer animation", selection: $settings.animationMode) {
                    ForEach(AnimationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                Picker("Animation speed", selection: $settings.animationSpeed) {
                    ForEach(AnimationSpeed.allCases) { speed in
                        Text(speed.displayName).tag(speed)
                    }
                }
            }

            Section("Sleep Timer") {
                Picker("Fade out after", selection: $settings.sleepTimerMinutes) {
                    Text("Off").tag(0)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("45 minutes").tag(45)
                    Text("60 minutes").tag(60)
                }
                Toggle("Pause music when the timer fires", isOn: $settings.sleepPauseMusic)
                Text("Start or change the timer from the menu-bar Sleep Timer menu.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("Display") {
                Picker("Show night mode on", selection: $settings.displayName) {
                    Text("Main Display").tag("main")
                    ForEach(NSScreen.screens, id: \.localizedName) { screen in
                        Text(screen.localizedName).tag(screen.localizedName)
                    }
                }
            }

            Section("Keyboard Shortcuts") {
                shortcutRow("Toggle night mode", "⌃⌘N")
                shortcutRow("Play / pause", "⌃⌘Space")
                shortcutRow("Previous / next track", "⌃⌘← / ⌃⌘→")
                shortcutRow("Cycle visualizer", "⌃⌘V")
                shortcutRow("Cycle glow effect", "⌃⌘G")
                shortcutRow("Hide night mode", "Esc")
            }

            Section("System") {
                Toggle("Show in Dock", isOn: $settings.showInDock)
                Toggle(
                    "Launch at login",
                    isOn: Binding(
                        get: { launchAtLoginState },
                        set: { newValue in
                            launchAtLoginState = newValue
                            settings.launchAtLogin = newValue
                        }
                    )
                )
            }

            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(SettingsStore.version)
                        .foregroundColor(.secondary)
                }
                Button("Check for Updates…") {
                    Task { @MainActor in UpdateChecker.checkAndNotify() }
                }
                Button("Lyra on GitHub") {
                    if let url = URL(string: "https://github.com/VivekGitNinja/Lyra") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Quit Lyra") {
                    NSApp.terminate(nil)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 720)
        .onAppear {
            launchAtLoginState = LoginItemManager.isEnabled
        }
    }

    private func shortcutRow(_ label: String, _ keys: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(keys)
                .foregroundColor(.secondary)
                .font(.system(.body, design: .monospaced))
        }
    }
}
