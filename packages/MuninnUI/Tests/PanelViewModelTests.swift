import Foundation
import Testing
import MuninnCore
@testable import MuninnUI

/// A backend with fixed items; `failing` makes every call throw, like an unreachable helper.
private actor FakeBackend: PanelBackend {
    struct Down: Error {}
    var items: [ItemSummary]
    var paused = false
    let failing: Bool
    /// Reads work; copy, delete, pin and pause fail.
    let actionsFail: Bool
    private(set) var copied: [Int64] = []

    init(texts: [String], failing: Bool = false, actionsFail: Bool = false) {
        self.actionsFail = actionsFail
        let now = Date()
        items = texts.enumerated().map { index, text in
            ItemSummary(id: Int64(index + 1), kind: .text, preview: text, byteSize: Int64(text.utf8.count),
                        firstCapturedAt: now, lastCapturedAt: now, captureCount: 1,
                        isPinned: false, isProtected: false, sourceBundleID: nil, sourceAppName: nil)
        }
        self.failing = failing
    }

    private func check() throws { if failing { throw Down() } }
    private func act() throws { try check(); if actionsFail { throw Down() } }

    func list(limit: Int) throws -> ItemPage {
        try check()
        return ItemPage(items: Array(items.prefix(limit)), total: items.count, hasMore: items.count > limit)
    }
    func search(query: String, limit: Int) throws -> ItemPage {
        try check()
        let hits = items.filter { $0.preview?.localizedCaseInsensitiveContains(query) == true }
        return ItemPage(items: hits, total: hits.count, hasMore: false)
    }
    func copy(id: Int64) throws { try act(); copied.append(id) }
    func delete(id: Int64) throws { try act(); items.removeAll { $0.id == id } }
    func setPinned(id: Int64, _ pinned: Bool) throws { try act() }
    func setPaused(_ paused: Bool) throws -> Bool { try act(); self.paused = paused; return paused }
    func status() throws -> StatusInfo {
        try check()
        return StatusInfo(protocolVersion: 1, itemCount: items.count, isPaused: paused, uptimeSeconds: 1,
                          dataDirectory: "/synthetic", isDevBuild: true, counters: CaptureCounters())
    }
}

@MainActor
private func settle(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

@Suite("Panel view model")
@MainActor
struct PanelViewModelTests {
    @Test func opensWithHistoryFromTheBackend() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha", "beta", "gamma"]))
        model.onPanelOpen()
        await settle { model.entries.count == 3 && model.daemonStatus == .connected }
        #expect(model.entries.map(\.preview) == ["alpha", "beta", "gamma"])
        #expect(model.totalCount == 3)
        #expect(model.daemonStatus == .connected)
    }

    @Test func searchNarrowsTheList() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["raven beta", "stripe key", "raven alpha"]))
        model.onPanelOpen()
        await settle { model.entries.count == 3 }
        model.onSearchTextChanged("raven")
        await settle { model.entries.count == 2 }
        #expect(model.entries.map(\.preview) == ["raven beta", "raven alpha"])
        #expect(model.totalCount == 3)
        #expect(model.matchCount == 2, "the footer counts matches while searching")
    }

    @Test func anUnreachableHelperShowsAsUnavailable() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha"], failing: true))
        model.onPanelOpen()
        await settle { model.daemonStatus == .unavailable }
        #expect(model.daemonStatus == .unavailable)
        #expect(model.entries.isEmpty)
    }

    @Test func pauseGoesThroughTheBackend() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha"]))
        model.onPanelOpen()
        await settle { model.daemonStatus == .connected }
        model.togglePause()
        await settle { model.daemonStatus == .paused }
        #expect(model.daemonStatus == .paused)
    }

    @Test func deleteRemovesTheSelectedEntry() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha", "beta"]))
        model.onPanelOpen()
        await settle { model.entries.count == 2 }
        model.selectedIndex = 1
        model.deleteSelected()
        #expect(model.entries.map(\.preview) == ["alpha"])
        #expect(model.selectedIndex == 0)
    }
}

@Suite("Panel actions that fail")
@MainActor
struct PanelActionFailureTests {
    @Test func aFailedCopyKeepsThePanelOpenAndSaysSo() async {
        var closed = false
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha"], actionsFail: true))
        model.requestClose = { closed = true }
        model.onPanelOpen()
        await settle { model.entries.count == 1 }
        model.copySelectedAndClose()
        await settle { model.actionError != nil }
        #expect(!closed)
        #expect(model.actionError == "Couldn't copy that item. Try again.")
    }

    @Test func aWorkingCopyClosesThePanel() async {
        var closed = false
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha"]))
        model.requestClose = { closed = true }
        model.onPanelOpen()
        await settle { model.entries.count == 1 }
        model.copySelectedAndClose()
        await settle { closed }
        #expect(closed)
        #expect(model.actionError == nil)
    }

    @Test func aFailedDeletePutsTheRowBack() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha", "beta", "gamma"], actionsFail: true))
        model.onPanelOpen()
        await settle { model.entries.count == 3 }
        model.selectedIndex = 1
        model.deleteSelected()
        await settle { model.actionError != nil }
        #expect(model.entries.map(\.preview) == ["alpha", "beta", "gamma"])
        #expect(model.selectedIndex == 1)
        #expect(model.actionError == "Couldn't delete that item.")
    }

    @Test func aFailedPauseLeavesTheStateAndSaysSo() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha"], actionsFail: true))
        model.onPanelOpen()
        await settle { model.daemonStatus == .connected }
        model.togglePause()
        await settle { model.actionError != nil }
        #expect(model.daemonStatus == .connected)
        #expect(model.actionError == "Couldn't pause recording.")
    }
}

@Suite("Menu bar state")
struct MenuBarStateTests {
    @Test func recordingPausedAndAttention() {
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 0, isPaused: false) == .recording)
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 0, isPaused: true) == .paused)
        #expect(MenuBarState.resolve(helperFailed: true, consecutiveMisses: 0, isPaused: false) == .attention)
    }

    @Test func oneMissedPollIsNotYetAttention() {
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 1, isPaused: false) == .recording)
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: MenuBarState.missesBeforeAttention, isPaused: true) == .attention)
    }
}

@Suite("Setup view model")
@MainActor
struct SetupViewModelTests {
    @Test func aFailedOptionKeepsSetupOpenAndUntickedIt() {
        var completed = false
        let model = SetupViewModel(actions: SetupActions(
            enableLaunchAtLogin: { true },
            installCLI: { .failed("Could not install CLI to any location.") },
            markComplete: {}, retryHelper: {}, quit: {}))
        model.helperStatus = .running
        model.helperLaunched = true
        model.onComplete = { completed = true }
        model.installCLI = true
        model.done()
        #expect(!completed)
        #expect(model.cliError == "Could not install CLI to any location.")
        #expect(!model.installCLI)
        model.done()
        #expect(completed)
    }

    @Test func doneIsDisabledWhileTheHelperStarts() {
        let model = SetupViewModel(actions: SetupActions(
            enableLaunchAtLogin: { true }, installCLI: { .installed("/x") }, markComplete: {}, retryHelper: {}, quit: {}))
        #expect(!model.canDismiss)
        model.helperStatus = .running
        #expect(model.canDismiss)
    }
}
