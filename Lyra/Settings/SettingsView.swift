import AppKit
import SwiftUI

/// Settings window (system-managed via the `Settings` scene; opens with
/// Cmd-, and from the menu-bar menu).
struct SettingsView: View {

    @EnvironmentObject var settings: SettingsStore
    @State private var launchAtLoginState: Bool = LoginItemManager.isEnabled

    var body: some View {
        Form {
            Section("Night Mode") {
                Toggle("Show clock", isOn: $settings.showClock)
                Toggle("Show visualizer", isOn: $settings.showVisualizer)
                Picker("Visualizer style", selection: $settings.visualizerStyle) {
                    ForEach(VisualizerStyle.allCases) { style in
                        Text(style.displayName).tag(style)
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

            Section("Display") {
                Picker("Show night mode on", selection: $settings.displayName) {
                    Text("Main Display").tag("main")
                    ForEach(NSScreen.screens, id: \.localizedName) { screen in
                        Text(screen.localizedName).tag(screen.localizedName)
                    }
                }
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
                HStack {
                    Text("Keyboard shortcut")
                    Spacer()
                    Text("⌃⌘N — toggle night mode")
                        .foregroundColor(.secondary)
                }
            }

            Section("About") {
                HStack {
                    Text("Version")
                    Spacer()
                    Text(SettingsStore.version)
                        .foregroundColor(.secondary)
                }
                Button("Check for Updates…") {
                    if let url = URL(string: "https://github.com/VivekGitNinja/Lyra/releases") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Quit Lyra") {
                    NSApp.terminate(nil)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 640)
        .onAppear {
            launchAtLoginState = LoginItemManager.isEnabled
        }
    }
}
