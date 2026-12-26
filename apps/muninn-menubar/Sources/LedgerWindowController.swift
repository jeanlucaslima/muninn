import AppKit
import SwiftUI
import MuninnCore
import MuninnLedger
import MuninnUI

/// The Keeper's Ledger, opened in-process from the menu bar app
/// (docs/designs/keepers-ledger.md). One window over the history the helper
/// serves, read-only.
///
/// D43 (resolved, Dock-while-open): while a Ledger window is open, Muninn is a
/// regular Dock app with an app menu; when the last Ledger window closes it
/// returns to a menu-bar-only accessory. Recording never stops — closing the
/// book or ⌘Q just closes the window; the keeper (the helper) keeps running.
/// ⌥⌘Q (and the menu bar menu's Quit) actually quits Muninn. ⌘Q is handled in
/// `LedgerWindow.performKeyEquivalent`, so it can never reach `terminate`.
@MainActor
final class LedgerWindowController: NSObject, NSWindowDelegate {
    private var window: LedgerWindow?
    private var model: LedgerModel?

    /// Supplies the live recording state to the window's eye. Set by the app
    /// delegate once the status monitor exists.
    var statusProvider: (any RecordingStatusProviding)?

    private let gapStore = UserDefaultsGapStore()

    func open() {
        if let window {
            enterLedgerMode()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let model = LedgerModel(
            source: HelperLedgerSource(client: DaemonClient()),
            gapStore: gapStore,
            statusProvider: statusProvider)
        self.model = model

        let win = LedgerWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        win.ledgerModel = model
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

    /// Coming back to the window re-reads all of it, not just the newest part.
    func windowDidBecomeKey(_ notification: Notification) { reloadLedger() }

    func windowWillClose(_ notification: Notification) {
        // Closing the book never stops the keeper; drop the window and return to
        // the menu bar (Dock tile and app menu go away).
        window = nil
        model = nil
        leaveLedgerMode()
    }

    // MARK: - Menu actions

    @objc private func showSettings() { model?.settingsOpen = true }

    @objc private func reloadLedger() {
        guard let model else { return }
        Task { await model.reload() }
    }

    // MARK: - D43 activation policy

    /// Become a regular Dock app with the Ledger's app menu.
    private func enterLedgerMode() {
        NSApp.setActivationPolicy(.regular)
        NSApp.mainMenu = makeMenu()
    }

    /// Back to menu-bar mode (no Dock tile), but the keeper keeps running and the
    /// raven stays. The main menu is left in place on purpose: its ⌘Q→close /
    /// ⌥⌘Q→quit bindings must hold app-wide, so ⌘Q can never reach `terminate`
    /// even with no window open.
    private func leaveLedgerMode() {
        NSApp.setActivationPolicy(.accessory)
    }

    /// The one way to quit, for every menu: ⌥⌘Q, because ⌘Q only closes (D43).
    static func quitItem() -> NSMenuItem {
        let quit = NSMenuItem(title: "Quit Muninn", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command, .option]
        return quit
    }

    /// The app menu shown while the Ledger is open — an honest, standard menu.
    /// ⌘Q closes the book, ⌥⌘Q quits Muninn, ⌘, opens Settings. Edit carries
    /// Copy and Select All only (the window is read-only: no Cut or Paste).
    func makeMenu() -> NSMenu {
        let main = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Muninn", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(.separator())
        let services = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: "Services")
        services.submenu = servicesMenu
        NSApplication.shared.servicesMenu = servicesMenu
        appMenu.addItem(services)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Muninn", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = NSMenuItem(title: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        // ⌘Q closes the book, not the keeper.
        appMenu.addItem(NSMenuItem(title: "Close the Ledger", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "q"))
        appMenu.addItem(Self.quitItem())
        appItem.submenu = appMenu
        main.addItem(appItem)

        // Edit menu — read-only window: Copy and Select All only.
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)

        // Window menu
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(.separator())
        let reload = NSMenuItem(title: "Reload", action: #selector(reloadLedger), keyEquivalent: "r")
        reload.target = self
        windowMenu.addItem(reload)
        windowItem.submenu = windowMenu
        main.addItem(windowItem)

        return main
    }
}
