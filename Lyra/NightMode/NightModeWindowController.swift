import AppKit
import SwiftUI

/// Borderless full-screen window for night mode. Escape hides it.
final class NightModeWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            NotificationCenter.default.post(name: .lyraHideNightMode, object: nil)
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
    private let sleepTimer: SleepTimerManager

    var isVisible: Bool { window?.isVisible ?? false }

    init(trackPoller: TrackPoller, audioMonitor: AudioLevelMonitor, settings: SettingsStore, sleepTimer: SleepTimerManager) {
        self.trackPoller = trackPoller
        self.audioMonitor = audioMonitor
        self.settings = settings
        self.sleepTimer = sleepTimer
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(hideFromNotification),
            name: .lyraHideNightMode,
            object: nil
        )
    }

    func show() {
        if window == nil {
            let hosting = NSHostingController(rootView: NightModeView(
                trackPoller: trackPoller,
                audio: audioMonitor,
                settings: settings,
                sleepTimer: sleepTimer
            ))
            let window = NightModeWindow(contentViewController: hosting)
            window.styleMask = [.borderless]
            window.backingType = .buffered
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isOpaque = false
            window.backgroundColor = .black
            window.hasShadow = false
            window.alphaValue = 0
            self.window = window
        }
        // Re-frame in case the chosen display changed.
        window?.setFrame(settings.screenForNightMode().frame, display: true)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        // Fade in.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = settings.animationSpeed.transitionDuration
            window?.animator().alphaValue = 1
        }
        NotificationCenter.default.post(name: .lyraNightModeVisibilityChanged, object: nil)
    }

    func hide() {
        guard let window = window, window.isVisible else { return }
        // Fade out, then order out once the fade finishes.
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = settings.animationSpeed.transitionDuration
            window.animator().alphaValue = 0
        }, completionHandler: {
            window.orderOut(nil)
            // Stay at 0 so the next show() fades in from transparent.
            window.alphaValue = 0
        })
        NotificationCenter.default.post(name: .lyraNightModeVisibilityChanged, object: nil)
    }

    func toggle() {
        if isVisible { hide() } else { show() }
    }

    @objc private func hideFromNotification() {
        hide()
    }
}

extension Notification.Name {
    static let lyraHideNightMode = Notification.Name("LyraHideNightMode")
}
