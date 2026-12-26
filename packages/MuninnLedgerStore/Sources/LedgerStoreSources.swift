import Foundation
import MuninnCore
import MuninnStore
import MuninnLedger

// The store-backed `LedgerSource`s, kept out of the pure `MuninnLedger` library:
// they open a real store read-only (design §4.2, WAL) and map its rows to the
// library's `LedgerEntry`. Both the in-app window and the standalone/debug
// executable use these, so the read lives in exactly one place — and it is the
// bounded-query read (`ItemQueries.ledgerEvents`), never the old N+1 loop.

/// Maps one flattened store row to a ledger entry. The file name of a file
/// reference comes from the URL's last path component (the store has no separate
/// name column), matching what the panel shows.
func ledgerEntry(from row: LedgerEventRow) -> LedgerEntry {
    let fileName: String? = row.kind == .file
        ? (row.url.flatMap { URL(string: $0)?.lastPathComponent ?? $0 })
        : nil
    return LedgerEntry(
        id: row.eventID,
        itemID: row.itemID,
        capturedAt: row.capturedAt,
        app: row.appName,
        kind: row.kind,
        text: row.text,
        url: row.url,
        fileName: fileName,
        byteSize: row.byteSize,
        isPinned: row.isPinned,
        seenCount: row.seenCount)
}

/// Reads **the running app's own store**, read-only. Gate U permits any user
/// process to read the plaintext store (D40), so the app reads its own history
/// without going through the helper. A missing or empty store yields no entries
/// (the model renders an explicit empty state); a read error is thrown (the
/// model renders an explicit error). It **never** substitutes synthetic data.
public struct AppLedgerSource: LedgerSource {
    public let limit: Int

    public init(limit: Int = 500) {
        self.limit = limit
    }

    public func load() async throws -> [LedgerEntry] {
        let path = MuninnPaths.databasePath
        guard FileManager.default.fileExists(atPath: path) else { return [] }
        let reader = try StoreReader(path: path)
        let limit = self.limit
        let rows = try await reader.read { db in
            try ItemQueries.ledgerEvents(db, limit: limit)
        }
        return rows.map(ledgerEntry(from:))
    }
}

/// Reads an **explicitly chosen** store file read-only — a throwaway `.backup`
/// copy (`scripts/ledger.sh`) or a path in `MUNINN_LEDGER_DB`. It refuses either
/// of Muninn's live data directories (`Muninn`, `Muninn-Dev`), so the only way
/// in is a copy (AGENTS.md rule 1). Like `AppLedgerSource`, it never falls back
/// to synthetic data.
public struct StoreLedgerSource: LedgerSource {
    public enum Refusal: Error, CustomStringConvertible {
        case liveData(String)
        public var description: String {
            switch self {
            case .liveData(let p):
                "refusing to open \(p): it is one of Muninn's live data directories. "
                + "Use a copy — run scripts/ledger.sh (AGENTS.md rule 1)."
            }
        }
    }

    public let path: String
    public let limit: Int

    public init(path: String, limit: Int = 400) throws {
        let given = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let support = "\(home)/Library/Application Support"
        let liveDirs = ["\(support)/Muninn", "\(support)/Muninn-Dev"].map {
            URL(fileURLWithPath: $0).resolvingSymlinksInPath().path
        }
        for dir in liveDirs where given == dir || given.hasPrefix(dir + "/") {
            throw Refusal.liveData(given)
        }
        self.path = path
        self.limit = limit
    }

    public func load() async throws -> [LedgerEntry] {
        let reader = try StoreReader(path: path)
        let limit = self.limit
        let rows = try await reader.read { db in
            try ItemQueries.ledgerEvents(db, limit: limit)
        }
        return rows.map(ledgerEntry(from:))
    }
}
