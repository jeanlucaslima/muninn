import Foundation
import MuninnCore
import MuninnStore
import MuninnLedger

/// Reads an **explicitly chosen** store file read-only: a throwaway `.backup`
/// copy (`scripts/ledger.sh`) or a path in `MUNINN_LEDGER_DB`. For the debug
/// `muninn-ledger` only; Muninn.app asks the helper and never links this.
/// It refuses either of Muninn's live data directories (AGENTS.md rule 1).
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

    public init(path: String) throws {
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
    }

    public func page(before: TimelineCursor?, limit: Int) async throws -> LedgerPage {
        LedgerPage(try await StoreReader(path: path).read { try ItemQueries.timeline($0, before: before, limit: limit) })
    }

    public func fullText(itemID: Int64) async throws -> String? {
        guard let detail = try await StoreReader(path: path).read({ try ItemQueries.detail($0, id: itemID) }),
              !detail.summary.isProtected else {
            throw LedgerSourceError.itemGone
        }
        return detail.text
    }
}
