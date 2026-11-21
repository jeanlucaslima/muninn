import AppKit
import MuninnCore

/// What the panel knows about the helper.
public enum DaemonStatus: Sendable {
    case connected
    case paused
    case unavailable
    case unknown
}

@MainActor
public final class PanelViewModel: ObservableObject {
    @Published public var searchText: String = ""
    @Published public var entries: [ItemSummary] = []
    @Published public var selectedIndex: Int = 0
    @Published public var daemonStatus: DaemonStatus = .unknown
    @Published public var totalCount: Int = 0
    /// Matches for the current search; nil when not searching.
    @Published public var matchCount: Int?
    /// The last action that failed, shown in the footer until the next action.
    @Published public var actionError: String?

    public var requestClose: (() -> Void)?

    private let daemon: any PanelBackend
    /// The in-flight load; a newer keystroke cancels it (§4.7 cancellation).
    private var loadTask: Task<Void, Never>?
    private var actionTask: Task<Void, Never>?

    /// The app passes its helper connection; the design gallery passes synthetic data.
    public init(backend: any PanelBackend) {
        self.daemon = backend
    }

    public func onPanelOpen() {
        actionError = nil
        matchCount = nil
        searchText = ""
        selectedIndex = 0
        entries = []
        reload(debounce: false)
        actionTask = Task { await fetchStatus() }
    }

    public func onSearchTextChanged(_ newValue: String) {
        searchText = newValue
        reload(debounce: !newValue.isEmpty)
    }

    /// Copies the selected entry and closes the panel only if the copy worked;
    /// on failure the panel stays open and says so.
    public func copySelectedAndClose() {
        guard let entry = selectedEntry else { return }
        actionError = nil
        actionTask = Task {
            do {
                try await daemon.copy(id: entry.id)
                requestClose?()
            } catch {
                actionError = "Couldn't copy that item. Try again."
            }
        }
    }

    public func deleteSelected() {
        guard let entry = selectedEntry else { return }
        let index = selectedIndex
        actionError = nil
        entries.remove(at: index)
        selectedIndex = min(selectedIndex, max(entries.count - 1, 0))
        actionTask = Task {
            do {
                try await daemon.delete(id: entry.id)
            } catch {
                // Put the row back where it was.
                entries.insert(entry, at: min(index, entries.count))
                selectedIndex = min(index, entries.count - 1)
                actionError = "Couldn't delete that item."
            }
        }
    }

    public func togglePinSelected() {
        guard let entry = selectedEntry else { return }
        actionError = nil
        actionTask = Task {
            do {
                try await daemon.setPinned(id: entry.id, !entry.isPinned)
                reload(debounce: false, keepSelection: true)
            } catch {
                actionError = entry.isPinned ? "Couldn't unpin that item." : "Couldn't pin that item."
            }
        }
    }

    public func togglePause() {
        let pause = daemonStatus != .paused
        actionError = nil
        actionTask = Task {
            do {
                let isPaused = try await daemon.setPaused(pause)
                daemonStatus = isPaused ? .paused : .connected
            } catch {
                actionError = pause ? "Couldn't pause recording." : "Couldn't resume recording."
            }
        }
    }

    public func moveSelectionUp() {
        guard !entries.isEmpty else { return }
        selectedIndex = max(selectedIndex - 1, 0)
    }

    public func moveSelectionDown() {
        guard !entries.isEmpty else { return }
        selectedIndex = min(selectedIndex + 1, entries.count - 1)
    }

    public var selectedEntry: ItemSummary? {
        guard selectedIndex >= 0, selectedIndex < entries.count else { return nil }
        return entries[selectedIndex]
    }

    // MARK: - Private

    private func reload(debounce: Bool, keepSelection: Bool = false) {
        loadTask?.cancel()
        let query = searchText
        loadTask = Task {
            if debounce {
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard !Task.isCancelled else { return }
            do {
                let page = query.isEmpty
                    ? try await daemon.list(limit: 50)
                    : try await daemon.search(query: query, limit: 50)
                guard !Task.isCancelled else { return }
                entries = page.items
                if query.isEmpty {
                    totalCount = page.total
                    matchCount = nil
                } else {
                    matchCount = page.total
                }
                selectedIndex = keepSelection ? min(selectedIndex, max(entries.count - 1, 0)) : 0
                if daemonStatus == .unavailable || daemonStatus == .unknown {
                    daemonStatus = .connected
                }
            } catch is CancellationError {
                return
            } catch {
                daemonStatus = .unavailable
                entries = []
            }
        }
    }

    private func fetchStatus() async {
        do {
            let status = try await daemon.status()
            daemonStatus = status.isPaused ? .paused : .connected
            totalCount = status.itemCount
        } catch {
            daemonStatus = .unavailable
        }
    }
}

// MARK: - SearchFieldDelegate

extension PanelViewModel: SearchFieldDelegate {
    nonisolated func searchFieldDidChange(_ text: String) {
        Task { @MainActor in onSearchTextChanged(text) }
    }
    nonisolated func searchFieldMoveUp() {
        Task { @MainActor in moveSelectionUp() }
    }
    nonisolated func searchFieldMoveDown() {
        Task { @MainActor in moveSelectionDown() }
    }
    nonisolated func searchFieldConfirm() {
        Task { @MainActor in copySelectedAndClose() }
    }
    nonisolated func searchFieldCancel() {
        Task { @MainActor in requestClose?() }
    }
    nonisolated func searchFieldDeleteEntry() {
        Task { @MainActor in deleteSelected() }
    }
    nonisolated func searchFieldTogglePin() {
        Task { @MainActor in togglePinSelected() }
    }
    nonisolated func searchFieldTogglePause() {
        Task { @MainActor in togglePause() }
    }
    nonisolated func searchFieldQuit() {
        // Quitting the app stops the helper too (HelperManager.stop()).
        Task { @MainActor in NSApplication.shared.terminate(nil) }
    }
}
