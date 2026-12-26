import Testing
import Foundation
import AppKit
import MuninnLedger
import MuninnLedgerStore
@testable import muninn_menubar

// The Ledger is wired into the menu bar app in-process: the menu item opens a
// window whose model reads the app's own store read-only (`AppLedgerSource`).
//
// These run headlessly (no window). In a test/dev build `MuninnPaths` points at
// the isolated dev store, which doesn't exist here, so `AppLedgerSource` reads
// no entries — and, importantly, does **not** substitute synthetic data. The
// real-store query path is validated separately in `MuninnLedgerStoreTests`.

@MainActor
@Suite struct LedgerWiringTests {

    @Test func appSourceReturnsNoEntriesWhenNoStoreIsPresentNeverSynthetic() async throws {
        let entries = try await AppLedgerSource().load()
        #expect(entries.isEmpty)   // honest empty, not a fake session
    }

    @Test func aMissingStoreRendersAnExplicitEmptyState() async {
        let model = LedgerModel(source: AppLedgerSource())
        await model.load()
        #expect(model.loadState == .empty)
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
