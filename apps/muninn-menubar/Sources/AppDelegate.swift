import AppKit
import Combine
import MuninnUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var panelController: PanelController!
    private let hotKeyManager = HotKeyManager()
    private let helperManager = HelperManager()
    private var statusMonitor: MenuBarStatusMonitor?
    private var hotKeyRegistered = true

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            // The keeper raven; its eye shows the helper's state (docs/brand.md).
            statusMonitor = MenuBarStatusMonitor(button: button)
            button.action = #selector(statusItemClicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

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
                quit: { NSApplication.shared.terminate(nil) }
            ))
            helperManager.$status.assign(to: &setupViewModel.$helperStatus)
            helperManager.$helperLaunched.assign(to: &setupViewModel.$helperLaunched)
            panelController.showSetup(viewModel: setupViewModel)
            panelController.open()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusMonitor?.stop()
        helperManager.stop()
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
        let quit = NSMenuItem(title: "Quit Muninn", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        // Pop up under the button; never attached, so a left click keeps
        // toggling the panel. popUp runs the menu synchronously.
        guard let button = statusItem.button else { return }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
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
