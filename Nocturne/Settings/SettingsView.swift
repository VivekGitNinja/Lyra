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
                Toggle("Show radial visualizer", isOn: $settings.showVisualizer)
                Toggle("Show constellation lyrics", isOn: $settings.showLyrics)
                Toggle("Edge glow", isOn: $settings.edgeGlowEnabled)
                HStack {
                    Text("Glow intensity")
                    Slider(value: $settings.glowIntensity, in: 0...1)
                }
                Picker("Gradient colours", selection: $settings.gradientColorCount) {
                    Text("1 colour").tag(1)
                    Text("2 colours").tag(2)
                }
                Picker("Visualizer animation", selection: $settings.animationMode) {
                    ForEach(AnimationMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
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
                    if let url = URL(string: "https://github.com/VivekGitNinja/Nocturne/releases") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button("Quit Nocturne") {
                    NSApp.terminate(nil)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 560)
        .onAppear {
            launchAtLoginState = LoginItemManager.isEnabled
        }
    }
}
