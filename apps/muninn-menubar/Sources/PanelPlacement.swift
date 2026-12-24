import Foundation

/// Where the panel goes: under the menu bar icon, fully inside the display
/// that icon is on.
enum PanelPlacement {
    static func origin(panel: CGSize, icon: CGRect, visible: CGRect) -> CGPoint {
        let x = max(visible.minX, min(icon.midX - panel.width / 2, visible.maxX - panel.width))
        // With an auto-hidden menu bar the icon can sit above the display.
        let top = min(icon.minY, visible.maxY)
        return CGPoint(x: x, y: max(visible.minY, top - panel.height))
    }
}
