import AppKit
import SwiftUI

/// What the menu bar keeper shows, from what the app knows about the helper
/// (docs/brand.md: the eye is the status light).
public enum MenuBarState {
    /// Polls in a row without an answer before the icon asks for attention;
    /// one miss is usually a restart in progress.
    public static let missesBeforeAttention = 2

    public static func resolve(helperFailed: Bool, consecutiveMisses: Int, isPaused: Bool, accessDenied: Bool = false) -> RavenPose {
        if helperFailed || consecutiveMisses >= missesBeforeAttention { return .attention }
        if isPaused { return .paused }
        return accessDenied ? .noAccess : .recording
    }

    /// The menu line that says what the icon means, so it never carries meaning alone.
    public static func description(_ pose: RavenPose) -> String {
        switch pose {
        case .recording: "Recording your clipboard"
        case .paused: "Paused"
        case .noAccess: "No clipboard access"
        case .attention: "Muninn's helper isn't responding"
        }
    }
}

/// Keeps a status item button showing the keeper for a state. The eye is red,
/// so this isn't a template image: it draws a light-bar or dark-bar version and
/// redraws when the button's appearance changes.
@MainActor
public final class KeeperStatusIcon {
    public private(set) var state: RavenPose
    private weak var button: NSStatusBarButton?
    private var observation: NSKeyValueObservation?
    private var cache: [String: NSImage] = [:]

    public init(button: NSStatusBarButton, state: RavenPose = .recording) {
        self.button = button
        self.state = state
        observation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    public func set(_ newState: RavenPose) {
        guard newState != state else { return }
        state = newState
        refresh()
    }

    private func refresh() {
        guard let button else { return }
        let dark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        button.image = Self.image(state, dark: dark, cache: &cache)
        button.toolTip = MenuBarState.description(state)
        button.setAccessibilityLabel(state.accessibilityLabel)
    }

    /// The keeper for a state, with @1x and @2x pixels.
    public static func image(_ state: RavenPose, dark: Bool, points: CGFloat = 18) -> NSImage {
        var unused: [String: NSImage] = [:]
        return image(state, dark: dark, points: points, cache: &unused)
    }

    private static func image(_ state: RavenPose, dark: Bool, points: CGFloat = 18, cache: inout [String: NSImage]) -> NSImage {
        let key = "\(state.rawValue)-\(dark)"
        if let cached = cache[key] { return cached }
        let ink: Color = dark ? .white : .black.opacity(0.85)
        let image = NSImage(size: NSSize(width: points, height: points))
        for scale in [1.0, 2.0] {
            let renderer = ImageRenderer(content: KeyRavenMark(eye: KeyEye.forPose(state), ink: ink)
                .frame(width: points, height: points))
            renderer.scale = scale
            if let cg = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: cg)
                rep.size = NSSize(width: points, height: points)
                image.addRepresentation(rep)
            }
        }
        image.accessibilityDescription = state.accessibilityLabel
        cache[key] = image
        return image
    }
}
