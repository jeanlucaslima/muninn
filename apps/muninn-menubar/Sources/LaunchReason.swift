import AppKit
import Carbon

enum LaunchReason {
    /// Whether macOS started the app as a login item, from the event that
    /// launched it (`NSAppleEventManager.shared().currentAppleEvent`, valid only
    /// during `applicationDidFinishLaunching`).
    static func isLoginItem(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventID == AEEventID(kAEOpenApplication) else { return false }
        return event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }
}
