import Testing
@testable import muninn_menubar

@Suite("Helper restart policy")
struct HelperRestartPolicyTests {
    @Test func quickExitsBackOffUpToTheCeiling() {
        var policy = HelperRestartPolicy(baseDelay: .milliseconds(500), maxDelay: .seconds(4), stableAfter: .seconds(60))
        let delays = (0..<6).map { _ in policy.delayAfterExit(runDuration: .seconds(1)) }
        #expect(delays == [.milliseconds(500), .seconds(1), .seconds(2), .seconds(4), .seconds(4), .seconds(4)])
    }

    @Test func aStableRunResetsTheBackoff() {
        var policy = HelperRestartPolicy(baseDelay: .milliseconds(500), maxDelay: .seconds(30), stableAfter: .seconds(60))
        _ = policy.delayAfterExit(runDuration: .seconds(1))
        _ = policy.delayAfterExit(runDuration: .seconds(1))
        #expect(policy.delayAfterExit(runDuration: .seconds(120)) == .milliseconds(500))
        #expect(policy.consecutiveFailures == 1)
    }

    @Test func itNeverGivesUp() {
        var policy = HelperRestartPolicy()
        for _ in 0..<1_000 {
            #expect(policy.delayAfterExit(runDuration: .zero) <= .seconds(30))
        }
    }
}
