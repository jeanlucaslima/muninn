import MuninnCore
import MuninnIPC

/// The Ledger's connection to the helper. Requests are short local-socket round
/// trips; the actor keeps them off the main actor.
actor LedgerClient {
    private let ipc: IPCClient

    init(socketPath: String = MuninnPaths.socketPath) {
        ipc = IPCClient(socketPath: socketPath, timeout: .seconds(5))
    }

    func timeline(before: TimelineCursor?, limit: Int) throws -> TimelinePage {
        try call(.timeline, TimelineRequest(before: before, limit: limit), as: TimelinePage.self)
    }

    func detail(id: Int64) throws -> ItemDetail {
        try call(.get, ItemIDParams(id: id), as: ItemDetail.self)
    }

    func status() throws -> StatusInfo {
        try call(.status, NoParams(), as: StatusInfo.self)
    }

    private func call<P: Codable & Sendable, T: Codable & Sendable>(_ method: IPCMethod, _ params: P, as type: T.Type) throws -> T {
        try Task.checkCancellation()
        return try ipc.call(method, params, as: T.self).get()
    }
}
