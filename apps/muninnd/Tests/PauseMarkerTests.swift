import Foundation
import Testing
@testable import muninnd

@Suite("Pause marker")
struct PauseMarkerTests {
    @Test func survivesInTheDataDirectoryUntilCleared() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muninnd-pause-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let marker = PauseMarker(directory: directory.path)
        #expect(!marker.isSet)
        try marker.clear() // nothing to clear is fine
        try marker.set()
        try marker.set()
        #expect(PauseMarker(directory: directory.path).isSet, "a new helper process sees it")
        try marker.clear()
        #expect(!PauseMarker(directory: directory.path).isSet)
    }
}
