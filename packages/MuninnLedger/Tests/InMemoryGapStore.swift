import Foundation
import MuninnLedger

/// Keeps the gap in memory, so tests touch no real preference.
@MainActor
final class InMemoryGapStore: GapStore {
    private var value: TimeInterval?
    init(_ initial: TimeInterval? = nil) { value = initial }
    func loadGap() -> TimeInterval? { value }
    func saveGap(_ gap: TimeInterval) { value = gap }
}
