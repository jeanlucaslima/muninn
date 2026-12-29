import AppKit
import MuninnCore
import MuninnLedger
import MuninnUI

/// The Keeper's Ledger, opened in-process from the menu bar app
/// (docs/designs/keepers-ledger.md). One window over the history the helper
/// serves, read-only.
///
/// D43 (under development): while the Ledger window is open, Muninn is a regular
/// Dock app; when it closes, Muninn is back to the menu bar only. A manual
/// launch opens it, a login launch doesn't. Recording never stops — closing the
/// book or ⌘Q just closes the window; the keeper (the helper) keeps running.
/// Only "Quit Completely" stops Muninn (D45). ⌘Q is handled in
/// `LedgerWindow.performKeyEquivalent`; the Dock's Quit and ⌘Tab+Q are caught
/// in `AppDelegate.applicationShouldTerminate`.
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

        let win = LedgerWindow(model: model)
        win.delegate = self

        enterLedgerMode()
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = win
    }

    /// Closes the book if it's open; the keeper goes on.
    func close() {
        guard let window else { return }
        if let sheet = window.attachedSheet { window.endSheet(sheet) }
        window.close()
    }

    /// Coming back to the window re-reads all of it, not just the newest part.
    func windowDidBecomeKey(_ notification: Notification) {
        guard let model else { return }
        Task { await model.reload() }
    }

    func windowWillClose(_ notification: Notification) {
        // Closing the book never stops the keeper; drop the window and return to
        // the menu bar (the Dock tile goes away).
        window = nil
        model = nil
        leaveLedgerMode()
    }

    // MARK: - D43 activation policy

    /// Become a regular Dock app.
    private func enterLedgerMode() {
        NSApp.setActivationPolicy(.regular)
    }

    /// Back to menu-bar mode (no Dock tile), but the keeper keeps running and the
    /// raven stays. The main menu is left in place on purpose: its ⌘Q→close
    /// binding must hold app-wide, even with no window open.
    private func leaveLedgerMode() {
        NSApp.setActivationPolicy(.accessory)
    }

    /// The one way to stop Muninn, for every menu. No key equivalent: stopping
    /// the keeper has to be deliberate (D45). It reaches the app delegate through
    /// the responder chain.
    static func quitItem() -> NSMenuItem {
        NSMenuItem(title: "Quit Completely", action: #selector(AppDelegate.quitCompletely(_:)), keyEquivalent: "")
    }

    /// The app's main menu, set at launch and kept — an honest, standard menu.
    /// ⌘Q closes the book, ⌘, opens Settings. Edit carries
    /// Copy and Select All only (the window is read-only: no Cut or Paste).
    func makeMenu() -> NSMenu {
        let main = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Muninn", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(LedgerMenus.settingsItem())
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

        main.addItem(LedgerMenus.editItem())
        main.addItem(LedgerMenus.windowItem())
        return main
    }
}
