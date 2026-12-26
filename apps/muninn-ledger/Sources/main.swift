// muninn-ledger: a runnable vertical slice of the Keeper's Ledger
// (docs/designs/keepers-ledger.md). A real window that renders clipboard
// history as a day-grouped, episode-ruled timeline with a reader pane — so the
// chronological spine can be *felt*. Debug builds only; never bundled into
// Muninn.app (scripts/build-app.sh builds the three shipping products only).
//
//   swift run muninn-ledger                      open the window on synthetic data
//   swift run muninn-ledger --gap 12             use a 12-minute episode gap for this run
//   swift run muninn-ledger --export out.png     render the window to PNG and quit
//
// In the window: ↑↓ move by entry, ⌥↑↓ by episode, Space toggles the reader,
// and [ / ] nudge the episode gap live so 10 min can be checked against the
// timeline. The reader never decodes images or PDFs (gated, §7).
//
// Env: MUNINN_LEDGER_DB=<path-to-a-COPY.db> reads a real-shaped store instead
// of synthetic data, read-only. It refuses Muninn's own data directory.

#if DEBUG
import AppKit
import SwiftUI
import MuninnCore
import MuninnLedger
import MuninnLedgerStore

@MainActor
func makeModel() -> LedgerModel {
    let env = ProcessInfo.processInfo.environment
    let args = CommandLine.arguments

    var gapOverride: TimeInterval?
    if let i = args.firstIndex(of: "--gap"), i + 1 < args.count, let minutes = Double(args[i + 1]) {
        gapOverride = minutes * 60
    }

    // Standalone has no live helper to ask, so the eye honestly reports "not
    // recording"; synthetic data is labelled as such in the window.
    var source: LedgerSource = SyntheticLedgerSource()
    var banner: String? = "Synthetic data"
    if let dbPath = env["MUNINN_LEDGER_DB"] {
        do {
            source = try StoreLedgerSource(path: dbPath)
            banner = nil   // a real-shaped copy, not synthetic
            FileHandle.standardError.write(Data("muninn-ledger: reading \(dbPath) (read-only)\n".utf8))
        } catch {
            FileHandle.standardError.write(Data("muninn-ledger: \(error); using synthetic data\n".utf8))
        }
    }
    return LedgerModel(
        source: source,
        gapStore: UserDefaultsGapStore(),
        gapOverride: gapOverride,
        statusProvider: FixedRecordingStatus(.synthetic),
        banner: banner)
}

@MainActor
final class LedgerDelegate: NSObject, NSApplicationDelegate {
    private var window: LedgerWindow?
    private var model: LedgerModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = makeModel()
        NSApp.mainMenu = makeMenu()
        let window = LedgerWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.ledgerModel = model
        window.title = "The Keeper's Ledger"
        window.identifier = ledgerWindowIdentifier
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(red: 0x17 / 255, green: 0x17 / 255, blue: 0x16 / 255, alpha: 1)
        window.setContentSize(NSSize(width: 1120, height: 720))
        window.contentMinSize = NSSize(width: 760, height: 480)
        window.contentView = NSHostingView(rootView: LedgerWindowView(model: model))
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        self.model = model
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    @objc private func showSettings() { model?.settingsOpen = true }
    @objc private func reloadLedger() {
        guard let model else { return }
        Task { await model.reload() }
    }

    private func makeMenu() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(.separator())
        let reload = NSMenuItem(title: "Reload", action: #selector(reloadLedger), keyEquivalent: "r")
        reload.target = self
        windowMenu.addItem(reload)
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        return main
    }
}

@MainActor
final class ExportDelegate: NSObject, NSApplicationDelegate {
    let path: String
    init(path: String) { self.path = path }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            await LedgerExport.render(makeModel(), to: URL(fileURLWithPath: path))
            NSApp.terminate(nil)
        }
    }
}

let app = NSApplication.shared
let arguments = CommandLine.arguments

// D43 proof: confirm the activation-policy switch behaves on this macOS, with
// raw output kept as evidence. .regular = 0, .accessory = 1 (NSApplication.ActivationPolicy).
if arguments.contains("--selftest-policy") {
    func report(_ label: String) {
        print("\(label): policy=\(app.activationPolicy().rawValue)")
    }
    report("initial")
    print("set .accessory -> ok=\(app.setActivationPolicy(.accessory))"); report("accessory")
    print("set .regular   -> ok=\(app.setActivationPolicy(.regular))"); report("regular")
    print("set .accessory -> ok=\(app.setActivationPolicy(.accessory))"); report("accessory")
    exit(0)
}

let delegate: NSApplicationDelegate
if let i = arguments.firstIndex(of: "--export"), i + 1 < arguments.count {
    app.setActivationPolicy(.accessory)
    delegate = ExportDelegate(path: arguments[i + 1])
} else {
    app.setActivationPolicy(.regular)
    delegate = LedgerDelegate()
}
app.delegate = delegate
app.run()

#else
import Foundation
print("muninn-ledger is a debug-only prototype. Run: swift run muninn-ledger")
exit(1)
#endif
