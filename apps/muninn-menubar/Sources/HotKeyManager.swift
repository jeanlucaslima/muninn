import Carbon
import Foundation

// Global callback storage — accessed only from main thread via Carbon event handler
nonisolated(unsafe) private var hotKeyHandler: (() -> Void)?

final class HotKeyManager: @unchecked Sendable {
    private var hotKeyRef: EventHotKeyRef?

    /// Registers ⌘⌥V. Returns the first failing OSStatus, or `noErr`.
    @discardableResult
    func register(handler: @escaping () -> Void) -> OSStatus {
        hotKeyHandler = handler

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ -> OSStatus in
                hotKeyHandler?()
                return noErr
            },
            1,
            &eventType,
            nil,
            nil
        )
        guard installStatus == noErr else { return installStatus }

        // Cmd+Option+V: keycode 9 (V), modifiers cmdKey | optionKey
        let hotKeyID = EventHotKeyID(
            signature: OSType(0x4D554E4E), // "MUNN"
            id: 1
        )

        let modifiers = UInt32(cmdKey | optionKey)

        return RegisterEventHotKey(
            UInt32(kVK_ANSI_V),
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        hotKeyHandler = nil
    }

    deinit {
        unregister()
    }
}
