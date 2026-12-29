import SwiftUI

struct StatusFooterView: View {
    let totalCount: Int
    let matchCount: Int?
    let daemonStatus: DaemonStatus
    var actionError: String? = nil

    /// Must match `PanelShortcut`.
    static let shortcutHints = "⌘P pin · ⌘⌫ delete · ⇧⌘P pause · esc close"

    var body: some View {
        HStack(spacing: 6) {
            if let actionError {
                Label(actionError, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else {
                switch daemonStatus {
                case .unavailable:
                    Label("Offline", systemImage: "bolt.horizontal.circle")
                        .foregroundStyle(.secondary)
                case .paused:
                    Text(countText).foregroundStyle(.secondary)
                    Text("·").foregroundStyle(.tertiary)
                    Label("Paused", systemImage: "pause.circle.fill")
                        .foregroundStyle(.orange)
                case .noAccess:
                    Label("No clipboard access", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                case .connected:
                    Text(countText).foregroundStyle(.secondary)
                case .unknown:
                    Text("Connecting…").foregroundStyle(.tertiary)
                }
            }

            Spacer()

            Text(Self.shortcutHints)
                .foregroundStyle(.tertiary)
        }
        .font(.caption)
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var countText: String {
        if let matchCount {
            return matchCount == 1 ? "1 match" : "\(matchCount) matches"
        }
        return totalCount == 1 ? "1 item" : "\(totalCount) items"
    }
}
