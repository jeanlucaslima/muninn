import AppKit
import MuninnCore

/// The Muninn.app this Ledger is inside: the raven, the panel and the helper.
/// The Ledger can start it and ask it to stop, and otherwise leaves it alone.
@MainActor
struct Keeper {
    let bundle: URL

    init?(ledger: URL = Bundle.main.bundleURL) {
        guard let bundle = MuninnBundles.keeper(containing: ledger) else { return nil }
        self.bundle = bundle
    }

    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains {
            $0.bundleURL.map(MuninnBundles.path) == MuninnBundles.path(bundle)
        }
    }

    /// Opening the Ledger by itself, from a Dock tile kept there, still means
    /// Muninn should be recording.
    func startIfNeeded() {
        guard !isRunning else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.environment = ProcessInfo.processInfo.environment
        NSWorkspace.shared.openApplication(at: bundle, configuration: configuration)
    }

    func askToQuitCompletely() {
        DistributedNotificationCenter.default().postNotificationName(
            MuninnBundles.quitCompletely, object: MuninnBundles.path(bundle), userInfo: nil, deliverImmediately: true)
    }
}
