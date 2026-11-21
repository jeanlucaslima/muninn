import AppKit
import SwiftUI

/// Remembers the live surfaces on screen so the current state (after any
/// interaction) can be saved as PNG.
@MainActor
final class SnapshotRegistry: ObservableObject {
    private var surfaces: [String: NSView] = [:]
    @Published var lastSaved: String?

    func register(_ view: NSView, key: String) {
        surfaces[key] = view
    }

    func save(keys: [String], name: String) {
        let dir = SnapshotRegistry.defaultDirectory
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var urls: [URL] = []
            for key in keys {
                guard let view = surfaces[key], let png = pngData(of: view) else { continue }
                let url = dir.appendingPathComponent("\(name)-\(key).png")
                try png.write(to: url)
                urls.append(url)
            }
            lastSaved = "Saved \(urls.count) PNG(s) to \(dir.path)"
            NSWorkspace.shared.activateFileViewerSelecting(urls)
        } catch {
            lastSaved = "Couldn't save: \(error.localizedDescription)"
        }
    }

    static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Pictures/Muninn Gallery", isDirectory: true)
    }
}

/// Renders a view (AppKit and SwiftUI content alike) to PNG at the screen's scale.
@MainActor
func pngData(of view: NSView, scale: CGFloat = 2) -> Data? {
    view.layoutSubtreeIfNeeded()
    let size = view.bounds.size
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { return nil }
    rep.size = size
    view.cacheDisplay(in: view.bounds, to: rep)
    return rep.representation(using: .png, properties: [:])
}
