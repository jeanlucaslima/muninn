import AppKit

@MainActor
final class SetupViewModel: ObservableObject {
    @Published var launchAtLogin = false
    @Published var installCLI = false
    @Published var loginError: String?
    @Published var cliError: String?
    @Published var cliInstalledPath: String?

    let helperManager: HelperManager
    var onComplete: (() -> Void)?

    init(helperManager: HelperManager) {
        self.helperManager = helperManager
    }

    var canDismiss: Bool {
        helperManager.status != .starting
    }

    var helperFailed: Bool {
        helperManager.status == .failed
    }

    func done() {
        loginError = nil
        cliError = nil
        if launchAtLogin {
            if !LoginItemManager.enable() {
                loginError = "Could not enable. Try again in System Settings."
                launchAtLogin = false
            }
        }

        if installCLI {
            switch CLIInstaller.install() {
            case .installed(let path):
                cliInstalledPath = path
            case .failed(let reason):
                cliError = reason
                installCLI = false
            }
        }

        // Keep the panel open to show a failure; the failed option is now
        // unticked, so the next Done finishes setup.
        guard loginError == nil, cliError == nil else { return }

        if helperManager.helperLaunched {
            FirstRunManager.markComplete()
        }

        onComplete?()
    }

    func quit() {
        NSApplication.shared.terminate(nil)
    }
}
