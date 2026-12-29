import AppKit
import Foundation
import Testing
@testable import muninn_menubar

// Carries out the real "Quit Completely" menu item, which ends this process, so
// it runs only from scripts/e2e-quit.sh. The script looks for the printed lines:
// an exit status of 0 can't tell a deliberate quit from a refused one.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MUNINN_E2E_QUIT"] != nil))
struct QuitEndToEndTests {
    @Test func theMenuItemStopsMuninnAndTerminateAloneDoesNot() throws {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate

        app.terminate(nil)
        print("e2e-quit: terminate alone was refused")

        let observer = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: nil
        ) { _ in
            print("e2e-quit: Quit Completely is stopping Muninn")
            fflush(stdout)
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        fflush(stdout)
        let item = LedgerWindowController.quitItem()
        // A nil target, as in both menus: the responder chain finds the delegate.
        #expect(app.sendAction(try #require(item.action), to: item.target, from: item))
        Issue.record("still running after Quit Completely")
        withExtendedLifetime(delegate) {}
    }
}
