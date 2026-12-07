import AppKit

/// The menu-bar icon (moon + stars) and its menu: show/hide night mode,
/// open Settings, quit.
final class MenuBarController {

    private let statusItem: NSStatusItem
    private let nightMode: NightModeWindowController

    init(nightMode: NightModeWindowController) {
        self.nightMode = nightMode
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "moon.stars.fill",
                accessibilityDescription: "Nocturne"
            )
        }
        updateMenu()
    }

    func updateMenu() {
        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: nightMode.isVisible ? "Hide Night Mode" : "Show Night Mode",
            action: #selector(toggleNightMode),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let settingsItem = NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Nocturne",
            action: #selector(quit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func toggleNightMode() {
        nightMode.toggle()
    }

    @objc private func openSettings() {
        NSApp.sendAction(#selector(NSApplication.showSettingsWindow(_:)), to: nil, from: nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
