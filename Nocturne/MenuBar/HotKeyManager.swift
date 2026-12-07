import AppKit
import Carbon

/// Global keyboard shortcut: Control + Command + N toggles night mode.
///
/// Implemented with the Carbon hot-key API so it works even when Nocturne
/// is not the active app (no Accessibility permission needed).
final class HotKeyManager {

    static let shared = HotKeyManager()

    /// Called on the main thread when the hot key is pressed.
    var onHotKey: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    func register() {
        guard hotKeyRef == nil else { return }
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )
        guard installStatus == noErr else { return }

        // Key code 45 is "n". Signature "NOCT" identifies our hot key.
        let hotKeyID = EventHotKeyID(signature: OSType(0x4E4F4354), id: 1)
        let modifiers = UInt32(cmdKey | controlKey)
        let registerStatus = RegisterEventHotKey(
            45,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if registerStatus != noErr {
            hotKeyRef = nil
        }
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    fileprivate func handleHotKey() {
        onHotKey?()
    }
}

private func hotKeyEventHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    HotKeyManager.shared.handleHotKey()
    return noErr
}
