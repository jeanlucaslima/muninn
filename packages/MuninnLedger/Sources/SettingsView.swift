import SwiftUI

/// The Ledger's Settings pane (⌘,). One real control for now: the episode gap,
/// the one number the design says to get right (§2, §9). Changing it re-rules
/// the timeline live and persists across launches via the injected `GapStore`.
public struct LedgerSettingsView: View {
    @Bindable var model: LedgerModel

    public init(model: LedgerModel) {
        self.model = model
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Ledger Settings")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Ledger.bone)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Episode gap")
                        .font(.system(size: 13))
                        .foregroundStyle(Ledger.bone)
                    Spacer()
                    Stepper(
                        value: Binding(
                            get: { model.gapMinutes },
                            set: { model.setGap(minutes: $0) }),
                        in: EpisodeGapLimits.minMinutes...EpisodeGapLimits.maxMinutes) {
                        Text("\(model.gapMinutes) min")
                            .font(.system(size: 13, design: .monospaced))
                            .foregroundStyle(Ledger.bone)
                            .frame(width: 56, alignment: .trailing)
                    }
                    .labelsHidden()
                }

                Slider(
                    value: Binding(
                        get: { Double(model.gapMinutes) },
                        set: { model.setGap(minutes: Int($0.rounded())) }),
                    in: Double(EpisodeGapLimits.minMinutes)...Double(EpisodeGapLimits.maxMinutes),
                    step: 1)
                .tint(Ledger.boneDim)

                Text("Copies closer together than this stay in one episode. "
                     + "A shorter gap splits work at every pause; a longer one merges separate tasks.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Ledger.boneDim)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("Done") { model.settingsOpen = false }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
        .background(Ledger.ink)
        .environment(\.colorScheme, .dark)
    }
}
