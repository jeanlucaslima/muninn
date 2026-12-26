import Foundation
import Testing
import MuninnCore
@testable import MuninnLedger

// What keeps an open Ledger current: following the log, and re-reading it all.

@MainActor
@Suite struct LedgerRefreshTests {
    private func later(_ log: [LedgerEntry], _ n: Int, itemID: Int64? = nil, seen: Int = 1, pinned: Bool = false) -> LedgerEntry {
        LedgerEntry(id: Int64(10_000 + n), itemID: itemID ?? Int64(10_000 + n),
                    capturedAt: log.last!.capturedAt.addingTimeInterval(Double(n)), app: "New", kind: .text,
                    text: "new \(n)", isPinned: pinned, seenCount: seen)
    }

    private func wait(_ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(10)) }
        #expect(condition())
    }

    @Test func aNewCaptureAppearsByItself() async throws {
        let log = minuteLog(3)
        let source = FakeSource(log)
        let model = LedgerModel(source: source)
        let following = Task { await model.follow(every: .milliseconds(10)) }
        defer { following.cancel() }
        try await wait { model.loadedCount == 3 }
        let selected = model.selection
        await source.add([later(log, 1)])
        try await wait { model.loadedCount == 4 }
        #expect(model.selection == selected)
        #expect(model.reveal == nil)          // a refresh never scrolls
    }

    @Test func aWindowOpenedBeforeTheHelperIsReadyFillsIn() async throws {
        let source = FakeSource(minuteLog(3), error: .helperUnavailable)
        let model = LedgerModel(source: source)
        let following = Task { await model.follow(every: .milliseconds(10)) }
        defer { following.cancel() }
        try await wait { model.loadState == .unavailable }
        await source.fail(nil)
        try await wait { model.loadState == .loaded }
        #expect(model.selection != nil)
    }

    @Test func aLostHelperKeepsThePageAndSaysItMayBeOld() async {
        let source = FakeSource(minuteLog(3))
        let model = LedgerModel(source: source)
        await model.load()
        await source.fail(.helperUnavailable)
        await model.load()
        #expect(model.loadState == .loaded)
        #expect(model.loadedCount == 3)
        #expect(model.staleReason != nil)
        await source.fail(nil)
        await model.load()
        #expect(model.staleReason == nil)
    }

    /// More captures than one step asks for must not leave a hole.
    @Test func aBurstBiggerThanAStepLeavesNoHole() async throws {
        let log = minuteLog(300)
        let source = FakeSource(log)
        let model = LedgerModel(source: source)
        await model.load()
        await source.add((1...180).map { later(log, $0) })
        let following = Task { await model.follow(every: .seconds(60)) }
        defer { following.cancel() }
        try await wait { model.loadedCount == 380 }   // 200 loaded before, 180 new
        #expect(model.hasOlder)
        await model.loadOlder()
        #expect(model.loadedCount == 480)
        #expect(Set(model.displayOrder).count == 480)
    }

    @Test func copyingAnOldClipAgainUpdatesItsOldRows() async throws {
        let log = minuteLog(150)
        let source = FakeSource(log)
        let model = LedgerModel(source: source)
        await model.load()
        await source.add([later(log, 1, itemID: 1, seen: 2, pinned: true)])
        let following = Task { await model.follow(every: .seconds(60)) }
        defer { following.cancel() }
        try await wait { model.loadedCount == 151 }
        #expect(model.entry(1)?.seenCount == 2)
        #expect(model.entry(1)?.isPinned == true)
        #expect(model.entry(1)?.text == "clip 1")
    }

    @Test func reloadKeepsOlderPagesAndDropsDeletedClips() async {
        let source = FakeSource(minuteLog(450))
        let model = LedgerModel(source: source)
        await model.load()
        await model.loadOlder()
        await source.remove(60)
        await model.reload()
        #expect(model.entry(60) == nil)
        #expect(model.entry(61) != nil)
        #expect(model.loadedCount >= 399)
    }

    @Test func aDeletedSelectionMovesToANeighbour() async {
        let source = FakeSource(minuteLog(5))
        let model = LedgerModel(source: source)
        await model.load()
        #expect(model.displayOrder == [1, 2, 3, 4, 5])   // one episode, oldest first
        model.selection = 3
        await source.remove(3)
        await model.reload()
        #expect(model.selection == 4)
        await source.remove(4)
        await source.remove(5)
        await model.reload()
        #expect(model.selection == 2)
        await source.remove(1)
        await source.remove(2)
        await model.reload()
        #expect(model.selection == nil)
        #expect(model.loadState == .empty)
    }

    @Test func headingsMoveOnAtMidnight() async {
        var now = minuteLog(1)[0].capturedAt
        let model = LedgerModel(source: FakeSource(minuteLog(1)), now: { now })
        await model.load()
        #expect(model.days.first?.heading.hasPrefix("TODAY") == true)
        now.addTimeInterval(24 * 3600)
        await model.load()
        #expect(model.days.first?.heading.hasPrefix("YESTERDAY") == true)
    }

    @Test func theKeyboardRevealsTheRowItSelects() async {
        let model = LedgerModel(source: FakeSource(minuteLog(5)))
        await model.load()
        model.selectNextEntry()
        #expect(model.reveal?.id == model.selection)
    }
}
