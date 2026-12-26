#if DEBUG
import Foundation
import MuninnCore
import MuninnStore
import MuninnLedger

/// The production spine, proven: the same `[LedgerEntry]` the synthetic source
/// returns, read from a real store with the existing read-only queries. One
/// `capture_events` row becomes one `LedgerEntry`; the item supplies kind,
/// text, pins and `seen ×N`. The episode math and the views never change.
///
/// **Off by default and guarded.** It opens a database only when
/// `MUNINN_LEDGER_DB` points at one, always read-only, and it *refuses* either
/// of Muninn's live data directories — `Muninn` and `Muninn-Dev` — so the only
/// way in is a throwaway copy (AGENTS.md rule 1). `scripts/ledger.sh` makes one.
struct StoreLedgerSource: LedgerSource {
    enum Refusal: Error, CustomStringConvertible {
        case liveData(String)
        var description: String {
            switch self {
            case .liveData(let p):
                "refusing to open \(p): it is one of Muninn's live data directories. Use a copy — run scripts/ledger.sh (AGENTS.md rule 1)."
            }
        }
    }

    let path: String
    let limit: Int

    init(path: String, limit: Int = 400) throws {
        let given = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        // Both live directories, computed independently of this build's own
        // DEBUG/release data-directory choice, so the guard holds either way.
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

    func load() async throws -> [LedgerEntry] {
        let reader = try StoreReader(path: path)
        let limit = self.limit
        return try await reader.read { db -> [LedgerEntry] in
            let ids = try db.query(
                "SELECT id FROM content_items ORDER BY last_captured_at DESC LIMIT ?",
                [.int(Int64(limit))]) { $0.int(0) }

            var out: [LedgerEntry] = []
            for id in ids {
                guard let detail = try ItemQueries.detail(db, id: id),
                      let events = try ItemQueries.history(db, id: id) else { continue }
                let s = detail.summary
                let url = detail.representations.first(where: { $0.url != nil })?.url
                let fileName = s.kind == .file ? s.preview : nil
                for event in events {
                    out.append(LedgerEntry(
                        id: event.id,
                        itemID: id,
                        capturedAt: event.capturedAt,
                        app: event.source.name,
                        kind: s.kind,
                        text: detail.text,
                        url: url,
                        fileName: fileName,
                        byteSize: s.byteSize,
                        isPinned: s.isPinned,
                        seenCount: s.captureCount))
                }
            }
            return out
        }
    }
}
#endif
