import AppKit

/// The helper's state as the app sees it.
public enum HelperStatus: Sendable {
    case starting
    case running
    case failed
}

public enum CLIInstallResult: Sendable {
    case installed(String)
    case failed(String)
}

/// What the setup panel does when the user acts. The app passes the real
/// login-item, CLI-installer and first-run calls; the design gallery passes fakes.
@MainActor
public struct SetupActions {
    public var enableLaunchAtLogin: () -> Bool
    public var installCLI: () -> CLIInstallResult
    public var markComplete: () -> Void
    /// Starts the helper again after it failed.
    public var retryHelper: () -> Void
    public var quit: () -> Void

    public init(
        enableLaunchAtLogin: @escaping () -> Bool,
        installCLI: @escaping () -> CLIInstallResult,
        markComplete: @escaping () -> Void,
        retryHelper: @escaping () -> Void,
        quit: @escaping () -> Void
    ) {
        self.enableLaunchAtLogin = enableLaunchAtLogin
        self.installCLI = installCLI
        self.markComplete = markComplete
        self.retryHelper = retryHelper
        self.quit = quit
    }
}

@MainActor
public final class SetupViewModel: ObservableObject {
    @Published public var launchAtLogin = false
    @Published public var installCLI = false
    @Published public var loginError: String?
    @Published public var cliError: String?
    @Published public var cliInstalledPath: String?

    /// Fed from `HelperManager` by the app.
    @Published public var helperStatus: HelperStatus = .starting
    @Published public var helperLaunched = false

    private let actions: SetupActions
    public var onComplete: (() -> Void)?

    public init(actions: SetupActions) {
        self.actions = actions
    }

    var canDismiss: Bool {
        helperStatus != .starting
    }

    var helperFailed: Bool {
        helperStatus == .failed
    }

    public func done() {
        loginError = nil
        cliError = nil
        if launchAtLogin {
            if !actions.enableLaunchAtLogin() {
                loginError = "Could not enable. Try again in System Settings."
                launchAtLogin = false
            }
        }

        if installCLI {
            switch actions.installCLI() {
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

        if helperLaunched {
            actions.markComplete()
        }

        onComplete?()
    }

    func retryHelper() {
        helperStatus = .starting
        actions.retryHelper()
    }

    func quit() {
        actions.quit()
    }
}
