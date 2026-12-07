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

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Dock visibility follows the setting (default: menu-bar only).
        settings.applyDockPolicy()

        // Core engines.
        audioMonitor.start()
        trackPoller.start()

        // Night-mode window (hidden until toggled).
        nightModeController = NightModeWindowController(
            trackPoller: trackPoller,
            audioMonitor: audioMonitor,
            settings: settings
        )

        // Menu-bar icon + menu.
        menuBarController = MenuBarController(nightMode: nightModeController)

        // Global shortcut: Control + Command + N toggles night mode.
        hotKeyManager.onHotKey = { [weak self] in
            self?.nightModeController.toggle()
        }
        hotKeyManager.register()

        // Keep the menu label in sync with the window state.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(nightModeVisibilityChanged),
            name: .nocturneNightModeVisibilityChanged,
            object: nil
        )
    }

    @objc private func nightModeVisibilityChanged() {
        menuBarController.updateMenu()
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager.unregister()
        audioMonitor.stop()
        trackPoller.stop()
    }
}

extension Notification.Name {
    static let nocturneNightModeVisibilityChanged =
        Notification.Name("NocturneNightModeVisibilityChanged")
}
