import AppKit
import SwiftUI

protocol SearchFieldDelegate: AnyObject {
    func searchFieldDidChange(_ text: String)
    func searchFieldMoveUp()
    func searchFieldMoveDown()
    func searchFieldConfirm()
    func searchFieldCancel()
    func searchFieldDeleteEntry()
    func searchFieldTogglePin()
    func searchFieldTogglePinnedOnly()
    func searchFieldTogglePause()
    func searchFieldQuit()
}

final class MuninnSearchField: NSTextField {
    weak var keyDelegate: SearchFieldDelegate?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Key equivalents go to every view in the window; act only while this
        // field is being edited (it always is in the panel).
        guard currentEditor() != nil else { return super.performKeyEquivalent(with: event) }
        switch PanelShortcut(event) {
        case .deleteEntry: keyDelegate?.searchFieldDeleteEntry()
        case .togglePause: keyDelegate?.searchFieldTogglePause()
        case .togglePin: keyDelegate?.searchFieldTogglePin()
        case .togglePinnedOnly: keyDelegate?.searchFieldTogglePinnedOnly()
        case .close: keyDelegate?.searchFieldCancel()   // ⌘Q closes the panel, never quits
        case .quit: keyDelegate?.searchFieldQuit()       // ⌥⌘Q quits Muninn
        case .edit(let action): NSApp.sendAction(action, to: currentEditor(), from: self)
        case nil: return super.performKeyEquivalent(with: event)
        }
        return true
    }
}

/// The panel's ⌘ shortcuts. Letters are matched by the character typed, not
/// the key's position, so they follow the keyboard layout.
enum PanelShortcut: Equatable {
    case deleteEntry, togglePin, togglePinnedOnly, togglePause, close, quit
    /// Standard editing. A menu bar app has no Edit menu to provide these.
    case edit(Selector)

    init?(_ event: NSEvent) {
        self.init(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers ?? "",
                  modifiers: event.modifierFlags)
    }

    init?(keyCode: UInt16, characters: String, modifiers: NSEvent.ModifierFlags) {
        let flags = modifiers.intersection([.command, .shift, .option, .control])
        if keyCode == 0x33, flags == .command { // ⌘⌫
            self = .deleteEntry
            return
        }
        switch (characters.lowercased(), flags) {
        case ("p", .command): self = .togglePin
        case ("p", [.command, .option]): self = .togglePinnedOnly
        case ("p", [.command, .shift]): self = .togglePause
        case ("q", .command): self = .close                 // ⌘Q closes the panel
        case ("q", [.command, .option]): self = .quit        // ⌥⌘Q quits Muninn
        case ("a", .command): self = .edit(#selector(NSText.selectAll(_:)))
        case ("c", .command): self = .edit(#selector(NSText.copy(_:)))
        case ("x", .command): self = .edit(#selector(NSText.cut(_:)))
        case ("v", .command): self = .edit(#selector(NSText.paste(_:)))
        default: return nil
        }
    }
}

struct SearchField: NSViewRepresentable {
    @Binding var text: String
    weak var keyDelegate: SearchFieldDelegate?

    func makeNSView(context: Context) -> MuninnSearchField {
        let field = MuninnSearchField()
        field.placeholderString = "Search clipboard..."
        field.isBordered = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 14)
        field.backgroundColor = .clear
        field.delegate = context.coordinator
        field.keyDelegate = keyDelegate
        return field
    }

    func updateNSView(_ nsView: MuninnSearchField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.keyDelegate = keyDelegate

        DispatchQueue.main.async {
            if let window = nsView.window, window.firstResponder != nsView.currentEditor() {
                window.makeFirstResponder(nsView)
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        let parent: SearchField

        init(_ parent: SearchField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            parent.text = field.stringValue
            parent.keyDelegate?.searchFieldDidChange(field.stringValue)
        }

        // Intercept commands from the field editor — this is where arrow keys,
        // Return, and Escape actually arrive while the text field is being edited.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.moveUp(_:)):
                parent.keyDelegate?.searchFieldMoveUp()
                return true
            case #selector(NSResponder.moveDown(_:)):
                parent.keyDelegate?.searchFieldMoveDown()
                return true
            case #selector(NSResponder.insertNewline(_:)):
                parent.keyDelegate?.searchFieldConfirm()
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                parent.keyDelegate?.searchFieldCancel()
                return true
            default:
                return false
            }
        }
    }
}
