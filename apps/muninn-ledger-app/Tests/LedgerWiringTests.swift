import Testing
import Foundation
import AppKit
import MuninnLedger
import MuninnCore
@testable import muninn_ledger_app

// The Ledger app reads history only through the helper. These run headlessly and touch no data directory: the
// socket path below leads nowhere. scripts/e2e-ledger.sh uses a real helper.

@MainActor
@Suite struct LedgerWiringTests {

    @Test func withoutAHelperTheLedgerSaysSoAndShowsNothing() async {
        let client = LedgerClient(socketPath: "/tmp/muninn-no-such-helper-\(UUID().uuidString.prefix(8)).sock")
        let model = LedgerModel(source: HelperLedgerSource(client: client))
        await model.load()
        #expect(model.loadState == .unavailable)   // not "empty", and never synthetic
        #expect(model.days.isEmpty)
    }

    @Test func theModelGroupsSyntheticDataIntoDaysAndEpisodes() async {
        let model = LedgerModel(source: SyntheticLedgerSource(), banner: "Synthetic data")
        await model.load()
        #expect(model.loadState == .loaded)
        #expect(!model.days.isEmpty)
        #expect(!model.timelineRows.isEmpty)
        #expect(!model.episodeAnchors.isEmpty)
        #expect(model.selection != nil)
    }

    // D43, D45: ⌘Q quits this app as in any other; stopping the keeper has no key.
    @Test func commandQQuitsTheLedgerAndNoKeyStopsTheKeeper() throws {
        let menu = LedgerAppDelegate().makeMenu()
        let items = try #require(menu.items.first?.submenu?.items)
        let quit = try #require(items.first { $0.keyEquivalent == "q" })
        #expect(quit.action == #selector(NSApplication.terminate(_:)))
        #expect(quit.keyEquivalentModifierMask == [.command])
        let completely = try #require(items.first { $0.title == "Quit Completely" })
        #expect(completely.keyEquivalent.isEmpty)
        #expect(completely.action == #selector(LedgerAppDelegate.quitCompletely(_:)))

        let close = menu.items.first { $0.submenu?.title == "Window" }?.submenu?.items.first { $0.keyEquivalent == "w" }
        #expect(close?.action == #selector(NSWindow.performClose(_:)))
        #expect(LedgerAppDelegate().applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared))
    }

    @Test func theLedgerFindsOnlyTheMuninnItIsInside() {
        let keeper = URL(fileURLWithPath: "/tmp/a/Muninn.app")
        let ledger = MuninnBundles.ledger(in: keeper)
        #expect(MuninnBundles.keeper(containing: ledger).map(MuninnBundles.path) == MuninnBundles.path(keeper))
        #expect(MuninnBundles.keeper(containing: URL(fileURLWithPath: "/tmp/a/b/c/Muninn Ledger.app")) == nil)
    }

    @Test func aSilentHelperNeedsAttentionAfterTwoMisses() async {
        let status = HelperRecordingStatus(client: LedgerClient(socketPath: "/tmp/muninn-no-such-helper-\(UUID().uuidString.prefix(8)).sock"))
        #expect(status.current() == .unknown)
        await status.poll()
        #expect(status.current() == .unknown)
        await status.poll()
        #expect(status.current() == .attention)
    }

    // The menu is honest: Settings… ⌘,, and no Cut/Paste into a read-only window.
    @Test func theMenuHasSettingsAndNoCutOrPaste() {
        let menu = LedgerAppDelegate().makeMenu()
        let appMenu = menu.items.first?.submenu

        let settings = appMenu?.items.first { $0.keyEquivalent == "," && $0.keyEquivalentModifierMask == [.command] }
        #expect(settings?.title == "Settings…")

        let edit = menu.items.first { $0.submenu?.title == "Edit" }?.submenu
        let titles = edit?.items.map(\.title) ?? []
        #expect(titles.contains("Copy"))
        #expect(titles.contains("Select All"))
        #expect(!titles.contains("Cut"))
        #expect(!titles.contains("Paste"))
    }
}
