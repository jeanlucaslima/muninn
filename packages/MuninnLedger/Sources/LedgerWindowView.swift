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
            if let reason = model.staleReason {
                Text("This page may be out of date. \(reason)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Ledger.ember)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 8)
            }
            Rectangle().fill(Ledger.border).frame(height: 1)
            content
        }
        .background(Ledger.ink)
        .background(KeyMonitorView(model: model))
        .environment(\.colorScheme, .dark)
        .animation(.easeOut(duration: 0.16), value: model.readerOpen)
        .task { await model.follow() }
        .task { await model.pollRecording() }
        .sheet(isPresented: Binding(get: { model.settingsOpen }, set: { model.settingsOpen = $0 })) {
            LedgerSettingsView(model: model)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.loadState {
        case .loading:
            LedgerMessageView(systemImage: "hourglass", title: "Reading the ledger…", detail: nil)
        case .empty:
            LedgerMessageView(
                systemImage: "tray",
                title: "Nothing recorded yet",
                detail: "When the keeper captures something, it will appear here.")
        case .unavailable:
            LedgerMessageView(
                systemImage: "hourglass",
                title: "Waiting for the keeper",
                detail: LedgerSourceError.helperUnavailable.description, tint: Ledger.ember)
        case .failed(let message):
            LedgerMessageView(
                systemImage: "exclamationmark.triangle",
                title: "The ledger couldn't be read",
                detail: message, tint: Ledger.ember)
        case .loaded:
            HStack(spacing: 0) {
                TimelineView(model: model)
                    .frame(minWidth: 420, maxWidth: .infinity)
                if model.readerOpen {
                    Rectangle().fill(Ledger.border).frame(width: 1)
                    ReaderPaneView(selected: model.selectedEntry, entry: model.readerEntry, error: model.readingError)
                        .task(id: model.selection) { await model.readSelection() }
                        .frame(width: 360)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
    }
}

/// A full-pane message for the loading / empty / error states, so the window
/// never renders a blank rectangle or stand-in data.
private struct LedgerMessageView: View {
    let systemImage: String
    let title: String
    let detail: String?
    var tint: Color = Ledger.boneDim

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Ledger.bone)
            if let detail {
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Ledger.boneDim)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .frame(maxWidth: 420)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ledger.ink)
    }
}

/// Toolbar (§5.1): no title (the window's own title bar carries it) and no
/// sticky tuning note. It shows the gap readout next to a Settings button, an
/// honest recording eye, and a "Synthetic data" badge when the data isn't real.
private struct LedgerToolbar: View {
    let model: LedgerModel

    var body: some View {
        HStack(spacing: 12) {
            if let banner = model.banner {
                SyntheticBadge(text: banner)
            }

            Spacer()

            Button {
                model.settingsOpen = true
            } label: {
                HStack(spacing: 6) {
                    Text("\(model.gapMinutes) min episodes")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Ledger.boneDim)
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 11))
                        .foregroundStyle(Ledger.boneDim)
                }
            }
            .buttonStyle(.plain)
            .help("Settings (⌘,) — tune the episode gap")

            RecordingEye(state: model.recording)
        }
        .padding(.horizontal, 18)
        .frame(height: 46)
        .background(Ledger.ink)
    }
}

private struct SyntheticBadge: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .tracking(0.4)
            .foregroundStyle(Ledger.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(Ledger.ember))
            .accessibilityLabel("Showing synthetic data, not real history")
    }
}

/// The recording light, reflecting the helper's real state — never a hardcoded
/// dot. Red only while actually recording; otherwise a dim, honest label.
private struct RecordingEye: View {
    let state: RecordingState

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 8, height: 8)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(Ledger.boneDim)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }

    private var dotColor: Color {
        switch state {
        case .recording: return Ledger.eye
        case .attention: return Ledger.ember
        case .paused, .noAccess, .synthetic, .unknown: return Ledger.boneFaint
        }
    }

    private var label: String {
        switch state {
        case .recording: return "Recording"
        case .paused: return "Paused"
        case .noAccess: return "No clipboard access"
        case .attention: return "Helper not responding"
        case .synthetic: return "Not recording"
        case .unknown: return "Checking…"
        }
    }
}

// MARK: - Keyboard

/// Keyboard-first navigation (§5.6): ↑↓ by entry, ⌥↑↓ by episode, Space toggles
/// the reader. `[` / `]` nudge the episode gap live (an undocumented accelerator;
/// Settings is the real control). ⌘ equivalents are left to the window.
enum LedgerKeys {
    @MainActor
    static func handle(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, model: LedgerModel) -> Bool {
        // Leave ⌘ combinations to the window/menu (Close, Quit, Settings, Reload).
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
