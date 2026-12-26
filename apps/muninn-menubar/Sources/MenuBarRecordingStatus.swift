import MuninnLedger
import MuninnUI

/// Bridges the menu bar keeper's resolved state to the Ledger's recording eye,
/// so the window shows the helper's real state (the same one the menu bar
/// resolves) rather than a hardcoded dot. Nil monitor → `.unknown`.
@MainActor
struct MenuBarRecordingStatus: RecordingStatusProviding {
    weak var monitor: MenuBarStatusMonitor?

    func current() -> RecordingState {
        guard let pose = monitor?.pose else { return .unknown }
        switch pose {
        case .recording: return .recording
        case .paused: return .paused
        case .noAccess: return .noAccess
        case .attention: return .attention
        }
    }
}
