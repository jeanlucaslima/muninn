import Testing
import Foundation
import AppKit
import MuninnLedger
@testable import muninn_menubar

// The Ledger is wired into the menu bar app in-process and reads history only
// through the helper. These run headlessly and touch no data directory: the
// socket path below leads nowhere. scripts/e2e-ledger.sh uses a real helper.

@MainActor
@Suite struct LedgerWiringTests {

    @Test func withoutAHelperTheLedgerSaysSoAndShowsNothing() async {
        let client = DaemonClient(socketPath: "/tmp/muninn-no-such-helper-\(UUID().uuidString.prefix(8)).sock")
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

    // D43: ⌘Q closes the book (the window), ⌥⌘Q quits Muninn, ⌘W closes.
    @Test func theLedgerMenuClosesTheBookOnCommandQAndQuitsOnOptionCommandQ() {
        let menu = LedgerWindowController().makeMenu()
        let appMenu = menu.items.first?.submenu

        let closeBook = appMenu?.items.first { $0.keyEquivalent == "q" && $0.keyEquivalentModifierMask == [.command] }
        #expect(closeBook?.action == #selector(NSWindow.performClose(_:)))   // ⌘Q → close the window

        let quit = appMenu?.items.first { $0.keyEquivalent == "q" && $0.keyEquivalentModifierMask == [.command, .option] }
        #expect(quit?.action == #selector(NSApplication.terminate(_:)))      // ⌥⌘Q → quit Muninn

        let windowMenu = menu.items.first { $0.submenu?.title == "Window" }?.submenu
        let close = windowMenu?.items.first { $0.keyEquivalent == "w" }
        #expect(close?.action == #selector(NSWindow.performClose(_:)))       // ⌘W → close
    }

    // The app menu and the menu bar icon's menu share this item, so neither
    // can offer ⌘Q as a way to quit.
    @Test func quittingTakesOptionCommandQ() {
        let quit = LedgerWindowController.quitItem()
        #expect(quit.keyEquivalent == "q")
        #expect(quit.keyEquivalentModifierMask == [.command, .option])
        #expect(quit.action == #selector(NSApplication.terminate(_:)))
    }

    // The menu is honest: Settings… ⌘,, and no Cut/Paste into a read-only window.
    @Test func theMenuHasSettingsAndNoCutOrPaste() {
        let menu = LedgerWindowController().makeMenu()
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
