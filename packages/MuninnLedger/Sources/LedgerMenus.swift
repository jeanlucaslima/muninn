import AppKit

/// The menu parts every Ledger host shows. The items have no target: they
/// reach the `LedgerWindow` through the responder chain, and are disabled
/// while none is open.
@MainActor
public enum LedgerMenus {
    public static func settingsItem() -> NSMenuItem {
        NSMenuItem(title: "Settings…", action: #selector(LedgerWindow.showLedgerSettings(_:)), keyEquivalent: ",")
    }

    /// Copy and Select All only: the window is read-only, so no Cut or Paste.
    public static func editItem() -> NSMenuItem {
        let menu = NSMenu(title: "Edit")
        menu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        menu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        return holder(menu)
    }

    public static func windowItem() -> NSMenuItem {
        let menu = NSMenu(title: "Window")
        menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        menu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Reload", action: #selector(LedgerWindow.reloadLedger(_:)), keyEquivalent: "r")
        return holder(menu)
    }

    private static func holder(_ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem()
        item.submenu = menu
        return item
    }
}
