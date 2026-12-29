import Foundation

/// Where the two apps in Muninn.app sit (D43): Muninn.app itself is the keeper's
/// face (raven, panel, helper), and the Ledger is an app of its own inside it,
/// so that quitting the Ledger ends its process and nothing else.
public enum MuninnBundles {
    /// The keeper's bundle identifier; also the preferences domain both share.
    public static let keeperIdentifier = "com.muninn.Muninn"
    public static let ledgerExecutable = "muninn-ledger-app"

    /// Posted by the Ledger's "Quit Completely" (D45). The object is the path of
    /// the keeper it is meant for, so another copy of Muninn ignores it.
    public static let quitCompletely = Notification.Name("com.muninn.quit-completely")

    public static func ledger(in keeper: URL) -> URL {
        keeper.appendingPathComponent("Contents/Applications/Muninn Ledger.app", isDirectory: true)
    }

    /// The Muninn.app a Ledger app is inside, or nil when it runs on its own.
    public static func keeper(containing ledger: URL) -> URL? {
        let keeper = ledger.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return keeper.pathExtension == "app" && path(self.ledger(in: keeper)) == path(ledger) ? keeper : nil
    }

    /// One spelling of a bundle's path, for comparing.
    public static func path(_ bundle: URL) -> String {
        bundle.resolvingSymlinksInPath().standardizedFileURL.path
    }
}
