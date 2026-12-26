import AppKit
import Carbon
import Testing
@testable import muninn_menubar

// Only the event's meaning is tested here. That macOS sends it at login needs a
// real logout and login (docs/handoff.md, Open).
@Suite struct LaunchReasonTests {
    private func openEvent(_ property: Int?) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(kAEOpenApplication), targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        if let property {
            event.setParam(NSAppleEventDescriptor(enumCode: OSType(property)), forKeyword: AEKeyword(keyAEPropData))
        }
        return event
    }

    @Test func aLoginLaunchIsRecognised() {
        #expect(LaunchReason.isLoginItem(openEvent(Int(keyAELaunchedAsLogInItem))))
    }

    @Test func anyOtherLaunchIsManual() {
        #expect(!LaunchReason.isLoginItem(nil))
        #expect(!LaunchReason.isLoginItem(openEvent(nil)))
        #expect(!LaunchReason.isLoginItem(openEvent(Int(keyAELaunchedAsServiceItem))))
    }
}
