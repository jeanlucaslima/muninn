import AppKit
import Carbon

/// What a request to terminate Muninn may do (D45). The Dock's Quit and ⌘Tab+Q
/// arrive as a quit Apple event that no key handler or menu sees, so the app
/// delegate asks here, at the one point every request passes through.
enum QuitPolicy: Equatable {
    /// Stop Muninn, recording included.
    case stop
    /// Close the windows and keep recording.
    case closeWindows

    /// `event` is `NSAppleEventManager.shared().currentAppleEvent`, valid only
    /// while the request is being handled.
    static func decide(deliberate: Bool, event: NSAppleEventDescriptor?) -> QuitPolicy {
        deliberate || isSessionEnding(event) ? .stop : .closeWindows
    }

    /// Whether macOS is logging out, restarting or shutting down. Refusing
    /// that quit would hold up the whole session.
    static func isSessionEnding(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventClass == AEEventClass(kCoreEventClass),
              event.eventID == AEEventID(kAEQuitApplication) else { return false }
        let keyword = AEKeyword(kAEQuitReason)
        // The header calls it a parameter in one place and a property in
        // another, so look in both.
        guard let reason = event.paramDescriptor(forKeyword: keyword) ?? event.attributeDescriptor(forKeyword: keyword)
        else { return false }
        return [kAEReallyLogOut, kAELogOut, kAERestart, kAEShowRestartDialog, kAEShutDown, kAEShowShutdownDialog]
            .contains { OSType($0) == reason.enumCodeValue || OSType($0) == reason.typeCodeValue }
    }
}
