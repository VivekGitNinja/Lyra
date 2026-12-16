import AppKit
import Combine

/// The menu-bar icon (moon + stars) and its menu: now playing, playback
/// controls, show/hide night mode, scenes, sleep timer, settings, quit.
final class MenuBarController {

    private let statusItem: NSStatusItem
    private let nightMode: NightModeWindowController
    private let trackPoller: TrackPoller
    private let settings: SettingsStore
    private let sleepTimer: SleepTimerManager
    private var cancellables: Set<AnyCancellable> = []

    init(
        nightMode: NightModeWindowController,
        trackPoller: TrackPoller,
        settings: SettingsStore,
        sleepTimer: SleepTimerManager
    ) {
        self.nightMode = nightMode
        self.trackPoller = trackPoller
        self.settings = settings
        self.sleepTimer = sleepTimer
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "moon.stars.fill",
                accessibilityDescription: "Lyra"
            )
        }
        updateMenu()

        // Keep the menu's now-playing line and sleep countdown fresh.
        trackPoller.$track
            .sink { [weak self] _ in self?.updateMenu() }
            .store(in: &cancellables)
        trackPoller.$isPlaying
            .sink { [weak self] _ in self?.updateMenu() }
            .store(in: &cancellables)
        sleepTimer.$remainingSeconds
            .sink { [weak self] _ in self?.updateMenu() }
            .store(in: &cancellables)
    }

    func updateMenu() {
        let menu = NSMenu()

        // Now playing (disabled info line).
        let track = trackPoller.track
        let nowPlayingTitle: String
        if let track = track {
            nowPlayingTitle = "\(trackPoller.isPlaying ? "▶" : "⏸") \(track.title) — \(track.artist)"
        } else {
            nowPlayingTitle = "No track playing"
        }
        let nowPlayingItem = NSMenuItem(title: nowPlayingTitle, action: nil, keyEquivalent: "")
        nowPlayingItem.isEnabled = false
        menu.addItem(nowPlayingItem)

        // Playback controls.
        let playPauseItem = NSMenuItem(
            title: trackPoller.isPlaying ? "Pause" : "Play",
            action: #selector(playPause),
            keyEquivalent: ""
        )
        playPauseItem.target = self
        menu.addItem(playPauseItem)

        let nextItem = NSMenuItem(title: "Next Track", action: #selector(nextTrack), keyEquivalent: "")
        nextItem.target = self
        menu.addItem(nextItem)

        let previousItem = NSMenuItem(title: "Previous Track", action: #selector(previousTrack), keyEquivalent: "")
        previousItem.target = self
        menu.addItem(previousItem)

        menu.addItem(.separator())

        // Night mode toggle.
        let toggleItem = NSMenuItem(
            title: nightMode.isVisible ? "Hide Night Mode" : "Show Night Mode",
            action: #selector(toggleNightMode),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        // Scenes submenu.
        let scenesItem = NSMenuItem(title: "Scenes", action: nil, keyEquivalent: "")
        let scenesMenu = NSMenu()
        for scene in LyraScene.allCases {
            let item = NSMenuItem(
                title: scene.displayName,
                action: #selector(applyScene(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = scene.rawValue
            item.image = NSImage(systemSymbolName: scene.symbolName, accessibilityDescription: scene.displayName)
            scenesMenu.addItem(item)
        }
        scenesItem.submenu = scenesMenu
        menu.addItem(scenesItem)

        // Sleep timer submenu.
        let sleepTitle = sleepTimer.remainingText.map { "Sleep Timer (\($0) left)" } ?? "Sleep Timer"
        let sleepItem = NSMenuItem(title: sleepTitle, action: nil, keyEquivalent: "")
        let sleepMenu = NSMenu()
        for minutes in [0, 15, 30, 45, 60] {
            let item = NSMenuItem(
                title: minutes == 0 ? "Off" : "\(minutes) minutes",
                action: #selector(setSleepTimer(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = minutes
            item.state = (sleepTimer.isRunning && settings.sleepTimerMinutes == minutes)
                || (!sleepTimer.isRunning && minutes == 0) ? .on : .off
            sleepMenu.addItem(item)
        }
        sleepItem.submenu = sleepMenu
        menu.addItem(sleepItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let updatesItem = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        updatesItem.target = self
        menu.addItem(updatesItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Lyra",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    // MARK: - Actions

    @objc private func toggleNightMode() {
        nightMode.toggle()
    }

    @objc private func playPause() {
        DispatchQueue.global(qos: .userInitiated).async {
            MediaPlayerBridge.shared.playPause()
        }
    }

    @objc private func nextTrack() {
        DispatchQueue.global(qos: .userInitiated).async {
            MediaPlayerBridge.shared.next()
        }
    }

    @objc private func previousTrack() {
        DispatchQueue.global(qos: .userInitiated).async {
            MediaPlayerBridge.shared.previous()
        }
    }

    @objc private func applyScene(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let scene = LyraScene(rawValue: raw) else { return }
        settings.applyScene(scene)
    }

    @objc private func setSleepTimer(_ sender: NSMenuItem) {
        guard let minutes = sender.representedObject as? Int else { return }
        settings.sleepTimerMinutes = minutes
        if minutes > 0 {
            sleepTimer.start(minutes: minutes)
        } else {
            sleepTimer.cancel()
        }
        updateMenu()
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    @objc private func checkForUpdates() {
        Task { @MainActor in UpdateChecker.checkAndNotify() }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
