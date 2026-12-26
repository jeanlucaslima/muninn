#if DEBUG
import AppKit
import SwiftUI
import MuninnLedger

/// `muninn-ledger --export <file.png>`: renders the window offscreen and writes
/// a PNG, so the slice can be reviewed without driving the live UI (the
/// maintainer must be away from the keyboard to do that — docs/handoff.md).
@MainActor
enum LedgerExport {
    static func render(_ model: LedgerModel, to url: URL, size: CGSize = CGSize(width: 1120, height: 720)) async {
        // Load before hosting, so the first layout already has the timeline.
        await model.load()

        // --select <entry-id> previews the reader on a chosen clip (code, link…).
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--select"), i + 1 < args.count, let id = Int64(args[i + 1]) {
            model.selection = id
        }

        let host = NSHostingView(rootView: LedgerWindowView(model: model))
        host.frame = NSRect(origin: .zero, size: size)
        host.appearance = NSAppearance(named: .darkAqua)

        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.contentView = host
        window.orderFrontRegardless()

        // Let SwiftUI (and the List) settle.
        try? await Task.sleep(for: .milliseconds(1400))
        host.layoutSubtreeIfNeeded()
        defer { window.orderOut(nil) }

        guard let png = pngData(of: host) else {
            FileHandle.standardError.write(Data("muninn-ledger: could not render\n".utf8))
            return
        }
        do {
            try png.write(to: url)
            print("muninn-ledger: wrote \(url.path)")
        } catch {
            FileHandle.standardError.write(Data("muninn-ledger: write failed: \(error)\n".utf8))
        }
    }

    /// Renders an AppKit-backed view (List included) to PNG at 2×.
    private static func pngData(of view: NSView, scale: CGFloat = 2) -> Data? {
        view.layoutSubtreeIfNeeded()
        let size = view.bounds.size
        guard size.width > 0, size.height > 0,
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return nil }
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }
}
#endif
