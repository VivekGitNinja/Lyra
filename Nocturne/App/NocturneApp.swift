import SwiftUI

/// Nocturne — a free, open-source night-setup music experience for macOS.
/// The app lives in the menu bar; the night-mode window is shown on demand
/// (menu bar, keyboard shortcut, or automatically when music starts playing).
@main
struct NocturneApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // The system-managed Settings window (opens with Cmd-, and from the
        // menu-bar menu). No main window: this is a menu-bar app.
        Settings {
            SettingsView()
                .environmentObject(SettingsStore.shared)
        }
    }
}
