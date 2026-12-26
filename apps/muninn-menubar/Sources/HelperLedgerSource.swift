import MuninnCore
import MuninnIPC
import MuninnLedger

/// The Ledger's history, read through the helper: only `muninnd` opens the
/// database (muninn-v2.md §1.6, invariant 2).
struct HelperLedgerSource: LedgerSource {
    let client: DaemonClient

    func page(before: TimelineCursor?, limit: Int) async throws -> LedgerPage {
        try await translatingErrors { LedgerPage(try await client.timeline(before: before, limit: limit)) }
    }

    func fullText(itemID: Int64) async throws -> String? {
        try await translatingErrors { try await client.detail(id: itemID).text }
    }

    private func translatingErrors<T: Sendable>(_ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch is IPCError {
            throw LedgerSourceError.helperUnavailable
        } catch let failure as IPCFailure {
            throw failure.code == .notFound ? LedgerSourceError.itemGone : .failed(failure.message)
        }
    }
}
