import Foundation
import MuninnCore
import MuninnUI

/// How the fake helper behaves in a scenario.
enum HelperMode: Sendable {
    /// Answers normally.
    case up
    /// Refuses every call, like a helper that isn't running.
    case down
    /// Never answers, like a helper that's still starting.
    case starting
}

struct SyntheticConfig: Sendable {
    var items: [ItemSummary]
    var paused = false
    var helper: HelperMode = .up
    /// Copy, pin, delete and pause fail, as when the helper rejects a request.
    var actionsFail = false
}

/// The panel's backend for the gallery: an in-memory list. It never starts
/// `muninnd`, never opens the history database, and `copy` doesn't touch the
/// pasteboard.
actor SyntheticBackend: PanelBackend {
    struct Unavailable: Error {}
    struct Rejected: Error {}

    private var config: SyntheticConfig

    init(_ config: SyntheticConfig) {
        self.config = config
    }

    private func answer() async throws {
        switch config.helper {
        case .up: return
        case .down: throw Unavailable()
        case .starting:
            // Cancelled when the panel issues a newer request.
            try await Task.sleep(for: .seconds(3600))
            throw Unavailable()
        }
    }

    private func act() async throws {
        try await answer()
        if config.actionsFail { throw Rejected() }
    }

    func list(limit: Int) async throws -> ItemPage {
        try await answer()
        let items = config.items
        return ItemPage(items: Array(items.prefix(limit)), total: items.count, hasMore: items.count > limit)
    }

    func search(query: String, limit: Int) async throws -> ItemPage {
        try await answer()
        let hits = config.items.filter {
            ($0.preview ?? "").localizedCaseInsensitiveContains(query)
                || ($0.sourceAppName ?? "").localizedCaseInsensitiveContains(query)
        }
        return ItemPage(items: Array(hits.prefix(limit)), total: hits.count, hasMore: hits.count > limit)
    }

    func copy(id: Int64) async throws {
        try await act()
    }

    func delete(id: Int64) async throws {
        try await act()
        config.items.removeAll { $0.id == id }
    }

    func setPinned(id: Int64, _ pinned: Bool) async throws {
        try await act()
        config.items = config.items.map { item in
            guard item.id == id else { return item }
            return ItemSummary(
                id: item.id, kind: item.kind, preview: item.preview, byteSize: item.byteSize,
                firstCapturedAt: item.firstCapturedAt, lastCapturedAt: item.lastCapturedAt,
                captureCount: item.captureCount, isPinned: pinned, isProtected: item.isProtected,
                sourceBundleID: item.sourceBundleID, sourceAppName: item.sourceAppName)
        }
    }

    func setPaused(_ paused: Bool) async throws -> Bool {
        try await act()
        config.paused = paused
        return paused
    }

    func status() async throws -> StatusInfo {
        try await answer()
        return StatusInfo(
            protocolVersion: 1, itemCount: config.items.count, isPaused: config.paused,
            uptimeSeconds: 3600, dataDirectory: "(synthetic)", isDevBuild: true,
            counters: CaptureCounters())
    }
}
