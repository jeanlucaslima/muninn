import AppKit
import Combine
import MuninnUI

/// Keeps the menu bar keeper in step with the helper: recording or paused from
/// `status` (polled, so a `muninn pause` from the terminal shows too), no access
/// when macOS denies the clipboard, and attention when the helper failed or
/// stopped answering.
@MainActor
final class MenuBarStatusMonitor {
    private let icon: KeeperStatusIcon
    private let client = DaemonClient()
    private var pollTask: Task<Void, Never>?
    private var subscriptions: Set<AnyCancellable> = []
    private var helperStatus: HelperStatus = .starting
    private var misses = 0
    private var isPaused = false
    private var accessDenied = false
    private let pollInterval: Duration = .seconds(3)

    init(button: NSStatusBarButton) {
        icon = KeeperStatusIcon(button: button)
    }

    /// The menu line matching the icon.
    var stateDescription: String { MenuBarState.description(icon.state) }

    /// The keeper's currently-shown pose — what the eye is saying right now. The
    /// Ledger's recording indicator reads this, so it reflects the same resolved
    /// state as the menu bar, never a hardcoded dot.
    var pose: RavenPose { icon.state }

    func start(helper: HelperManager, panel: PanelViewModel) {
        helper.$status
            .sink { [weak self] status in
                MainActor.assumeIsolated {
                    self?.helperStatus = status
                    self?.update()
                }
            }
            .store(in: &subscriptions)
        // ⇧⌘P in the panel shows at once, without waiting for the next poll.
        panel.$daemonStatus
            .sink { [weak self] status in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    switch status {
                    case .paused: self.isPaused = true; self.misses = 0
                    case .connected: self.isPaused = false; self.misses = 0
                    case .noAccess: self.isPaused = false; self.accessDenied = true; self.misses = 0
                    case .unavailable, .unknown: break
                    }
                    self.update()
                }
            }
            .store(in: &subscriptions)
        pollTask = Task { [weak self, pollInterval] in
            while !Task.isCancelled {
                await self?.poll()
                try? await Task.sleep(for: pollInterval)
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        subscriptions.removeAll()
    }

    private func poll() async {
        do {
            let status = try await client.status()
            isPaused = status.isPaused
            accessDenied = status.clipboardAccess == .denied
            misses = 0
        } catch {
            // While the app is (re)starting the helper, silence is expected.
            misses = helperStatus == .starting ? 0 : misses + 1
        }
        update()
    }

    private func update() {
        icon.set(MenuBarState.resolve(
            helperFailed: helperStatus == .failed, consecutiveMisses: misses, isPaused: isPaused, accessDenied: accessDenied))
    }
}
