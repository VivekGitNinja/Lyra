import AppKit
import Combine

/// How the radial visualizer animates.
enum AnimationMode: String, CaseIterable, Identifiable {
    case `default` = "Default"
    case musicSync = "Music Sync"
    case idle = "Idle"
    case none = "None"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// All user preferences, persisted in UserDefaults.
final class SettingsStore: ObservableObject {

    static let shared = SettingsStore()
    static let version = "1.0.0"

    private let defaults = UserDefaults.standard

    @Published var showClock: Bool {
        didSet { defaults.set(showClock, forKey: "showClock") }
    }
    @Published var showVisualizer: Bool {
        didSet { defaults.set(showVisualizer, forKey: "showVisualizer") }
    }
    @Published var showLyrics: Bool {
        didSet { defaults.set(showLyrics, forKey: "showLyrics") }
    }
    @Published var edgeGlowEnabled: Bool {
        didSet { defaults.set(edgeGlowEnabled, forKey: "edgeGlowEnabled") }
    }
    @Published var glowIntensity: Double {
        didSet { defaults.set(glowIntensity, forKey: "glowIntensity") }
    }
    /// 1 or 2 colours in the edge-glow gradient.
    @Published var gradientColorCount: Int {
        didSet { defaults.set(gradientColorCount, forKey: "gradientColorCount") }
    }
    @Published var animationMode: AnimationMode {
        didSet { defaults.set(animationMode.rawValue, forKey: "animationMode") }
    }
    /// Display the night-mode window appears on: "main" or a screen's name.
    @Published var displayName: String {
        didSet { defaults.set(displayName, forKey: "displayName") }
    }
    @Published var showInDock: Bool {
        didSet {
            defaults.set(showInDock, forKey: "showInDock")
            applyDockPolicy()
        }
    }
    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: "launchAtLogin")
            LoginItemManager.setEnabled(launchAtLogin)
        }
    }

    private init() {
        showClock = defaults.object(forKey: "showClock") as? Bool ?? true
        showVisualizer = defaults.object(forKey: "showVisualizer") as? Bool ?? true
        showLyrics = defaults.object(forKey: "showLyrics") as? Bool ?? true
        edgeGlowEnabled = defaults.object(forKey: "edgeGlowEnabled") as? Bool ?? true
        glowIntensity = defaults.object(forKey: "glowIntensity") as? Double ?? 0.8
        gradientColorCount = defaults.object(forKey: "gradientColorCount") as? Int ?? 2
        let modeRaw = defaults.string(forKey: "animationMode") ?? AnimationMode.musicSync.rawValue
        animationMode = AnimationMode(rawValue: modeRaw) ?? .musicSync
        displayName = defaults.string(forKey: "displayName") ?? "main"
        showInDock = defaults.object(forKey: "showInDock") as? Bool ?? false
        launchAtLogin = defaults.object(forKey: "launchAtLogin") as? Bool ?? false
    }

    /// Applies the Dock policy (regular app vs menu-bar-only accessory).
    func applyDockPolicy() {
        let policy: NSApplication.ActivationPolicy = showInDock ? .regular : .accessory
        NSApp.setActivationPolicy(policy)
    }

    /// The screen the night-mode window should appear on.
    func screenForNightMode() -> NSScreen {
        if displayName == "main" { return NSScreen.main ?? NSScreen.screens[0] }
        return NSScreen.screens.first(where: { $0.localizedName == displayName })
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }
}
