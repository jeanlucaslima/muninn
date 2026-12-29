import Foundation
import MuninnCore
import Testing
@testable import muninn_ledger_app

// Sends the Ledger's real "Quit Completely" request to the Muninn.app named in
// the environment. Opt-in: only scripts/e2e-quit.sh runs it, against its own copy.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["MUNINN_E2E_KEEPER"] != nil))
struct QuitCompletelyEndToEndTests {
    @Test func askTheKeeperToStop() throws {
        let app = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["MUNINN_E2E_KEEPER"]))
        let keeper = try #require(Keeper(ledger: MuninnBundles.ledger(in: app)))
        print("e2e-quit: keeper running before the request: \(keeper.isRunning)")
        keeper.askToQuitCompletely()
    }
}
