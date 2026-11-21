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

        let hostingView = NSHostingView(rootView: PanelContentView(viewModel: viewModel))
        panel.contentView = hostingView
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
        let hostingView = NSHostingView(rootView: SetupView(viewModel: setupViewModel))
        panel.contentView = hostingView
    }

    func showMain() {
        isShowingSetup = false
        let hostingView = NSHostingView(rootView: PanelContentView(viewModel: viewModel))
        panel.contentView = hostingView
    }

    nonisolated func windowDidResignKey(_ notification: Notification) {
        Task { @MainActor in
            if !isShowingSetup {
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
        guard let screen = NSScreen.main else { return }

        let panelWidth = panel.frame.width
        let panelHeight = panel.frame.height

        var x = buttonFrame.midX - panelWidth / 2
        let y = buttonFrame.minY - panelHeight

        let visibleFrame = screen.visibleFrame
        x = max(visibleFrame.minX, min(x, visibleFrame.maxX - panelWidth))

        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
