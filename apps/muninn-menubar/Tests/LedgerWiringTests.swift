import Testing
import Foundation
import AppKit
import MuninnLedger
@testable import muninn_menubar

// The Ledger is wired into the menu bar app in-process: the menu item opens a
// window whose model is driven by `AppLedgerSource`, which reads the app's own
// store read-only and falls back to synthetic data when the store is absent.
//
// These run headlessly (no window). In a test/dev build `MuninnPaths` points at
// the isolated dev store, which doesn't exist here, so the source exercises the
// synthetic fallback — proving the source → model → day-grouping pipeline the
// window uses. The real-store query path is the same one validated separately on
// a read-only copy.

@MainActor
@Suite struct LedgerWiringTests {

    @Test func appSourceProducesEntriesWhenNoStoreIsPresent() async throws {
        let entries = try await AppLedgerSource().load()
        #expect(!entries.isEmpty)   // synthetic fallback, never an empty book
    }

    @Test func theModelGroupsTheSourceIntoDaysAndEpisodes() async {
        let model = LedgerModel(source: AppLedgerSource())
        await model.load()
        #expect(!model.days.isEmpty)
        #expect(!model.timelineRows.isEmpty)
        #expect(!model.episodeAnchors.isEmpty)
        #expect(model.selection != nil)   // a row is selected on load
    }

    // D43: ⌘Q closes the book (the window), ⌥⌘Q quits Muninn, ⌘W closes.
    @Test func theLedgerMenuClosesTheBookOnCommandQAndQuitsOnOptionCommandQ() {
        let menu = LedgerWindowController.makeMenu()
        let appMenu = menu.items.first?.submenu

        let closeBook = appMenu?.items.first { $0.keyEquivalent == "q" && $0.keyEquivalentModifierMask == [.command] }
        #expect(closeBook?.action == #selector(NSWindow.performClose(_:)))   // ⌘Q → close the window

        let quit = appMenu?.items.first { $0.keyEquivalent == "q" && $0.keyEquivalentModifierMask == [.command, .option] }
        #expect(quit?.action == #selector(NSApplication.terminate(_:)))      // ⌥⌘Q → quit Muninn

        let windowMenu = menu.items.first { $0.submenu?.title == "Window" }?.submenu
        let close = windowMenu?.items.first { $0.keyEquivalent == "w" }
        #expect(close?.action == #selector(NSWindow.performClose(_:)))       // ⌘W → close
    }
}
