import Foundation

/// Remembers that the user paused recording, as an empty file in the data
/// directory. Without it, a helper restart (a crash, an update, a new login)
/// would silently start recording again.
struct PauseMarker: Sendable {
    let path: String

    init(directory: String) {
        path = directory + "/paused"
    }

    var isSet: Bool { FileManager.default.fileExists(atPath: path) }

    func set() throws {
        try Data().write(to: URL(fileURLWithPath: path))
    }

    func clear() throws {
        guard isSet else { return }
        try FileManager.default.removeItem(atPath: path)
    }
}
