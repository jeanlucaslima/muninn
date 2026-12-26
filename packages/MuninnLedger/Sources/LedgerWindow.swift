import AppKit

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
            ledgerModel?.settingsOpen = true
            return true
        case .reload:
            if let model = ledgerModel {
                Task { await model.reload() }
            }
            return true
        case .none:
            return super.performKeyEquivalent(with: event)
        }
    }
}
