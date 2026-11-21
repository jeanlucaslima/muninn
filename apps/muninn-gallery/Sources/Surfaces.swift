import AppKit
import SwiftUI
import MuninnCore
import MuninnUI

enum Look: String, CaseIterable, Identifiable {
    case light = "Light"
    case dark = "Dark"
    var id: String { rawValue }
    var appearance: NSAppearance? {
        NSAppearance(named: self == .light ? .aqua : .darkAqua)
    }
}

/// Stands in for the panel window: the window background colour and a
/// hairline edge, drawn in the surface's own appearance.
final class SurfaceView: NSView {
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        NSColor.separatorColor.setStroke()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        edge.lineWidth = 1
        edge.stroke()
    }
}

/// Hosts a production SwiftUI view in its own NSHostingView with a fixed
/// appearance, so AppKit-backed controls (the search field, checkboxes) render
/// in that appearance too, side by side with the other one.
struct AppearanceSurface<Content: View>: NSViewRepresentable {
    let look: Look
    let size: CGSize
    let key: String
    let registry: SnapshotRegistry
    let content: () -> Content

    func makeNSView(context: Context) -> SurfaceView {
        let surface = makeSurface(look: look, size: size, content: content())
        registry.register(surface, key: key)
        return surface
    }

    func updateNSView(_ nsView: SurfaceView, context: Context) {
        registry.register(nsView, key: key)
    }
}

@MainActor
func makeSurface(look: Look, size: CGSize, content: some View) -> SurfaceView {
    let surface = SurfaceView(frame: NSRect(origin: .zero, size: size))
    surface.appearance = look.appearance
    let host = NSHostingView(rootView: content)
    host.frame = surface.bounds
    host.autoresizingMask = [.width, .height]
    surface.addSubview(host)
    return surface
}

/// One live panel: the production view model on a synthetic backend.
@MainActor
final class PanelInstance: ObservableObject {
    let model: PanelViewModel
    @Published var lastEvent: String?

    init(_ scenario: PanelScenario) {
        model = PanelViewModel(backend: SyntheticBackend(scenario.config))
        model.requestClose = { [weak self] in
            self?.lastEvent = "The panel would close here."
        }
        model.onPanelOpen()
        if let query = scenario.query {
            model.onSearchTextChanged(query)
        }
    }
}

/// One live first-run panel with fake actions.
@MainActor
final class SetupInstance: ObservableObject {
    let model: SetupViewModel
    @Published var lastEvent: String?

    init(_ scenario: SetupScenario) {
        model = SetupViewModel(actions: SetupActions(
            enableLaunchAtLogin: { !scenario.loginFails },
            installCLI: {
                scenario.cliFails
                    ? .failed("Could not install CLI to any location.")
                    : .installed("/usr/local/bin/muninn (not really: gallery)")
            },
            markComplete: {},
            retryHelper: {},
            quit: {}
        ))
        model.helperStatus = scenario.status
        model.helperLaunched = scenario.status != .failed
        if scenario.preticked {
            model.launchAtLogin = true
            model.installCLI = true
        }
        model.onComplete = { [weak self] in
            self?.lastEvent = "Setup finished; the app would switch to the panel and close it."
        }
        if scenario.cliFails || scenario.loginFails {
            model.done()
        }
    }
}
