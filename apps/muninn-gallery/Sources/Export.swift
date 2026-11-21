import AppKit
import SwiftUI
import MuninnUI

/// `muninn-gallery --export <dir>`: renders every state and the icon sheets to
/// PNG without showing a window, for review and for comparing changes.
@MainActor
enum GalleryExport {
    static func run(to dir: URL) async {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var written = 0
        for scenario in PanelScenario.all {
            for look in Look.allCases {
                let instance = PanelInstance(scenario)
                let surface = makeSurface(look: look, size: CGSize(width: 380, height: 420),
                                          content: PanelContentView(viewModel: instance.model))
                written += await render(surface, to: dir.appendingPathComponent("panel-\(scenario.id)-\(look.rawValue.lowercased()).png"))
            }
        }
        for scenario in SetupScenario.all {
            for look in Look.allCases {
                let instance = SetupInstance(scenario)
                let surface = makeSurface(look: look, size: CGSize(width: 380, height: 420),
                                          content: SetupView(viewModel: instance.model))
                written += await render(surface, to: dir.appendingPathComponent("setup-\(scenario.id)-\(look.rawValue.lowercased()).png"))
            }
        }
        for (name, sheet) in [("icons-app", AnyView(AppIconSheet())), ("icons-menubar-keeper", AnyView(KeeperMenuBarSheet())), ("icons-menubar", AnyView(MenuBarSheet()))] {
            let content = sheet.padding(24)
            let host = NSHostingView(rootView: content)
            let size = host.fittingSize
            let surface = makeSurface(look: .light, size: size, content: content)
            written += await render(surface, to: dir.appendingPathComponent("\(name).png"))
        }
        print("muninn-gallery: wrote \(written) PNG(s) to \(dir.path)")
    }

    private static func render(_ surface: NSView, to url: URL) async -> Int {
        let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: surface.bounds.width, height: surface.bounds.height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = surface
        window.orderFrontRegardless()
        // Let the synthetic backend answer and SwiftUI settle.
        try? await Task.sleep(for: .milliseconds(700))
        defer { window.orderOut(nil) }
        guard let png = pngData(of: surface) else { return 0 }
        do { try png.write(to: url); return 1 } catch { return 0 }
    }
}
