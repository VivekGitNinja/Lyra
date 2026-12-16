import AppKit
import Combine

/// How the visualizer animates.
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
    case mirrorBars = "Mirror Bars"
    case spectrumRing = "Spectrum Ring"
    case aurora = "Aurora"
    case starfield = "Starfield"
    case vuArcs = "VU Arcs"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// How visualizers are coloured.
enum VisualizerColorMode: String, CaseIterable, Identifiable {
    case mono = "Mono White"
    case album = "Album Colours"
    case gradient = "Gradient"
    case rainbow = "Rainbow"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// Which lyric presentation is shown in night mode.
enum LyricStyle: String, CaseIterable, Identifiable {
    case constellation = "Constellation"
    case karaoke = "Karaoke"
    case fade = "Fade"
    case typewriter = "Typewriter"
    case bounce = "Bounce"
    case ticker = "Ticker"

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
    case aurora = "Aurora"
    case starlight = "Starlight"
    case pulseRings = "Pulse Rings"
    case meteor = "Meteor"
    case fireflies = "Fireflies"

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

/// Clock presentation in night mode.
enum ClockStyle: String, CaseIterable, Identifiable {
    case digital = "Digital"
    case analog = "Analog"
    case minimal = "Minimal"

    var id: String { rawValue }
    var displayName: String { rawValue }
}

/// One-tap combinations of visualizer + glow + lyrics + speed.
enum LyraScene: String, CaseIterable, Identifiable {
    case chill = "Chill"
    case party = "Party"
    case focus = "Focus"
    case sleep = "Sleep"

    var id: String { rawValue }
    var displayName: String { rawValue }

    var symbolName: String {
        switch self {
        case .chill: return "leaf.fill"
        case .party: return "party.popper.fill"
        case .focus: return "target"
        case .sleep: return "moon.zzz.fill"
        }
    }
}

/// All user preferences, persisted in UserDefaults.
final class SettingsStore: ObservableObject {

    static let shared = SettingsStore()
    /// Running app version, read from the bundle so it always matches
    /// the released build (MARKETING_VERSION via CFBundleShortVersionString).
    static let version: String =
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0.0.0"

    private let defaults = UserDefaults.standard

    @Published var showClock: Bool {
        didSet { defaults.set(showClock, forKey: "showClock") }
    }
    @Published var clockStyle: ClockStyle {
        didSet { defaults.set(clockStyle.rawValue, forKey: "clockStyle") }
    }
    @Published var showSeconds: Bool {
        didSet { defaults.set(showSeconds, forKey: "showSeconds") }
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
    @Published var visualizerColorMode: VisualizerColorMode {
        didSet { defaults.set(visualizerColorMode.rawValue, forKey: "visualizerColorMode") }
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
    /// Sleep timer length in minutes (0 = off).
    @Published var sleepTimerMinutes: Int {
        didSet { defaults.set(sleepTimerMinutes, forKey: "sleepTimerMinutes") }
    }
    /// Pause the music when the sleep timer fires.
    @Published var sleepPauseMusic: Bool {
        didSet { defaults.set(sleepPauseMusic, forKey: "sleepPauseMusic") }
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
        let clockRaw = defaults.string(forKey: "clockStyle") ?? ClockStyle.digital.rawValue
        clockStyle = ClockStyle(rawValue: clockRaw) ?? .digital
        showSeconds = defaults.object(forKey: "showSeconds") as? Bool ?? false
        showVisualizer = defaults.object(forKey: "showVisualizer") as? Bool ?? true
        showLyrics = defaults.object(forKey: "showLyrics") as? Bool ?? true
        edgeGlowEnabled = defaults.object(forKey: "edgeGlowEnabled") as? Bool ?? true
        glowIntensity = defaults.object(forKey: "glowIntensity") as? Double ?? 0.8
        gradientColorCount = defaults.object(forKey: "gradientColorCount") as? Int ?? 2
        let modeRaw = defaults.string(forKey: "animationMode") ?? AnimationMode.musicSync.rawValue
        animationMode = AnimationMode(rawValue: modeRaw) ?? .musicSync
        let vizRaw = defaults.string(forKey: "visualizerStyle") ?? VisualizerStyle.radial.rawValue
        visualizerStyle = VisualizerStyle(rawValue: vizRaw) ?? .radial
        let colorRaw = defaults.string(forKey: "visualizerColorMode") ?? VisualizerColorMode.album.rawValue
        visualizerColorMode = VisualizerColorMode(rawValue: colorRaw) ?? .album
        let lyricRaw = defaults.string(forKey: "lyricStyle") ?? LyricStyle.constellation.rawValue
        lyricStyle = LyricStyle(rawValue: lyricRaw) ?? .constellation
        let glowRaw = defaults.string(forKey: "glowEffect") ?? GlowEffect.ambience.rawValue
        glowEffect = GlowEffect(rawValue: glowRaw) ?? .ambience
        let speedRaw = defaults.string(forKey: "animationSpeed") ?? AnimationSpeed.normal.rawValue
        animationSpeed = AnimationSpeed(rawValue: speedRaw) ?? .normal
        showAlbumArt = defaults.object(forKey: "showAlbumArt") as? Bool ?? true
        sleepTimerMinutes = defaults.object(forKey: "sleepTimerMinutes") as? Int ?? 0
        sleepPauseMusic = defaults.object(forKey: "sleepPauseMusic") as? Bool ?? true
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

    // MARK: - Scenes & cycling

    /// Applies a one-tap scene: visualizer, glow, lyrics, speed and clock.
    func applyScene(_ scene: LyraScene) {
        switch scene {
        case .chill:
            visualizerStyle = .aurora
            visualizerColorMode = .album
            glowEffect = .aurora
            lyricStyle = .constellation
            animationMode = .musicSync
            animationSpeed = .slow
            glowIntensity = 0.75
            showClock = true
            showLyrics = true
        case .party:
            visualizerStyle = .spectrumRing
            visualizerColorMode = .rainbow
            glowEffect = .meteor
            lyricStyle = .bounce
            animationMode = .musicSync
            animationSpeed = .fast
            glowIntensity = 1.0
            showClock = true
            showLyrics = true
        case .focus:
            visualizerStyle = .wave
            visualizerColorMode = .mono
            glowEffect = .edgeGlow
            lyricStyle = .fade
            animationMode = .default
            animationSpeed = .normal
            glowIntensity = 0.5
            showClock = true
            showLyrics = false
        case .sleep:
            visualizerStyle = .starfield
            visualizerColorMode = .album
            glowEffect = .starlight
            lyricStyle = .fade
            animationMode = .idle
            animationSpeed = .slow
            glowIntensity = 0.45
            showClock = true
            showLyrics = true
        }
    }

    func cycleVisualizer() {
        let all = VisualizerStyle.allCases
        let index = all.firstIndex(of: visualizerStyle) ?? 0
        visualizerStyle = all[(index + 1) % all.count]
    }

    func cycleGlowEffect() {
        let all = GlowEffect.allCases
        let index = all.firstIndex(of: glowEffect) ?? 0
        glowEffect = all[(index + 1) % all.count]
    }
}
