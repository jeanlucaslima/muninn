import AppKit
import Testing
import MuninnCore
import MuninnStore
import MuninnUI
@testable import muninn_menubar

/// The production panel window, driven with real key and mouse events, against
/// a real `muninnd` process and database. Opt-in (scripts/e2e-panel.sh): it
/// shows the panel on screen and writes the system clipboard.
///
/// Events are sent inside this process, so it needs no Accessibility
/// permission. That leaves out what only the system can deliver: ⌘⌥V itself,
/// and a click on the menu bar icon.
@Suite("Panel end to end", .serialized,
       .enabled(if: ProcessInfo.processInfo.environment["MUNINN_PANEL_E2E"] != nil))
@MainActor
struct PanelEndToEndTests {
    /// Never call `NSApp.nextEvent` here: it stops the run loop the test
    /// process waits on, and the process exits with status 0 mid-test.
    @MainActor
    final class Rig {
        let controller: PanelController
        let window: NSWindow
        let helper = Process()
        let item: NSStatusItem
        var model: PanelViewModel { controller.panelModel }

        init(items: Int) async throws {
            // The script points this whole process at a throwaway home.
            try #require(MuninnPaths.applicationSupportDir.hasPrefix("/tmp/muninn-"))
            try? FileManager.default.removeItem(atPath: MuninnPaths.applicationSupportDir)
            try MuninnPaths.ensureDirectoryExists()
            do {
                let writer = try StoreWriter(path: MuninnPaths.databasePath)
                for n in 1...items {
                    _ = try await writer.capture(CaptureInput(
                        capturedAt: Date(timeIntervalSinceNow: Double(n - items) * 60 - 60), source: .unknown,
                        changeCount: nil, availableTypes: [],
                        representations: [RepresentationInput(uti: "public.utf8-plain-text", role: .primary,
                                                              payload: .text("panel item \(n)"))]))
                }
            }
            let path = try #require(ProcessInfo.processInfo.environment["MUNINN_PANEL_E2E"])
            helper.executableURL = URL(fileURLWithPath: path)
            helper.standardOutput = FileHandle.nullDevice
            helper.standardError = FileHandle.nullDevice // don't hold the test's output open
            try helper.run()

            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            NSApp.finishLaunching()
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let before = Set(NSApp.windows.map(ObjectIdentifier.init))
            controller = PanelController(statusItem: item)
            window = try #require(NSApp.windows.first { $0 is KeyablePanel && !before.contains(ObjectIdentifier($0)) })
            let client = DaemonClient()
            try await wait("helper answers") { (try? await client.status()) != nil }
        }

        func finish() {
            controller.close()
            NSStatusBar.system.removeStatusItem(item)
            helper.terminate()
            helper.waitUntilExit()
        }

        func wait(_ what: String, _ condition: () async -> Bool) async throws {
            for _ in 0..<300 {
                if await condition() { return }
                try await Task.sleep(for: .milliseconds(20))
            }
            Issue.record("timed out: \(what) [search \(searchText), matches \(String(describing: model.matchCount)), rows \(model.entries.count), selected \(model.selectedIndex), \(model.daemonStatus), visible \(window.isVisible)]")
            throw CancellationError()
        }

        func open() async throws {
            controller.open()
            try await wait("panel is key and loaded") { window.isKeyWindow && !model.entries.isEmpty
                && window.firstResponder is NSTextView }
        }

        func key(_ code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags = []) throws {
            try #require(window.isKeyWindow)
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                let event = try #require(NSEvent.keyEvent(
                    with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
                NSApp.sendEvent(event)
            }
        }

        func type(_ text: String) throws { for c in text { try key(0, String(c)) } }

        func click(x: CGFloat, fromTop y: CGFloat) throws {
            let point = NSPoint(x: x, y: window.frame.height - y)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(
                    with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                NSApp.sendEvent(event)
            }
        }

        var searchText: String { (window.firstResponder as? NSTextView)?.string ?? "?" }
    }

    static let down = "\u{F701}", up = "\u{F700}"

    @Test func aSessionAtTheKeyboard() async throws {
        let rig = try await Rig(items: 130)
        defer { rig.finish() }
        let model = rig.model
        let clipboard = NSPasteboard.general

        // Opens under the icon, inside the display, ready to type.
        try await rig.open()
        let screen = try #require(rig.window.screen)
        #expect(screen.visibleFrame.contains(rig.window.frame))
        #expect(rig.window.frame.height == 420, "no empty title bar strip")
        #expect(model.entries.count == 50)
        #expect(model.selectedEntry?.preview == "panel item 130")

        // Arrow keys go past the first 50.
        for _ in 0..<60 {
            try rig.key(0x7D, Self.down, [.numericPad, .function])
            try await Task.sleep(for: .milliseconds(10))
        }
        try await rig.wait("60 rows down") { model.selectedIndex == 60 }
        #expect(model.entries.count == 100)
        #expect(model.selectedEntry?.preview == "panel item 70")
        try rig.key(0x7E, Self.up, [.numericPad, .function])
        try await rig.wait("one up") { model.selectedEntry?.preview == "panel item 71" }

        // Type to search; ⌘A selects the text, so typing replaces it.
        try rig.type("item 12")
        try await rig.wait("search narrows") { model.matchCount == 12 } // 12, 112, 120–129
        try rig.key(0x00, "a", .command)
        try rig.type("item 77")
        #expect(rig.searchText == "item 77")
        try await rig.wait("search replaced") { model.entries.map(\.preview) == ["panel item 77"] }

        // ⌘C, ⌘X and ⌘V work on the search text.
        try rig.key(0x00, "a", .command)
        try rig.key(0x07, "x", .command)
        #expect(rig.searchText == "")
        #expect(clipboard.string(forType: .string) == "item 77")
        try rig.key(0x09, "v", .command)
        #expect(rig.searchText == "item 77")
        try await rig.wait("pasted search") { model.entries.map(\.preview) == ["panel item 77"] }

        // Pin it, then show only pinned.
        try rig.key(0x23, "p", .command)
        try await rig.wait("pinned") { model.selectedEntry?.isPinned == true }
        try rig.key(0x00, "a", .command)
        try rig.key(0x33, "\u{7F}")
        try await rig.wait("search cleared") { model.matchCount == nil && model.entries.count == 50 }
        try rig.key(0x23, "p", [.command, .option])
        try await rig.wait("pinned only") { model.pinnedOnly && model.entries.map(\.preview) == ["panel item 77"] }

        // Return copies and closes.
        try rig.key(0x24, "\r")
        try await rig.wait("copied and closed") { !rig.window.isVisible }
        #expect(clipboard.string(forType: .string) == "panel item 77")

        // Reopening resets the filter; the pin button does the same as ⌥⌘P.
        try await rig.open()
        #expect(!model.pinnedOnly)
        try rig.click(x: 360, fromTop: 20)
        try await rig.wait("pin button") { model.pinnedOnly && model.entries.count == 1 }
        try rig.click(x: 360, fromTop: 20)
        try await rig.wait("pin button off") { !model.pinnedOnly && model.entries.count == 50 }

        // Delete the selected item.
        let total = model.totalCount
        let gone = try #require(model.selectedEntry?.id)
        try rig.key(0x33, "\u{7F}", .command)
        try await rig.wait("deleted") { model.totalCount == total - 1 }
        #expect(!model.entries.contains { $0.id == gone })

        // Pause and resume.
        try rig.key(0x23, "p", [.command, .shift])
        try await rig.wait("paused") { model.daemonStatus == .paused }
        #expect(FileManager.default.fileExists(atPath: MuninnPaths.applicationSupportDir + "/paused"))
        try rig.key(0x23, "p", [.command, .shift])
        try await rig.wait("resumed") { model.daemonStatus == .connected }

        // A click on the second row copies that row.
        let second = try #require(model.entries[1].preview)
        try rig.click(x: 150, fromTop: 107)
        try await rig.wait("clicked row copied") { !rig.window.isVisible }
        #expect(clipboard.string(forType: .string) == second)

        // Escape closes; closing and reopening at once leaves it open.
        try await rig.open()
        try rig.key(0x35, "\u{1B}")
        try await rig.wait("escape closes") { !rig.window.isVisible }
        for _ in 0..<20 {
            try await rig.open()
            rig.controller.toggle()
            rig.controller.toggle()
            for _ in 0..<5 { try await Task.sleep(for: .milliseconds(10)) }
            #expect(rig.window.isVisible)
        }
    }
}
