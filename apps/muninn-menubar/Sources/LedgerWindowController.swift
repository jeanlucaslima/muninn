import AppKit
import SwiftUI
import MuninnCore
import MuninnStore
import MuninnLedger

/// The Keeper's Ledger, opened in-process from the menu bar app
/// (docs/designs/keepers-ledger.md). One window over the store that already
/// exists, read-only.
///
/// D43 (resolved, Dock-while-open): while a Ledger window is open, Muninn is a
/// regular Dock app with an app menu; when the last Ledger window closes it
/// returns to a menu-bar-only accessory. Recording never stops — closing the
/// book or quitting from its ⌘Q just closes the window; the keeper (the helper)
/// keeps running. ⌥⌘Q (and the menu bar menu's Quit) actually quits Muninn.
@MainActor
final class LedgerWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func open() {
        if let window {
            enterLedgerMode()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let model = LedgerModel(source: AppLedgerSource())
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        win.title = "The Keeper's Ledger"
        win.identifier = ledgerWindowIdentifier
        win.titlebarAppearsTransparent = true
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = NSColor(red: CGFloat(0x17) / 255, green: CGFloat(0x17) / 255, blue: CGFloat(0x16) / 255, alpha: 1)
        win.contentMinSize = NSSize(width: 760, height: 480)
        win.contentView = NSHostingView(rootView: LedgerWindowView(model: model))
        win.center()
        win.isReleasedWhenClosed = false
        win.delegate = self

        enterLedgerMode()
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = win
    }

    func windowWillClose(_ notification: Notification) {
        // Closing the book never stops the keeper; drop the window and return to
        // the menu bar (Dock tile and app menu go away).
        window = nil
        leaveLedgerMode()
    }

    // MARK: - D43 activation policy

    /// Become a regular Dock app with the Ledger's app menu.
    private func enterLedgerMode() {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = Self.makeMenu()
    }

    /// Back to a menu-bar-only accessory. Removing the menu restores the panel's
    /// own ⌘Q handling (it intercepts ⌘Q in its search field, not via a menu).
    private func leaveLedgerMode() {
        NSApp.setActivationPolicy(.accessory)
        NSApp.mainMenu = nil
    }

    /// The app menu shown while the Ledger is open. ⌘Q closes the book (the
    /// window), ⌘W closes the window, ⌥⌘Q quits Muninn; Edit carries the
    /// clipboard verbs so the reader's text selection can be copied.
    static func makeMenu() -> NSMenu {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        // ⌘Q closes the book, not the keeper.
        let closeBook = NSMenuItem(title: "Close the Ledger", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "q")
        appMenu.addItem(closeBook)
        appMenu.addItem(.separator())
        // The clear, explicit way to actually quit Muninn.
        let quit = NSMenuItem(title: "Quit Muninn", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(quit)
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        return main
    }
}

/// Reads the app's own store, read-only, and maps each `capture_events` row to a
/// `LedgerEntry` with the existing queries (WAL lets this run while the helper
/// writes, design §4.2). Falls back to synthetic data when the store is missing
/// or empty, so the prototype always shows something.
struct AppLedgerSource: LedgerSource {
    let limit: Int = 500

    func load() async throws -> [LedgerEntry] {
        let path = MuninnPaths.databasePath
        guard FileManager.default.fileExists(atPath: path) else {
            return try await SyntheticLedgerSource().load()
        }
        do {
            let reader = try StoreReader(path: path)
            let limit = self.limit
            let entries = try await reader.read { db -> [LedgerEntry] in
                let ids = try db.query(
                    "SELECT id FROM content_items ORDER BY last_captured_at DESC LIMIT ?",
                    [.int(Int64(limit))]) { $0.int(0) }
                var out: [LedgerEntry] = []
                for id in ids {
                    guard let detail = try ItemQueries.detail(db, id: id),
                          let events = try ItemQueries.history(db, id: id) else { continue }
                    let s = detail.summary
                    let url = detail.representations.first(where: { $0.url != nil })?.url
                    let fileName = s.kind == .file ? s.preview : nil
                    for event in events {
                        out.append(LedgerEntry(
                            id: event.id, itemID: id, capturedAt: event.capturedAt,
                            app: event.source.name, kind: s.kind, text: detail.text,
                            url: url, fileName: fileName, byteSize: s.byteSize,
                            isPinned: s.isPinned, seenCount: s.captureCount))
                    }
                }
                return out
            }
            return entries.isEmpty ? try await SyntheticLedgerSource().load() : entries
        } catch {
            return try await SyntheticLedgerSource().load()
        }
    }
}
