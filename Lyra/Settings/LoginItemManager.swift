import ServiceManagement

/// Launch-at-login via the modern SMAppService API (macOS 13+).
enum LoginItemManager {

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Registration can fail in unsigned debug builds; the Settings
            // toggle re-reads the real state when the window opens again.
        }
    }
}
