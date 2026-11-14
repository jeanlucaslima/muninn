import Foundation

/// When to relaunch a helper that exited without being asked to.
///
/// The app always restarts the helper (gate U, §7): the delay doubles after
/// each quick exit, up to `maxDelay`, so a helper that can't start doesn't
/// spin. A run that lasted `stableAfter` resets the backoff.
struct HelperRestartPolicy: Sendable {
    let baseDelay: Duration
    let maxDelay: Duration
    let stableAfter: Duration
    private(set) var consecutiveFailures = 0

    init(
        baseDelay: Duration = .milliseconds(500),
        maxDelay: Duration = .seconds(30),
        stableAfter: Duration = .seconds(60)
    ) {
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
        self.stableAfter = stableAfter
    }

    /// The delay before relaunching a helper that ran for `runDuration`.
    mutating func delayAfterExit(runDuration: Duration) -> Duration {
        if runDuration >= stableAfter {
            consecutiveFailures = 0
        }
        var delay = baseDelay
        for _ in 0..<consecutiveFailures {
            delay *= 2
            if delay >= maxDelay { break }
        }
        consecutiveFailures += 1
        return min(delay, maxDelay)
    }
}
