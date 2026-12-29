import AppKit
import Carbon
import Testing
@testable import muninn_menubar

// D45 and issue #16. The events are constructed here; scripts/e2e-quit.sh sends
// a real quit request to a running app. That macOS gives the reason at logout
// needs a real logout (docs/handoff.md).
@MainActor
@Suite struct QuitPolicyTests {
    private func quitEvent(reason: Int? = nil, asAttribute: Bool = false, id: Int = Int(kAEQuitApplication)) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(
            eventClass: AEEventClass(kCoreEventClass), eventID: AEEventID(id), targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        if let reason {
            let value = NSAppleEventDescriptor(enumCode: OSType(reason))
            if asAttribute {
                event.setAttribute(value, forKeyword: AEKeyword(kAEQuitReason))
            } else {
                event.setParam(value, forKeyword: AEKeyword(kAEQuitReason))
            }
        }
        return event
    }

    @Test func aQuitRequestOnlyClosesTheWindows() {
        #expect(QuitPolicy.decide(deliberate: false, event: quitEvent()) == .closeWindows)   // Dock, ⌘Tab+Q
        #expect(QuitPolicy.decide(deliberate: false, event: nil) == .closeWindows)
    }

    @Test func quitCompletelyStops() {
        #expect(QuitPolicy.decide(deliberate: true, event: nil) == .stop)
    }

    @Test(arguments: [kAEReallyLogOut, kAELogOut, kAERestart, kAEShowRestartDialog, kAEShutDown, kAEShowShutdownDialog].map { Int($0) })
    func theEndOfTheSessionIsNeverBlocked(reason: Int) {
        #expect(QuitPolicy.decide(deliberate: false, event: quitEvent(reason: reason)) == .stop)
        #expect(QuitPolicy.decide(deliberate: false, event: quitEvent(reason: reason, asAttribute: true)) == .stop)
    }

    @Test func anotherReasonOrEventIsNotTheEndOfTheSession() {
        #expect(!QuitPolicy.isSessionEnding(quitEvent(reason: Int(kAEQuitAll))))
        #expect(!QuitPolicy.isSessionEnding(quitEvent(reason: Int(kAEReallyLogOut), id: Int(kAEOpenApplication))))
    }

    @Test func quittingCompletelyHasNoShortcut() {
        #expect(AppDelegate.quitItem().keyEquivalent.isEmpty)
        #expect(AppDelegate.quitItem().action == #selector(AppDelegate.quitCompletely(_:)))
    }

    @Test func theAppDelegateRefusesAQuitNobodyAskedFor() {
        #expect(AppDelegate().applicationShouldTerminate(NSApplication.shared) == .terminateCancel)
    }
}
