import AppKit
import SwiftUI

/// Borderless full-screen window for night mode. Escape hides it.
final class NightModeWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            NotificationCenter.default.post(name: .nocturneHideNightMode, object: nil)
        } else {
            super.keyDown(with: event)
        }
    }
}

/// Owns the night-mode window: creates it lazily, shows/hides it on the
/// display chosen in Settings, above all other windows.
final class NightModeWindowController {

    private var window: NightModeWindow?
    private let trackPoller: TrackPoller
    private let audioMonitor: AudioLevelMonitor
    private let settings: SettingsStore

    var isVisible: Bool { window?.isVisible ?? false }

    init(trackPoller: TrackPoller, audioMonitor: AudioLevelMonitor, settings: SettingsStore) {
        self.trackPoller = trackPoller
        self.audioMonitor = audioMonitor
        self.settings = settings
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hideFromNotification),
            name: .nocturneHideNightMode,
            object: nil
        )
    }

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: NightModeView(
                trackPoller: trackPoller,
                audio: audioMonitor,
                settings: settings
            ))
            let window = NightModeWindow(contentViewController: hosting)
            window.styleMask = [.borderless]
            window.backingType = .buffered
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isOpaque = false
            window.backgroundColor = .black
            window.hasShadow = false
            self.window = window
        }
        // Re-frame in case the chosen display changed.
        window?.setFrame(settings.screenForNightMode().frame, display: true)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .nocturneNightModeVisibilityChanged, object: nil)
    }

    func hide() {
        window?.orderOut(nil)
        NotificationCenter.default.post(name: .nocturneNightModeVisibilityChanged, object: nil)
    }

    func toggle() {
        if isVisible { hide() } else { show() }
    }

    @objc private func hideFromNotification() {
        hide()
    }
}

extension Notification.Name {
    static let nocturneHideNightMode = Notification.Name("NocturneHideNightMode")
}
