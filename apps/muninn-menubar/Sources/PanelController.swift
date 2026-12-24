import AppKit
import SwiftUI
import MuninnUI

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: KeyablePanel
    private let statusItem: NSStatusItem
    private let viewModel = PanelViewModel(backend: DaemonClient())
    private var isShowingSetup = false

    init(statusItem: NSStatusItem) {
        self.statusItem = statusItem

        panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 420),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()

        viewModel.requestClose = { [weak self] in
            self?.close()
        }

        panel.isFloatingPanel = true
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.delegate = self
        panel.isOpaque = false
        panel.backgroundColor = .windowBackgroundColor
        panel.acceptsMouseMovedEvents = true

        panel.contentView = Self.hosting(PanelContentView(viewModel: viewModel))
    }

    /// The panel keeps a hidden title bar for its rounded corners; without
    /// this, SwiftUI leaves an empty strip the height of that bar on top.
    private static func hosting(_ view: some View) -> NSView {
        let hostingView = NSHostingView(rootView: view)
        hostingView.safeAreaRegions = []
        return hostingView
    }

    var isVisible: Bool { panel.isVisible }

    /// The panel's model, for the menu bar icon to follow pause changes.
    var panelModel: PanelViewModel { viewModel }

    func toggle() {
        if panel.isVisible {
            close()
        } else {
            open()
        }
    }

    func open() {
        if !isShowingSetup {
            viewModel.onPanelOpen()
        }
        if isShowingSetup {
            centerPanel()
        } else {
            positionPanel()
        }
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel.orderOut(nil)
    }

    func showSetup(viewModel setupViewModel: SetupViewModel) {
        isShowingSetup = true
        setupViewModel.onComplete = { [weak self] in
            self?.showMain()
            self?.close()
        }
        panel.contentView = Self.hosting(SetupView(viewModel: setupViewModel))
    }

    func showMain() {
        isShowingSetup = false
        panel.contentView = Self.hosting(PanelContentView(viewModel: viewModel))
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        Task { @MainActor in
            // This runs a moment later: if the panel was reopened in the
            // meantime and is key again, leave it open.
            if !isShowingSetup, !panel.isKeyWindow {
                close()
            }
        }
    }

    private func centerPanel() {
        guard let screen = NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        let x = visibleFrame.midX - panel.frame.width / 2
        let y = visibleFrame.midY - panel.frame.height / 2
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func positionPanel() {
        guard let buttonFrame = statusItem.button?.window?.frame else { return }
        // The icon's display, which isn't always the one with the key window.
        guard let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        panel.setFrameOrigin(PanelPlacement.origin(
            panel: panel.frame.size, icon: buttonFrame, visible: screen.visibleFrame))
    }
}
