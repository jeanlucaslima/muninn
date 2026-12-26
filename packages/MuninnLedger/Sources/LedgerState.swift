import Foundation

// Injected contracts and small value types the Ledger view state needs, kept in
// the pure library so persistence, helper status and AppKit all stay in the app
// layer. None of these touch I/O: the app supplies concrete implementations.

/// Where the book is in its one load. The window renders each case explicitly,
/// so a missing or broken store is never dressed up as real history.
public enum LedgerLoadState: Sendable, Equatable {
    case loading
    case loaded
    /// The store opened but holds nothing yet.
    case empty
    /// The helper isn't answering, so there's nothing to read yet.
    case unavailable
    /// The read threw; the message is shown as-is.
    case failed(String)
}

/// Persists the one tunable (`episodeGap`) across launches. The library defines
/// the contract; the app layer backs it with `UserDefaults`. Tests use the
/// in-memory `InMemoryGapStore`.
public protocol GapStore: Sendable {
    /// The saved gap, or nil if none has been saved.
    func loadGap() -> TimeInterval?
    func saveGap(_ gap: TimeInterval)
}

/// A `GapStore` that keeps the value in memory — for tests and for a standalone
/// run that shouldn't touch any real preference.
public final class InMemoryGapStore: GapStore, @unchecked Sendable {
    private var value: TimeInterval?
    public init(_ initial: TimeInterval? = nil) { value = initial }
    public func loadGap() -> TimeInterval? { value }
    public func saveGap(_ gap: TimeInterval) { value = gap }
}

/// What the recording eye should say. Mirrors the menu bar keeper's states
/// (`RavenPose`) without depending on it, plus `synthetic` for a standalone run
/// with no live helper to ask.
public enum RecordingState: Sendable, Equatable {
    case recording
    case paused
    case noAccess
    /// The helper failed or stopped answering.
    case attention
    /// Not reading a live store (standalone / synthetic data).
    case synthetic
    /// State not known yet (first poll pending).
    case unknown
}

/// Supplies the live recording state to the model. `@MainActor` because the app
/// reads it from the menu bar status the app already resolves on the main actor.
@MainActor
public protocol RecordingStatusProviding {
    func current() -> RecordingState
}

/// A fixed recording state, for standalone/synthetic runs and tests.
@MainActor
public struct FixedRecordingStatus: RecordingStatusProviding {
    public let state: RecordingState
    public init(_ state: RecordingState) { self.state = state }
    public func current() -> RecordingState { state }
}

/// The window-level commands the Ledger binds to key equivalents. Pure, so the
/// mapping is unit-tested without an `NSEvent`: the window subclass pulls the
/// primitives off the event and calls `LedgerCommand.forKey`.
public enum LedgerCommand: Sendable, Equatable {
    /// ⌘Q and ⌘W — close the book (never quit Muninn).
    case closeWindow
    /// ⌥⌘Q — quit Muninn.
    case quitApp
    /// ⌘, — open Settings.
    case settings
    /// ⌘R — reload the timeline.
    case reload
    /// Not a Ledger command; let it travel on.
    case none

    /// Map a key to a command. `chars` is `charactersIgnoringModifiers`.
    /// ⌘Q can only ever map to `closeWindow`; ⌥⌘Q is the sole quit.
    public static func forKey(
        chars: String, command: Bool, option: Bool, shift: Bool, control: Bool
    ) -> LedgerCommand {
        guard command, !control else { return .none }
        switch chars.lowercased() {
        case "q": return option ? .quitApp : (shift ? .none : .closeWindow)
        case "w": return (option || shift) ? .none : .closeWindow
        case ",": return (option || shift) ? .none : .settings
        case "r": return (option || shift) ? .none : .reload
        default: return .none
        }
    }
}

/// The episode gap, in minutes, is clamped to this range everywhere it is set —
/// the Settings control, the saved value and the bracket accelerator.
public enum EpisodeGapLimits {
    public static let minMinutes = 1
    public static let maxMinutes = 30
    public static func clampMinutes(_ m: Int) -> Int { max(minMinutes, min(maxMinutes, m)) }
}
