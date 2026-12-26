import Foundation
import MuninnLedger

/// Persists the episode gap in `UserDefaults`, so a value set in Settings
/// survives relaunch. Kept in the app layer (not the pure library), as the
/// design requires: `MuninnLedger` defines only the `GapStore` contract.
///
/// Stores the suite name (a `Sendable` value), not a `UserDefaults` instance, so
/// the struct is `Sendable` without an unchecked escape hatch.
public struct UserDefaultsGapStore: GapStore {
    private let suiteName: String?
    private let key: String

    public init(suiteName: String? = nil, key: String = "ledger.episodeGapMinutes") {
        self.suiteName = suiteName
        self.key = key
    }

    private var defaults: UserDefaults {
        suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
    }

    public func loadGap() -> TimeInterval? {
        // `object(forKey:)` distinguishes "never set" from a stored 0.
        guard let minutes = defaults.object(forKey: key) as? Int else { return nil }
        return TimeInterval(minutes * 60)
    }

    public func saveGap(_ gap: TimeInterval) {
        defaults.set(Int((gap / 60).rounded()), forKey: key)
    }
}
