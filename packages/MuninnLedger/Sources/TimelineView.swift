import SwiftUI
import MuninnCore

/// The spine (§5.1): day running heads, episode blocks ruled down the left,
/// strays as plain rows. One selectable element per sighting.
///
/// A lazy stack, not a `List`: when captures arrive while the user is further
/// down, a `List` keeps its offset and the rows slide away. The scroll position
/// here is tied to a row, so what's on screen stays put.
struct TimelineView: View {
    let model: LedgerModel
    @State private var position = ScrollPosition(idType: Int64.self)
    @State private var isAtTop = true

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                ForEach(model.days) { day in
                    Section {
                        ForEach(model.rows(in: day)) { row in
                            TimelineRowView(row: row, selected: row.id == model.selection)
                                .onTapGesture { model.selection = row.id }
                        }
                    } header: {
                        DayHeadingView(text: day.heading)
                    }
                }
                if model.hasOlder { OlderEntriesRow(model: model) }
            }
            .scrollTargetLayout()
        }
        .scrollPosition($position, anchor: .center)
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top <= 1 } action: { _, atTop in
            isAtTop = atTop
        }
        .onChange(of: model.newestID) {
            // At the top, new captures should show, not wait above the window.
            if isAtTop { position.scrollTo(edge: .top) }
        }
        .onChange(of: model.reveal) { _, reveal in
            guard let reveal else { return }
            withAnimation(.easeOut(duration: 0.12)) { position.scrollTo(id: reveal.id, anchor: .center) }
        }
        .background(Ledger.ink)
    }
}

/// The last row while older entries exist. Coming into view loads them, and
/// again after each page for as long as it stays in view.
private struct OlderEntriesRow: View {
    let model: LedgerModel

    var body: some View {
        Group {
            if let error = model.olderError {
                HStack(spacing: 10) {
                    Text("Older entries couldn't be loaded. \(error)")
                    Button("Try Again") { Task { await model.loadOlder() } }
                }
            } else {
                Text("Loading older entries…")
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Ledger.boneDim)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .task(id: model.loadedCount) { await model.loadOlder() }
    }
}

private struct DayHeadingView: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .tracking(1.4)
            .foregroundStyle(Ledger.boneDim)
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ledger.ink)
            .textCase(nil)
    }
}

/// One sighting. The episode header, when present, rides on top of this row so
/// the list has no non-entry rows to step through.
struct TimelineRowView: View {
    let row: TimelineRow
    let selected: Bool

    private var entry: LedgerEntry { row.entry }

    var body: some View {
        HStack(spacing: 0) {
            // Leading gutter: the episode rule, and the selection bar over it.
            ZStack(alignment: .leading) {
                if row.ruled {
                    Rectangle().fill(Ledger.border).frame(width: 1.5)
                }
                if selected {
                    Rectangle().fill(Ledger.bone).frame(width: 2.5)
                }
            }
            .frame(width: 18)

            VStack(alignment: .leading, spacing: 3) {
                if let header = row.episodeHeader {
                    Text(header)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Ledger.boneDim)
                        .lineLimit(1)
                        .padding(.top, 12)
                        .padding(.bottom, 2)
                }
                entryLine
            }
            .padding(.trailing, 14)
        }
        .padding(.top, row.isFirstInEpisode && row.episodeHeader == nil ? 6 : 0)
        .padding(.bottom, row.isLastInEpisode ? 4 : 0)
        .background(selected ? Ledger.surface : Color.clear)
        .contentShape(Rectangle())
    }

    private var entryLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(LedgerText.hm(entry.capturedAt))
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Ledger.boneFaint)
                .frame(width: 42, alignment: .leading)

            Text(entry.app ?? "—")
                .font(.system(size: 12))
                .foregroundStyle(Ledger.boneDim)
                .frame(width: 74, alignment: .leading)
                .lineLimit(1)

            Text(entry.preview)
                .font(.system(size: 13))
                .foregroundStyle(selected ? Ledger.bone : Ledger.bone.opacity(0.88))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 6)

            if entry.seenCount > 1 {
                Text("×\(entry.seenCount)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Ledger.boneFaint)
            }
            if entry.isPinned {
                Image(systemName: "diamond.fill")
                    .font(.system(size: 8))
                    .foregroundStyle(Ledger.boneDim)
                    .accessibilityLabel("Kept")
            }
        }
        .padding(.vertical, 3)
    }
}
