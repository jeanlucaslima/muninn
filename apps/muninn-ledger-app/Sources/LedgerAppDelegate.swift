import AppKit
import MuninnCore
import MuninnLedger

/// The Keeper's Ledger as an ordinary Mac app (D43). Its process holds one
/// window over the history the helper serves and nothing else, so ⌘Q, ⌘Tab+Q,
/// the Dock's Quit and closing the window all end it, and none reach the keeper
/// (D45).
@MainActor
final class LedgerAppDelegate: NSObject, NSApplicationDelegate {
    private var window: LedgerWindow?
    private var following: Task<Void, Never>?
    private let keeper = Keeper()

    func applicationDidFinishLaunching(_ notification: Notification) {
        keeper?.startIfNeeded()
        NSApp.mainMenu = makeMenu()

        let client = LedgerClient()
        let status = HelperRecordingStatus(client: client)
        following = Task { await status.follow() }
        let model = LedgerModel(
            source: HelperLedgerSource(client: client),
            // The keeper's preferences, where the gap was saved before the split.
            gapStore: UserDefaultsGapStore(suiteName: MuninnBundles.keeperIdentifier),
            statusProvider: status)

        let window = LedgerWindow(model: model)
        self.window = window
        // An open Settings sheet would make AppKit refuse to quit.
        NotificationCenter.default.addObserver(
            self, selector: #selector(sheetWillOpen), name: NSWindow.willBeginSheetNotification, object: window)
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowDidBecomeKey), name: NSWindow.didBecomeKeyNotification, object: window)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    @objc private func sheetWillOpen(_ notification: Notification) {
        Task { window?.attachedSheet?.preventsApplicationTerminationWhenModal = false }
    }

    /// Coming back to the window re-reads all of it, not just the newest part.
    @objc private func windowDidBecomeKey(_ notification: Notification) {
        guard let model = window?.ledgerModel else { return }
        Task { await model.reload() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window?.makeKeyAndOrderFront(nil)
        return true
    }

    /// The deliberate way to stop Muninn, recording included. The keeper stops
    /// itself, and then ends this app too.
    @objc func quitCompletely(_ sender: Any?) {
        guard let keeper, keeper.isRunning else { return NSApp.terminate(sender) }
        keeper.askToQuitCompletely()
        Task {
            try? await Task.sleep(for: .seconds(5))
            // Still here: never let it look stopped when it isn't.
            guard keeper.isRunning else { return NSApp.terminate(nil) }
            let alert = NSAlert()
            alert.messageText = "Muninn is still recording."
            alert.informativeText = "It didn't answer. Right-click the raven in the menu bar and choose Quit Completely."
            alert.runModal()
        }
    }

    /// ⌘Q quits this app, as in any other. "Quit Completely" has no shortcut
    /// (D45). Edit has Copy and Select All only: the window is read-only.
    func makeMenu() -> NSMenu {
        let main = NSMenu()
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
        appMenu.addItem(withTitle: "Quit the Ledger", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenu.addItem(withTitle: "Quit Completely", action: #selector(quitCompletely(_:)), keyEquivalent: "")
        appItem.submenu = appMenu
        main.addItem(appItem)
        main.addItem(LedgerMenus.editItem())
        main.addItem(LedgerMenus.windowItem())
        return main
    }
}
