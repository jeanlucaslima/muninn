import AppKit

/// What the menu bar keeper shows, from what the app knows about the helper
/// (docs/brand.md: the eye says whether it is recording).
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

/// Keeps a status item button showing the keeper for a state. The image is a
/// template, so macOS colours it for the menu bar it is on, and dims it on a
/// display that isn't in use. The eye says only whether Muninn is recording;
/// the tooltip, the accessibility label and the menu say why not.
@MainActor
public final class KeeperStatusIcon {
    public private(set) var state: RavenPose
    private weak var button: NSStatusBarButton?

    public init(button: NSStatusBarButton, state: RavenPose = .recording) {
        self.button = button
        self.state = state
        refresh()
    }

    public func set(_ newState: RavenPose) {
        guard newState != state else { return }
        state = newState
        refresh()
    }

    private func refresh() {
        guard let button else { return }
        button.image = Self.image(state)
        button.toolTip = MenuBarState.description(state)
        button.setAccessibilityLabel(state.accessibilityLabel)
    }

    /// The keeper for a state, with @1x and @2x pixels.
    public static func image(_ state: RavenPose) -> NSImage {
        let size = NSSize(width: KeeperMark.points, height: KeeperMark.points)
        let image = NSImage(size: size)
        for scale in [1, 2] {
            guard let cg = KeeperMark.bitmap(eyeOpen: state == .recording, scale: scale) else { continue }
            let rep = NSBitmapImageRep(cgImage: cg)
            rep.size = size
            image.addRepresentation(rep)
        }
        image.isTemplate = true
        image.accessibilityDescription = state.accessibilityLabel
        return image
    }
}
