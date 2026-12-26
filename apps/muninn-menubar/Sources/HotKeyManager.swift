import Carbon
import Foundation

// Global callback storage, keyed by hot-key id — accessed only on the main
// thread via the Carbon event handler.
nonisolated(unsafe) private var hotKeyHandlers: [UInt32: () -> Void] = [:]

/// Registers one or more global hot keys. ⌘⌥V opens the panel; ⌘⌥L opens the
/// Ledger. Each id gets its own handler; the Carbon callback dispatches by id.
final class HotKeyManager: @unchecked Sendable {
    /// Stable ids for the signature "MUNN".
    enum ID: UInt32 { case panel = 1, ledger = 2 }

    private var refs: [EventHotKeyRef] = []
    private var handlerInstalled = false

    /// Registers ⌘⌥V (the panel). Kept for the existing call site.
    @discardableResult
    func register(handler: @escaping () -> Void) -> OSStatus {
        register(.panel, keyCode: UInt32(kVK_ANSI_V), modifiers: UInt32(cmdKey | optionKey), handler: handler)
    }

    /// Registers ⌘⌥L (the Ledger).
    @discardableResult
    func registerLedger(handler: @escaping () -> Void) -> OSStatus {
        register(.ledger, keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(cmdKey | optionKey), handler: handler)
    }

    @discardableResult
    func register(_ id: ID, keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) -> OSStatus {
        if !handlerInstalled {
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            let installStatus = InstallEventHandler(
                GetApplicationEventTarget(),
                { _, event, _ -> OSStatus in
                    var hkID = EventHotKeyID()
                    GetEventParameter(
                        event, EventParamName(kEventParamDirectObject),
                        EventParamType(typeEventHotKeyID), nil,
                        MemoryLayout<EventHotKeyID>.size, nil, &hkID)
                    hotKeyHandlers[hkID.id]?()
                    return noErr
                },
                1, &eventType, nil, nil
            )
            guard installStatus == noErr else { return installStatus }
            handlerInstalled = true
        }

        hotKeyHandlers[id.rawValue] = handler
        let hotKeyID = EventHotKeyID(signature: OSType(0x4D554E4E), id: id.rawValue) // "MUNN"
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if let ref { refs.append(ref) }
        return status
    }

    func unregister() {
        for ref in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        hotKeyHandlers.removeAll()
    }

    deinit {
        unregister()
    }
}
