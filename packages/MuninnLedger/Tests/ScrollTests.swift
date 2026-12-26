import AppKit
import SwiftUI
import Testing
import MuninnCore
@testable import MuninnLedger

/// The real timeline view, laid out in a window that is never put on screen.
@MainActor
@Suite(.serialized) struct LedgerScrollTests {
    @MainActor
    private final class Rig {
        let source: FakeSource
        let model: LedgerModel
        let window: NSWindow
        let host: NSView
        let newest: Date

        init(count: Int) async throws {
            let log = minuteLog(count)
            newest = log.last!.capturedAt
            source = FakeSource(log)
            model = LedgerModel(source: source)
            await model.load()
            host = NSHostingView(rootView: TimelineView(model: model).frame(width: 600, height: 500))
            host.frame = NSRect(x: 0, y: 0, width: 600, height: 500)
            window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            try await settle()
        }

        func settle() async throws {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(400))
            host.layoutSubtreeIfNeeded()
        }

        var scroll: NSScrollView {
            func find(_ view: NSView) -> NSScrollView? {
                view as? NSScrollView ?? view.subviews.lazy.compactMap(find).first
            }
            return find(host)!
        }

        func scroll(to y: CGFloat) async throws {
            scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
            scroll.reflectScrolledClipView(scroll.contentView)
            try await settle()
        }

        /// The pixels below the pinned day heading.
        func picture() throws -> Data {
            let rect = NSRect(x: 0, y: host.isFlipped ? 60 : 0, width: 580, height: 440)
            let rep = try #require(host.bitmapImageRepForCachingDisplay(in: rect))
            host.cacheDisplay(in: rect, to: rep)
            return try #require(rep.tiffRepresentation)
        }

        func capture(_ n: Int64) async {
            await source.add([LedgerEntry(id: 1000 + n, itemID: 1000 + n, capturedAt: newest.addingTimeInterval(Double(n) * 3600),
                                          app: "New", kind: .text, text: "new \(n)")])
        }
    }

    @Test func newCapturesDoNotMoveWhatYouAreReading() async throws {
        let rig = try await Rig(count: 150)
        let top = try rig.picture()
        try await rig.scroll(to: 1500)
        let before = try rig.picture()
        #expect(before != top)   // the picture does show the scrolled content
        for n in 1...3 { await rig.capture(Int64(n)) }
        await rig.model.load()
        try await rig.settle()
        #expect(rig.model.loadedCount == 153)
        let after = try rig.picture()
        #expect(after == before)
    }

    @Test func atTheTopNewCapturesShow() async throws {
        let rig = try await Rig(count: 150)
        try await rig.scroll(to: 1500)
        try await rig.scroll(to: 0)
        await rig.capture(1)
        await rig.model.load()
        try await rig.settle()
        #expect(rig.scroll.contentView.bounds.minY <= 1)
    }

    /// The window follows the log only while it exists.
    @Test func closingTheWindowStopsTheReads() async throws {
        let source = FakeSource(minuteLog(3))
        var model: LedgerModel? = LedgerModel(source: source)
        weak let released = model
        var window: LedgerWindow? = LedgerWindow(model: model!)
        window?.contentView?.layoutSubtreeIfNeeded()
        for _ in 0..<200 where await source.pageReads == 0 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(await source.pageReads > 0)
        window?.close()
        window = nil
        model = nil
        try await Task.sleep(for: .milliseconds(2500))   // past one 2 s step
        let reads = await source.pageReads
        try await Task.sleep(for: .milliseconds(2500))
        #expect(await source.pageReads == reads)
        #expect(released == nil)
    }

    @Test func reachingTheEndLoadsTheRest() async throws {
        let rig = try await Rig(count: 450)
        #expect(rig.model.loadedCount == 200)   // the end isn't in sight yet
        for _ in 0..<40 where rig.model.hasOlder {
            try await rig.scroll(to: (rig.scroll.documentView?.frame.height ?? 0) - 500)
        }
        #expect(rig.model.loadedCount == 450)
    }
}
