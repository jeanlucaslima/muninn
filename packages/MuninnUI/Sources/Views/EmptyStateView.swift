import SwiftUI

struct EmptyStateView: View {
    let daemonStatus: DaemonStatus
    let searchText: String
    let pinnedOnly: Bool
    let entryCount: Int

    var body: some View {
        VStack(spacing: 6) {
            switch daemonStatus {
            case .unknown:
                ProgressView().controlSize(.small)
                Text("Connecting to Muninn…")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            case .unavailable:
                Text("Muninn's helper isn't responding")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("It restarts on its own. Your history is safe.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            case .noAccess where searchText.isEmpty && !pinnedOnly:
                Text("Muninn can't read the clipboard")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("Allow Muninn in System Settings → Privacy & Security.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
            default:
                if !searchText.isEmpty {
                    Text("No matches for \u{201C}\(searchText)\u{201D}")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                } else if pinnedOnly {
                    Text("No pinned items")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Select an item and press ⌘P to pin it.")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                } else {
                    Text("No clipboard history yet")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Copy something and it shows up here.")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
