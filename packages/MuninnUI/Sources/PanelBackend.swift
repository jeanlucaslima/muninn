import MuninnCore

/// What the panel needs from the helper. The app's `DaemonClient` talks to
/// `muninnd`; the design gallery (`apps/muninn-gallery`, debug only)
/// supplies synthetic data, so it never starts the helper or reads history.
public protocol PanelBackend: Sendable {
    /// An empty query lists by most recent capture.
    func items(query: String, pinnedOnly: Bool, limit: Int) async throws -> ItemPage
    func copy(id: Int64) async throws
    func delete(id: Int64) async throws
    func setPinned(id: Int64, _ pinned: Bool) async throws
    func setPaused(_ paused: Bool) async throws -> Bool
    func status() async throws -> StatusInfo
}
