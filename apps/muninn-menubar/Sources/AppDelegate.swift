import AppKit
import Combine
import MuninnUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panelController: PanelController!
    private let hotKeyManager = HotKeyManager()
    private let helperManager = HelperManager()
    private let ledgerWindowController = LedgerWindowController()
    private var statusMonitor: MenuBarStatusMonitor?
    private var hotKeyRegistered = true
    /// Set only while "Quit Completely" (or setup's Quit) is being carried out.
    private var quittingDeliberately = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isLoginLaunch = LaunchReason.isLoginItem(NSAppleEventManager.shared().currentAppleEvent)
        // Set even with no window, so ⌘Q always means close.
        NSApp.mainMenu = ledgerWindowController.makeMenu()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            // The keeper raven; its eye shows the helper's state (docs/brand.md).
            statusMonitor = MenuBarStatusMonitor(button: button)
            button.action = #selector(statusItemClicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // The Ledger's recording eye reads the same resolved state as the menu bar.
        ledgerWindowController.statusProvider = MenuBarRecordingStatus(monitor: statusMonitor)

        panelController = PanelController(statusItem: statusItem)

        let hotKeyStatus = hotKeyManager.register { [weak self] in
            DispatchQueue.main.async {
                self?.panelController.toggle()
            }
        }

        hotKeyRegistered = hotKeyStatus == noErr
        if !hotKeyRegistered {
            print("muninn: couldn't register ⌘⌥V (OSStatus \(hotKeyStatus)); open the panel from the menu bar")
        }

        // ⌘⌥L opens the Ledger. If it's unavailable, the menu item still works.
        let ledgerHotKeyStatus = hotKeyManager.registerLedger { [weak self] in
            Task { @MainActor in self?.ledgerWindowController.open() }
        }
        if ledgerHotKeyStatus != noErr {
            print("muninn: couldn't register ⌘⌥L (OSStatus \(ledgerHotKeyStatus)); open the Ledger from the menu")
        }

        helperManager.start()
        statusMonitor?.start(helper: helperManager, panel: panelController.panelModel)

        if FirstRunManager.isFirstRun {
            // TODO: detect login-item launch vs user-initiated to avoid
            // showing setup panel unexpectedly on login-item startup.
            let setupViewModel = SetupViewModel(actions: SetupActions(
                enableLaunchAtLogin: LoginItemManager.enable,
                installCLI: CLIInstaller.install,
                markComplete: FirstRunManager.markComplete,
                retryHelper: { [helperManager] in helperManager.start() },
                quit: { [weak self] in self?.quitCompletely(nil) }
            ))
            helperManager.$status.assign(to: &setupViewModel.$helperStatus)
            helperManager.$helperLaunched.assign(to: &setupViewModel.$helperLaunched)
            panelController.showSetup(viewModel: setupViewModel)
            panelController.open()
        }

        // Launching Muninn opens the Ledger window (a regular Dock app); at login
        // it starts in the menu bar only. The raven is always present, and closing
        // the window drops to menu-bar mode without stopping the keeper (D43).
        if !isLoginLaunch { ledgerWindowController.open() }
    }

    /// Every request to quit passes through here, including the ones no key
    /// handler sees: the Dock's Quit and ⌘Tab+Q (D45, issue #16).
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let event = NSAppleEventManager.shared().currentAppleEvent
        switch QuitPolicy.decide(deliberate: quittingDeliberately, event: event) {
        case .stop:
            return .terminateNow
        case .closeWindows:
            ledgerWindowController.close()
            panelController?.close()
            return .terminateCancel
        }
    }

    /// The deliberate way to stop Muninn, recording included.
    @objc func quitCompletely(_ sender: Any?) {
        // An open Settings sheet would hold up terminate.
        ledgerWindowController.close()
        quittingDeliberately = true
        NSApp.terminate(sender)
        // Reached only if the quit didn't happen; it mustn't allow a later one.
        quittingDeliberately = false
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusMonitor?.stop()
        helperManager.stop()
    }

    /// Muninn is a keeper that lives in the menu bar: closing the Ledger window
    /// (or any window) never quits it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Relaunching Muninn (Spotlight, Finder, Dock) while it already runs in
    /// menu-bar mode reopens the window — it's a window app, so reactivation
    /// should always bring the window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { ledgerWindowController.open() }
        return true
    }

    /// Left click toggles the panel; right click (or ⌃-click) shows the menu.
    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            panelController.toggle()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        if let statusMonitor {
            // Says in words what the icon shows.
            let state = NSMenuItem(title: statusMonitor.stateDescription, action: nil, keyEquivalent: "")
            state.isEnabled = false
            menu.addItem(state)
            if !hotKeyRegistered {
                let hotKey = NSMenuItem(title: "⌥⌘V isn't available; click the icon instead", action: nil, keyEquivalent: "")
                hotKey.isEnabled = false
                menu.addItem(hotKey)
            }
            menu.addItem(.separator())
        }
        let login = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = LoginItemManager.isEnabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        // The Keeper's Ledger: a window over the history the keeper already holds.
        // Opens in-process and puts Muninn in the Dock while it's open (D43);
        // reading only, never stops recording.
        let ledger = NSMenuItem(title: "Open the Ledger…", action: #selector(openLedger), keyEquivalent: "l")
        ledger.keyEquivalentModifierMask = [.command, .option]
        ledger.target = self
        menu.addItem(ledger)
        menu.addItem(.separator())
        menu.addItem(LedgerWindowController.quitItem())
        // Pop up under the button; never attached, so a left click keeps
        // toggling the panel. popUp runs the menu synchronously.
        guard let button = statusItem.button else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
    }

    /// Opens the Ledger window in this process.
    @objc private func openLedger() {
        ledgerWindowController.open()
    }

    @objc private func toggleLaunchAtLogin() {
        if LoginItemManager.isEnabled {
            LoginItemManager.disable()
        } else if !LoginItemManager.enable() {
            let alert = NSAlert()
            alert.messageText = "Muninn couldn't turn on Launch at Login."
            alert.informativeText = "Try again, or add it in System Settings → General → Login Items."
            alert.runModal()
        }
    }
}
