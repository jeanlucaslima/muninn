import AppKit
import Testing
import MuninnCore
import MuninnLedger
@testable import muninn_ledger_app

/// A copy on the system clipboard, captured by a real `muninnd`, reaching the
/// Ledger's model over the real socket. Opt-in (scripts/e2e-ledger.sh): it
/// writes the system clipboard. The script points this process at a throwaway home.
@Suite("Ledger end to end", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["MUNINN_LEDGER_E2E"] != nil))
@MainActor
struct LedgerEndToEndTests {
    private func startHelper() throws -> Process {
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["MUNINN_LEDGER_E2E"]))
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        try helper.run()
        return helper
    }

    private func wait(_ what: String, _ condition: () -> Bool) async throws {
        let start = ContinuousClock.now
        while ContinuousClock.now - start < .seconds(15) {
            if condition() {
                print("e2e: \(what) (\((ContinuousClock.now - start).formatted(.units(allowed: [.milliseconds]))))")
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        Issue.record("timed out: \(what)")
        throw CancellationError()
    }

    @Test func aCopyReachesTheLedger() async throws {
        try #require(MuninnPaths.applicationSupportDir.hasPrefix("/tmp/muninn-"))
        print("e2e: data directory \(MuninnPaths.applicationSupportDir)")
        let model = LedgerModel(source: HelperLedgerSource(client: LedgerClient()))
        let following = Task { await model.follow() }
        defer { following.cancel() }
        try await wait("no helper yet: the Ledger waits") { model.loadState == .unavailable }

        var helper = try startHelper()
        defer { helper.terminate() }
        try await wait("helper started: an empty Ledger, with no reload") { model.loadState == .empty }

        let clipboard = NSPasteboard.general
        let text = "muninn ledger e2e " + String(repeating: "long text ", count: 100)
        clipboard.clearContents()
        clipboard.setString(text, forType: .string)
        try await wait("a copied text appeared") { model.loadedCount == 1 }
        let entry = try #require(model.entry(model.selection))
        #expect(entry.text == String(text.prefix(MuninnLimits.previewCharacters)))
        await model.readSelection()
        #expect(model.readerEntry?.text == text)
        print("e2e: timeline has \(entry.text?.count ?? 0) characters, the reader \(model.readerEntry?.text?.count ?? 0)")

        let file = URL(fileURLWithPath: MuninnPaths.applicationSupportDir).appendingPathComponent("my invoice.txt")
        try Data("x".utf8).write(to: file)
        clipboard.clearContents()
        clipboard.writeObjects([file as NSURL])
        try await wait("a copied file appeared") { model.loadedCount == 2 }
        let row = try #require(model.timelineRows.map(\.entry).first { $0.kind == .file })
        #expect(row.preview == "my invoice.txt")
        print("e2e: file row reads \(row.preview)")

        helper.terminate()
        helper.waitUntilExit()
        try await wait("helper stopped: the page stays, marked out of date") { model.staleReason != nil }
        #expect(model.loadedCount == 2)
        helper = try startHelper()
        try await wait("helper back: up to date again") { model.staleReason == nil }
        #expect(model.loadedCount == 2)
    }
}
