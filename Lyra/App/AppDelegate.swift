import AppKit
import SwiftUI

/// Application delegate: wires up the menu bar, the night-mode window,
/// the global keyboard shortcut, audio monitoring and track polling.
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var menuBarController: MenuBarController!
    private var nightModeController: NightModeWindowController!
    // The Carbon hot-key callback routes through HotKeyManager.shared, so
    // the delegate must use the shared instance (not a fresh one).
    private var hotKeyManager = HotKeyManager.shared
    private var audioMonitor = AudioLevelMonitor()
    private var trackPoller = TrackPoller()
    private var settings = SettingsStore.shared
    private var sleepTimer = SleepTimerManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Under XCTest the app is only a test host: skip the engines,
        // menu bar and hot keys (the audio tap and AppleScript polling
        // would hang headless CI runners and slow every test run).
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }

        // Dock visibility follows the setting (default: menu-bar only).
        settings.applyDockPolicy()

        // Core engines.
        audioMonitor.start()
        trackPoller.start()

        // Night-mode window (hidden until toggled).
        nightModeController = NightModeWindowController(
            trackPoller: trackPoller,
            audioMonitor: audioMonitor,
            settings: settings,
            sleepTimer: sleepTimer
        )

        // Menu-bar icon + menu.
        menuBarController = MenuBarController(
            nightMode: nightModeController,
            trackPoller: trackPoller,
            settings: settings,
            sleepTimer: sleepTimer
        )

        // Sleep timer: fade the night window out (and pause the music
        // when that setting is on).
        sleepTimer.onFire = { [weak self] in
            guard let self = self else { return }
            self.nightModeController.hide()
            if self.settings.sleepPauseMusic, self.trackPoller.isPlaying {
                DispatchQueue.global(qos: .userInitiated).async {
                    MediaPlayerBridge.shared.playPause()
                }
            }
        }

        // Global shortcuts (⌃⌘N, ⌃⌘Space, ⌃⌘←/→, ⌃⌘V, ⌃⌘G).
        hotKeyManager.onAction = { [weak self] action in
            guard let self = self else { return }
            switch action {
            case .toggleNightMode:
                self.nightModeController.toggle()
            case .playPause:
                DispatchQueue.global(qos: .userInitiated).async { MediaPlayerBridge.shared.playPause() }
            case .previousTrack:
                DispatchQueue.global(qos: .userInitiated).async { MediaPlayerBridge.shared.previous() }
            case .nextTrack:
                DispatchQueue.global(qos: .userInitiated).async { MediaPlayerBridge.shared.next() }
            case .cycleVisualizer:
                self.settings.cycleVisualizer()
            case .cycleGlow:
                self.settings.cycleGlowEffect()
            }
        }
        hotKeyManager.register()

        // Keep the menu label in sync with the window state.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(nightModeVisibilityChanged),
            name: .lyraNightModeVisibilityChanged,
            object: nil
        )
    }

    @objc private func nightModeVisibilityChanged() {
        menuBarController.updateMenu()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        sleepTimer.cancel()
        audioMonitor.stop()
        trackPoller.stop()
    }
}

extension Notification.Name {
    static let lyraNightModeVisibilityChanged =
        Notification.Name("LyraNightModeVisibilityChanged")
}
