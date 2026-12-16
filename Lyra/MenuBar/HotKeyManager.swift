import AppKit
import Carbon

/// Global keyboard shortcuts, implemented with the Carbon hot-key API so
/// they work even when Lyra is not the active app (no Accessibility
/// permission needed).
///
/// - ⌃⌘N      toggle night mode
/// - ⌃⌘Space  play / pause
/// - ⌃⌘←      previous track
/// - ⌃⌘→      next track
/// - ⌃⌘V      cycle visualizer style
/// - ⌃⌘G      cycle glow effect
final class HotKeyManager {

    static let shared = HotKeyManager()

    enum Action: UInt32 {
        case toggleNightMode = 1
        case playPause = 2
        case previousTrack = 3
        case nextTrack = 4
        case cycleVisualizer = 5
        case cycleGlow = 6
    }

    /// Called on the main thread when a hot key is pressed.
    var onAction: ((Action) -> Void)?

    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?

    /// (action, key code) — key codes: N=45, Space=49, Left=123,
    /// Right=124, V=9, G=5.
    private let bindings: [(Action, UInt32)] = [
        (.toggleNightMode, 45),
        (.playPause, 49),
        (.previousTrack, 123),
        (.nextTrack, 124),
        (.cycleVisualizer, 9),
        (.cycleGlow, 5),
    ]

    func register() {
        guard hotKeyRefs.isEmpty else { return }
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

        // Signature "LYRA" identifies our hot keys.
        let modifiers = UInt32(cmdKey | controlKey)
        for (action, keyCode) in bindings {
            let hotKeyID = EventHotKeyID(signature: OSType(0x4C595241), id: action.rawValue)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                keyCode,
                modifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref = ref {
                hotKeyRefs[action.rawValue] = ref
            }
            // A failed registration (shortcut taken by another app) only
            // disables that one shortcut; the rest keep working.
        }
    }

    func unregister() {
        for ref in hotKeyRefs.values {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    fileprivate func handleHotKey(id: UInt32) {
        guard let action = Action(rawValue: id) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onAction?(action)
        }
    }
}

private func hotKeyEventHandler(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    if status == noErr {
        HotKeyManager.shared.handleHotKey(id: hotKeyID.id)
    }
    return noErr
}
