import Foundation
import MuninnCore
import MuninnIPC
import MuninnUI

/// The panel's and the Ledger's connection to the helper. Requests are short local-socket
/// round trips; the actor keeps them off the main actor.
actor DaemonClient: PanelBackend {
    private let ipc: IPCClient

    init(socketPath: String = MuninnPaths.socketPath) {
        ipc = IPCClient(socketPath: socketPath, timeout: .seconds(5))
    }

    func items(query: String, pinnedOnly: Bool, limit: Int) throws -> ItemPage {
        try call(.search, SearchRequest(query: query, pinned: pinnedOnly ? true : nil, limit: limit), as: ItemPage.self)
    }

    func copy(id: Int64) throws {
        _ = try call(.copy, ItemIDParams(id: id), as: ItemRef.self)
    }

    func delete(id: Int64) throws {
        _ = try call(.delete, ItemIDParams(id: id), as: ItemRef.self)
    }

    func setPinned(id: Int64, _ pinned: Bool) throws {
        _ = try call(pinned ? .pin : .unpin, ItemIDParams(id: id), as: ItemRef.self)
    }

    func setPaused(_ paused: Bool) throws -> Bool {
        try call(paused ? .pause : .resume, NoParams(), as: PausedState.self).isPaused
    }

    func status() throws -> StatusInfo {
        try call(.status, NoParams(), as: StatusInfo.self)
    }

    func timeline(before: TimelineCursor?, limit: Int) throws -> TimelinePage {
        try call(.timeline, TimelineRequest(before: before, limit: limit), as: TimelinePage.self)
    }

    func detail(id: Int64) throws -> ItemDetail {
        try call(.get, ItemIDParams(id: id), as: ItemDetail.self)
    }

    private func call<P: Codable & Sendable, T: Codable & Sendable>(_ method: IPCMethod, _ params: P, as type: T.Type) throws -> T {
        try Task.checkCancellation()
        return try ipc.call(method, params, as: T.self).get()
    }
}
