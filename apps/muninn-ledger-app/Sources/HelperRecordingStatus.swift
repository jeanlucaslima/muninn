import MuninnCore
import MuninnLedger
import MuninnUI

/// The Ledger's recording eye, from the helper's own `status`, resolved the way
/// the menu bar raven resolves it.
@MainActor
final class HelperRecordingStatus: RecordingStatusProviding {
    private let client: LedgerClient
    private var state: RecordingState = .unknown
    private var misses = 0

    init(client: LedgerClient) { self.client = client }

    func current() -> RecordingState { state }

    /// Asks every 3 s, like the menu bar, until cancelled.
    func follow() async {
        while !Task.isCancelled {
            await poll()
            try? await Task.sleep(for: .seconds(3))
        }
    }

    func poll() async {
        do {
            let status = try await client.status()
            misses = 0
            show(isPaused: status.isPaused, accessDenied: status.clipboardAccess == .denied)
        } catch {
            misses += 1
            // One miss is usually a restart; keep what was last known.
            if misses >= MenuBarState.missesBeforeAttention { show(isPaused: false, accessDenied: false) }
        }
    }

    private func show(isPaused: Bool, accessDenied: Bool) {
        switch MenuBarState.resolve(helperFailed: false, consecutiveMisses: misses, isPaused: isPaused, accessDenied: accessDenied) {
        case .recording: state = .recording
        case .paused: state = .paused
        case .noAccess: state = .noAccess
        case .attention: state = .attention
        }
    }
}
