import AppKit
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
        items = texts.enumerated().map { index, text in Self.item(Int64(index + 1), text) }
        self.failing = failing
    }

    private func check() throws { if failing { throw Down() } }
    private func act() throws { try check(); if actionsFail { throw Down() } }

    func items(query: String, pinnedOnly: Bool, limit: Int) throws -> ItemPage {
        try check()
        let hits = items.filter { (!pinnedOnly || $0.isPinned)
            && (query.isEmpty || $0.preview?.localizedCaseInsensitiveContains(query) == true) }
        return ItemPage(items: Array(hits.prefix(limit)), total: hits.count, hasMore: hits.count > limit)
    }
    /// A new copy arrives at the top while the panel is open.
    func prepend(id: Int64, _ text: String) {
        items.insert(Self.item(id, text), at: 0)
    }
    private static func item(_ id: Int64, _ text: String, pinned: Bool = false) -> ItemSummary {
        let now = Date()
        return ItemSummary(id: id, kind: .text, preview: text, byteSize: Int64(text.utf8.count),
                           firstCapturedAt: now, lastCapturedAt: now, captureCount: 1,
                           isPinned: pinned, isProtected: false, sourceBundleID: nil, sourceAppName: nil)
    }
    func copy(id: Int64) throws { try act(); copied.append(id) }
    func delete(id: Int64) throws { try act(); items.removeAll { $0.id == id } }
    func setPinned(id: Int64, _ pinned: Bool) throws {
        try act()
        items = items.map { $0.id == id ? Self.item(id, $0.preview ?? "", pinned: pinned) : $0 }
    }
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
        await settle { model.totalCount == 1 }
        #expect(model.totalCount == 1, "the footer count follows")
    }

    @Test func olderItemsLoadWhenTheSelectionNearsTheEnd() async {
        let model = PanelViewModel(backend: FakeBackend(texts: (1...120).map { "item \($0)" }))
        model.onPanelOpen()
        await settle { model.entries.count == PanelViewModel.pageSize }
        for _ in 0..<45 { model.moveSelectionDown() }
        await settle { model.entries.count == 100 }
        #expect(model.entries.count == 100)
        #expect(model.selectedEntry?.preview == "item 46")
        model.loadMoreIfNeeded(at: 99)
        await settle { model.entries.count == 120 }
        #expect(model.entries.count == 120)
        model.loadMoreIfNeeded(at: 119)
        #expect(model.entries.count == 120, "nothing more to load")
    }

    @Test func theSelectionFollowsItsItemWhenANewCopyArrives() async {
        let backend = FakeBackend(texts: ["alpha", "beta", "gamma"])
        let model = PanelViewModel(backend: backend)
        model.onPanelOpen()
        await settle { model.entries.count == 3 }
        model.selectedIndex = 1
        await backend.prepend(id: 99, "just copied")
        model.togglePinSelected() // reloads the list
        await settle { model.entries.count == 4 }
        #expect(model.selectedEntry?.preview == "beta", "Return must not copy a different item")
    }

    @Test func pinnedOnlyFiltersAndResetsWhenThePanelReopens() async {
        let model = PanelViewModel(backend: FakeBackend(texts: ["alpha", "beta", "gamma"]))
        model.onPanelOpen()
        await settle { model.entries.count == 3 }
        model.selectedIndex = 2
        model.togglePinSelected()
        await settle { model.selectedEntry?.isPinned == true }
        model.togglePinnedOnly()
        await settle { model.entries.count == 1 }
        #expect(model.entries.map(\.preview) == ["gamma"])
        #expect(model.matchCount == 1)
        #expect(model.totalCount == 3)
        model.onPanelOpen()
        await settle { model.entries.count == 3 }
        #expect(!model.pinnedOnly)
        #expect(model.entries.count == 3)
    }
}

@Suite("Panel shortcuts")
@MainActor
struct PanelShortcutTests {
    @Test func lettersFollowTheLayoutNotTheKeyPosition() {
        // On AZERTY the key at QWERTY's Q position types "a": select all, not close.
        #expect(PanelShortcut(keyCode: 0x0C, characters: "a", modifiers: .command) == .edit(#selector(NSText.selectAll(_:))))
        // No key quits (D45): ⌘Q closes the panel, and ⌥⌘Q is nothing.
        #expect(PanelShortcut(keyCode: 0x0C, characters: "q", modifiers: .command) == .close)
        #expect(PanelShortcut(keyCode: 0x0C, characters: "q", modifiers: [.command, .option]) == nil)
        #expect(!StatusFooterView.shortcutHints.contains("quit"))
        #expect(PanelShortcut(keyCode: 0x23, characters: "p", modifiers: .command) == .togglePin)
        #expect(PanelShortcut(keyCode: 0x23, characters: "P", modifiers: [.command, .shift]) == .togglePause)
        #expect(PanelShortcut(keyCode: 0x23, characters: "p", modifiers: [.command, .option]) == .togglePinnedOnly)
        #expect(PanelShortcut(keyCode: 0x33, characters: "\u{7F}", modifiers: .command) == .deleteEntry)
        #expect(PanelShortcut(keyCode: 0x23, characters: "p", modifiers: []) == nil)
        #expect(PanelShortcut(keyCode: 0x09, characters: "v", modifiers: .command) == .edit(#selector(NSText.paste(_:))))
    }

    @Test func selectAllReachesTheSearchTextWithoutAnEditMenu() throws {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 40), styleMask: [.titled],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let field = MuninnSearchField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        field.stringValue = "raven"
        window.contentView?.addSubview(field)
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor())
        editor.selectedRange = NSRange(location: 5, length: 0)
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0, windowNumber: 0, context: nil,
            characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0))
        #expect(field.performKeyEquivalent(with: event))
        #expect(editor.selectedRange == NSRange(location: 0, length: 5))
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

    @Test func deniedClipboardAccessShowsUnlessPaused() {
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 0, isPaused: false, accessDenied: true) == .noAccess)
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 0, isPaused: true, accessDenied: true) == .paused)
    }

    @Test func oneMissedPollIsNotYetAttention() {
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: 1, isPaused: false) == .recording)
        #expect(MenuBarState.resolve(helperFailed: false, consecutiveMisses: MenuBarState.missesBeforeAttention, isPaused: true) == .attention)
    }
}

@Suite("Menu bar icon")
@MainActor
struct KeeperStatusIconTests {
    /// Alpha at a pixel, counted from the top left.
    private func alpha(_ rep: NSBitmapImageRep, _ x: Int, _ y: Int) -> CGFloat {
        rep.colorAt(x: x, y: y)?.alphaComponent ?? -1
    }

    @Test func isATemplateWithPixelsForBothDisplayScales() {
        for state in RavenPose.allCases {
            let image = KeeperStatusIcon.image(state)
            #expect(image.isTemplate) // else macOS leaves it bright on an inactive display
            #expect(image.size == NSSize(width: 18, height: 18))
            #expect(image.representations.map(\.pixelsWide) == [18, 36])
        }
    }

    @Test func theEyeIsOpenOnlyWhileRecording() throws {
        // Just above the slit, where only an open eye leaves a hole.
        for state in RavenPose.allCases {
            let reps = try KeeperStatusIcon.image(state).representations.map { try #require($0 as? NSBitmapImageRep) }
            let open = state == .recording
            #expect((alpha(reps[0], 12, 5) < 0.1) == open)
            #expect((alpha(reps[1], 26, 8) < 0.1) == open)
            // The middle of the eye is a hole either way.
            #expect(alpha(reps[0], 12, 6) < 0.1)
            #expect(alpha(reps[1], 26, 10) < 0.3)
        }
    }

    @Test func thePixelGridIsSquare() {
        for open in [true, false] {
            let grid = KeeperMark.grid(eyeOpen: open)
            #expect(grid.count == KeeperMark.points)
            #expect(grid.allSatisfy { $0.count == KeeperMark.points })
        }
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
