import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.regular)

let delegate = LedgerAppDelegate()
app.delegate = delegate
app.run()
