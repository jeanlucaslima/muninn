import AppKit
import SwiftUI

/// The Ledger's window. ⌘Q is handled **here**, in the window's own responder,
/// so it can never reach `terminate` by way of app-menu or activation timing:
/// ⌘Q and ⌘W close the book, ⌥⌘Q quits Muninn, ⌘, opens Settings, ⌘R reloads.
/// Everything routes through the pure `LedgerCommand.forKey` map, which is unit
/// tested; the window only turns a command into an action.
@MainActor
public final class LedgerWindow: NSWindow {
    /// The model whose Settings sheet and reload this window drives. Weak: the
    /// hosting controller owns both.
    public weak var ledgerModel: LedgerModel?

    /// The window every host shows: size, dark chrome and the Ledger's view.
    public convenience init(model: LedgerModel) {
        self.init(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        ledgerModel = model
        title = "The Keeper's Ledger"
        identifier = ledgerWindowIdentifier
        titlebarAppearsTransparent = true
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(Ledger.ink)
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: LedgerWindowView(model: model))
        setContentSize(NSSize(width: 1120, height: 720))
        contentMinSize = NSSize(width: 760, height: 480)
        center()
    }

    @objc func showLedgerSettings(_ sender: Any?) { ledgerModel?.settingsOpen = true }

    @objc func reloadLedger(_ sender: Any?) {
        guard let ledgerModel else { return }
        Task { await ledgerModel.reload() }
    }

    public override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        let command = LedgerCommand.forKey(
            chars: event.charactersIgnoringModifiers ?? "",
            command: flags.contains(.command),
            option: flags.contains(.option),
            shift: flags.contains(.shift),
            control: flags.contains(.control))

        switch command {
        case .closeWindow:
            performClose(nil)
            return true
        case .quitApp:
            NSApp.terminate(nil)
            return true
        case .settings:
            showLedgerSettings(nil)
            return true
        case .reload:
            reloadLedger(nil)
            return true
        case .none:
            return super.performKeyEquivalent(with: event)
        }
    }
}
