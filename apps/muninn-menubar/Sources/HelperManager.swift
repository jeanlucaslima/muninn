import Foundation
import MuninnCore
import MuninnIPC

enum HelperStatus: Sendable {
    case starting
    case running
    case failed
}

/// Runs `muninnd` as a child process and keeps it running (gate U, D40):
/// any exit the app didn't ask for is followed by a relaunch, with backoff
/// (`HelperRestartPolicy`). If another helper already answers on the socket,
/// the app uses it instead of starting a second one, and checks again later.
@MainActor
final class HelperManager: ObservableObject {
    @Published private(set) var status: HelperStatus = .starting
    @Published private(set) var helperLaunched = false

    private var process: Process?
    private var launchedAt: ContinuousClock.Instant?
    private var policy = HelperRestartPolicy()
    private var stopping = false
    private var restartTask: Task<Void, Never>?

    /// How often to look again when another helper owns the socket.
    private let foreignHelperRecheck: Duration = .seconds(10)

    func start() {
        stopping = false
        if helperAnswers() {
            // Left over from an earlier app run; use it, and take over if it goes.
            status = .running
            scheduleRestart(after: foreignHelperRecheck)
            return
        }
        launch()
    }

    func stop() {
        stopping = true
        restartTask?.cancel()
        guard let process = process, process.isRunning else { return }
        process.terminate()
    }

    func waitForReady() async {
        let maxAttempts = 100 // 10 seconds at 100ms intervals
        for _ in 0..<maxAttempts {
            try? await Task.sleep(for: .milliseconds(100))
            if helperAnswers() {
                status = .running
                return
            }
        }
        // Still not answering: the termination handler (if it exited) or the
        // next check retries; the UI shows the failure meanwhile.
        status = .failed
    }

    // MARK: - Private

    /// A refused connection fails immediately, so this doesn't stall the main actor.
    private func helperAnswers() -> Bool {
        let client = IPCClient(socketPath: MuninnPaths.socketPath)
        return (try? client.call(.hello, NoParams(), as: HelloInfo.self).get()) != nil
    }

    private func launch() {
        guard let path = MuninnPaths.helperExecutablePath else {
            print("muninn: helper binary not found")
            status = .failed
            return
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice

        proc.terminationHandler = { [weak self] terminated in
            let pid = terminated.processIdentifier
            let code = terminated.terminationStatus
            Task { @MainActor in
                self?.handleTermination(pid: pid, status: code)
            }
        }

        do {
            try proc.run()
            process = proc
            launchedAt = .now
            helperLaunched = true
            status = .starting
            print("muninn: helper started (pid \(proc.processIdentifier))")
            Task { await waitForReady() }
        } catch {
            print("muninn: failed to launch helper: \(error)")
            status = .failed
            scheduleRestart(after: policy.delayAfterExit(runDuration: .zero))
        }
    }

    private func handleTermination(pid: Int32, status code: Int32) {
        // Ignore a stale handler from a process we've already replaced.
        guard process?.processIdentifier == pid else { return }
        process = nil
        print("muninn: helper exited (status \(code))")
        guard !stopping else { return }

        status = .starting
        let ran = launchedAt.map { ContinuousClock.now - $0 } ?? .zero
        let delay = policy.delayAfterExit(runDuration: ran)
        print("muninn: restarting helper in \(delay)")
        scheduleRestart(after: delay)
    }

    private func scheduleRestart(after delay: Duration) {
        restartTask?.cancel()
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.restartIfNeeded()
        }
    }

    private func restartIfNeeded() {
        guard !stopping else { return }
        if let process, process.isRunning { return }
        if helperAnswers() {
            status = .running
            scheduleRestart(after: foreignHelperRecheck)
            return
        }
        launch()
    }
}
