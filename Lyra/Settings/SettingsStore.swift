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

/// Which visualizer is shown in night mode.
enum VisualizerStyle: String, CaseIterable, Identifiable {
    case radial = "Radial"
    case bars = "Bars"
    case wave = "Wave"
    case circle = "Circle"
    case particles = "Particles"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// Which lyric presentation is shown in night mode.
enum LyricStyle: String, CaseIterable, Identifiable {
    case constellation = "Constellation"
    case karaoke = "Karaoke"
    case fade = "Fade"
    case typewriter = "Typewriter"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// Which glow / ambience effect wraps the night-mode window.
enum GlowEffect: String, CaseIterable, Identifiable {
    case edgeGlow = "Edge Glow"
    case ambience = "Ambience Light"
    case beatGlow = "Beat Glow"
    case gradientFlow = "Gradient Flow"
    case rainbow = "Rainbow"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// How fast animations run across the app.
enum AnimationSpeed: String, CaseIterable, Identifiable {
    case slow = "Slow"
    case normal = "Normal"
    case fast = "Fast"

    var id: String { rawValue }
    var displayName: String { rawValue }

    /// Multiplier applied to time-based motion (visualizer sway, flows).
    var timeScale: Double {
        switch self {
        case .slow: return 0.5
        case .normal: return 1.0
        case .fast: return 1.8
        }
    }

    /// Duration used for transitions (track changes, fades, entrances).
    var transitionDuration: Double {
        switch self {
        case .slow: return 0.6
        case .normal: return 0.35
        case .fast: return 0.18
        }
    }
}

/// All user preferences, persisted in UserDefaults.
final class SettingsStore: ObservableObject {

    static let shared = SettingsStore()
    static let version = "2.0.0"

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
    @Published var visualizerStyle: VisualizerStyle {
        didSet { defaults.set(visualizerStyle.rawValue, forKey: "visualizerStyle") }
    }
    @Published var lyricStyle: LyricStyle {
        didSet { defaults.set(lyricStyle.rawValue, forKey: "lyricStyle") }
    }
    @Published var glowEffect: GlowEffect {
        didSet { defaults.set(glowEffect.rawValue, forKey: "glowEffect") }
    }
    @Published var animationSpeed: AnimationSpeed {
        didSet { defaults.set(animationSpeed.rawValue, forKey: "animationSpeed") }
    }
    @Published var showAlbumArt: Bool {
        didSet { defaults.set(showAlbumArt, forKey: "showAlbumArt") }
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
        let vizRaw = defaults.string(forKey: "visualizerStyle") ?? VisualizerStyle.radial.rawValue
        visualizerStyle = VisualizerStyle(rawValue: vizRaw) ?? .radial
        let lyricRaw = defaults.string(forKey: "lyricStyle") ?? LyricStyle.constellation.rawValue
        lyricStyle = LyricStyle(rawValue: lyricRaw) ?? .constellation
        let glowRaw = defaults.string(forKey: "glowEffect") ?? GlowEffect.ambience.rawValue
        glowEffect = GlowEffect(rawValue: glowRaw) ?? .ambience
        let speedRaw = defaults.string(forKey: "animationSpeed") ?? AnimationSpeed.normal.rawValue
        animationSpeed = AnimationSpeed(rawValue: speedRaw) ?? .normal
        showAlbumArt = defaults.object(forKey: "showAlbumArt") as? Bool ?? true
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
