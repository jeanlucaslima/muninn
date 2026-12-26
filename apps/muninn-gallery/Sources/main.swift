// Muninn design gallery: the production panel and first-run views on
// synthetic data, side by side in light and dark, plus the scratched-raven
// icon exploration. Debug builds only; never bundled into Muninn.app.
//
//   swift run muninn-gallery                   open the gallery
//   swift run muninn-gallery --export <dir>    write every state as PNG and quit
//   swift run muninn-gallery --export-app-icon <dir>.iconset   export the code-drawn keeper iconset

#if DEBUG
import AppKit
import SwiftUI

@MainActor
final class GalleryDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1240, height: 860),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "Muninn Design Gallery"
        window.contentView = NSHostingView(rootView: GalleryRoot())
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    private func makeMenu() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Muninn Gallery", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        let windowItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu
        main.addItem(windowItem)
        return main
    }
}

@MainActor
final class ExportDelegate: NSObject, NSApplicationDelegate {
    let directory: URL
    init(directory: URL) { self.directory = directory }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            await GalleryExport.run(to: directory)
            NSApp.terminate(nil)
        }
    }
}

let app = NSApplication.shared
let arguments = CommandLine.arguments
let delegate: NSApplicationDelegate
if let flag = arguments.firstIndex(of: "--export-app-icon"), flag + 1 < arguments.count {
    let written = GalleryExport.appIconSet(to: URL(fileURLWithPath: arguments[flag + 1]))
    print("muninn-gallery: wrote \(written) icon PNG(s)")
    exit(written == 10 ? 0 : 1)
} else if let flag = arguments.firstIndex(of: "--export"), flag + 1 < arguments.count {
    app.setActivationPolicy(.accessory)
    delegate = ExportDelegate(directory: URL(fileURLWithPath: arguments[flag + 1]))
} else {
    app.setActivationPolicy(.regular)
    delegate = GalleryDelegate()
}
app.delegate = delegate
app.run()
#else
import Foundation

print("muninn-gallery is a debug-only tool. Run: swift run muninn-gallery")
exit(1)
#endif
