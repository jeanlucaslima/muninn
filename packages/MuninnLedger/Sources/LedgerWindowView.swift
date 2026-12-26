import SwiftUI
import AppKit
import MuninnCore

/// Identifies the Ledger window, so the key monitor only acts when the Ledger is
/// focused — it can then share a process with the panel without stealing its keys.
public let ledgerWindowIdentifier = NSUserInterfaceItemIdentifier("muninn.ledger")

/// The whole window (§5): a stable spine (toolbar + timeline) with the reader
/// toggled on the right. Dark mode only, brand palette, the eye the only red.
public struct LedgerWindowView: View {
    @State private var model: LedgerModel

    public init(model: LedgerModel) {
        _model = State(initialValue: model)
    }

    public var body: some View {
        VStack(spacing: 0) {
            LedgerToolbar(model: model)
            Rectangle().fill(Ledger.border).frame(height: 1)
            HStack(spacing: 0) {
                TimelineView(model: model)
                    .frame(minWidth: 420, maxWidth: .infinity)
                if model.readerOpen {
                    Rectangle().fill(Ledger.border).frame(width: 1)
                    ReaderPaneView(entry: model.selectedEntry)
                        .frame(width: 360)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
        .background(Ledger.ink)
        .background(KeyMonitorView(model: model))
        .environment(\.colorScheme, .dark)
        .animation(.easeOut(duration: 0.16), value: model.readerOpen)
        .task { await model.load() }
    }
}

/// Toolbar: the title, the one-number gap readout (so the screenshot documents
/// the setting), and the stubbed recording eye — the only red in the window.
private struct LedgerToolbar: View {
    let model: LedgerModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "key.fill")
                .font(.system(size: 12))
                .foregroundStyle(Ledger.boneDim)
            Text("The Keeper's Ledger")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Ledger.bone)

            Spacer()

            HStack(spacing: 6) {
                Text("episodes · \(model.gapMinutes) min gap")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Ledger.boneDim)
                Text("[ / ] to tune")
                    .font(.system(size: 11))
                    .foregroundStyle(Ledger.boneFaint)
            }

            RecordingEye()
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background(Ledger.ink)
    }
}

private struct RecordingEye: View {
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Ledger.eye)
                .frame(width: 8, height: 8)
            Text("Recording")
                .font(.system(size: 11.5))
                .foregroundStyle(Ledger.boneDim)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Recording your clipboard")
    }
}

// MARK: - Keyboard

/// Keyboard-first navigation (§5.6): ↑↓ by entry, ⌥↑↓ by episode, Space toggles
/// the reader. `[` / `]` nudge the episode gap live, to feel the boundary out.
enum LedgerKeys {
    @MainActor
    static func handle(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, model: LedgerModel) -> Bool {
        // Leave ⌘ combinations to the menu (Quit, Close).
        if modifiers.contains(.command) { return false }
        let option = modifiers.contains(.option)
        switch keyCode {
        case 126: option ? model.selectPreviousEpisode() : model.selectPreviousEntry(); return true  // ↑
        case 125: option ? model.selectNextEpisode() : model.selectNextEntry(); return true          // ↓
        case 49:  model.toggleReader(); return true                                                   // space
        case 33:  model.adjustGap(byMinutes: -1); return true                                         // [
        case 30:  model.adjustGap(byMinutes: +1); return true                                         // ]
        default:  return false
        }
    }
}

/// Installs a local key monitor tied to the window's lifetime.
private struct KeyMonitorView: NSViewRepresentable {
    let model: LedgerModel

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        context.coordinator.start(model: model)
        return NSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        MainActor.assumeIsolated { coordinator.stop() }
    }

    @MainActor
    final class Coordinator {
        private var monitor: Any?

        func start(model: LedgerModel) {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                // NSEvent isn't Sendable: pull out the primitives before hopping
                // onto the main actor, and return a Bool, not the event.
                let keyCode = event.keyCode
                let modifiers = event.modifierFlags
                let handled = MainActor.assumeIsolated {
                    // Only when the Ledger is the focused window, so in a shared
                    // process the panel keeps its own keys.
                    guard NSApp.keyWindow?.identifier == ledgerWindowIdentifier else { return false }
                    return LedgerKeys.handle(keyCode: keyCode, modifiers: modifiers, model: model)
                }
                return handled ? nil : event
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }
}
