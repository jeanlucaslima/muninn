import AppKit
import MuninnCore

/// Opens and ends the Keeper's Ledger, which is an app of its own inside
/// Muninn.app (D43). The keeper doesn't depend on it: if it quits or crashes,
/// nothing here changes.
@MainActor
final class LedgerLauncher {
    private let bundle = MuninnBundles.ledger(in: Bundle.main.bundleURL)
    /// Without a bundle (`swift run`), the executable next to this one.
    private var process: Process?

    private var running: NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first {
            $0.bundleURL.map(MuninnBundles.path) == MuninnBundles.path(bundle)
        }
    }

    func open() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return openWithoutBundle() }
        let configuration = NSWorkspace.OpenConfiguration()
        // Without this, macOS could bring forward another copy's Ledger.
        configuration.createsNewApplicationInstance = running == nil
        // Not inherited otherwise; a test's temporary home must reach the Ledger.
        configuration.environment = ProcessInfo.processInfo.environment
        NSWorkspace.shared.openApplication(at: bundle, configuration: configuration) { _, error in
            if let error { print("muninn: couldn't open the Ledger: \(error)") }
        }
    }

    func quit() {
        running?.terminate()
        process?.terminate()
    }

    private func openWithoutBundle() {
        if let process, process.isRunning {
            NSRunningApplication(processIdentifier: process.processIdentifier)?.activate()
            return
        }
        guard let path = MuninnPaths.ledgerExecutablePath else {
            print("muninn: Ledger binary not found; run swift build first")
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        do { try process.run(); self.process = process } catch { print("muninn: couldn't open the Ledger: \(error)") }
    }
}
