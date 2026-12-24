import SwiftUI
import MuninnCore

public struct PanelContentView: View {
    @ObservedObject var viewModel: PanelViewModel

    public init(viewModel: PanelViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                SearchField(text: $viewModel.searchText, keyDelegate: viewModel)
                    .frame(height: 32)
                Button {
                    viewModel.togglePinnedOnly()
                } label: {
                    Image(systemName: viewModel.pinnedOnly ? "pin.fill" : "pin")
                        .font(.system(size: 12))
                        .foregroundStyle(viewModel.pinnedOnly ? Color.accentColor : .secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Show only pinned items (⌥⌘P)")
                .accessibilityLabel("Show only pinned items")
                .accessibilityAddTraits(viewModel.pinnedOnly ? .isSelected : [])
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)

            Divider()

            if viewModel.entries.isEmpty {
                EmptyStateView(
                    daemonStatus: viewModel.daemonStatus,
                    searchText: viewModel.searchText,
                    pinnedOnly: viewModel.pinnedOnly,
                    entryCount: viewModel.totalCount
                )
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(viewModel.entries.enumerated()), id: \.element.id) { index, entry in
                                Button {
                                    viewModel.selectedIndex = index
                                    viewModel.copySelectedAndClose()
                                } label: {
                                    EntryRowView(
                                        entry: entry,
                                        isSelected: index == viewModel.selectedIndex
                                    )
                                }
                                .buttonStyle(.plain)
                                .help(entry.preview ?? "")
                                .onAppear { viewModel.loadMoreIfNeeded(at: index) }
                                .id(entry.id)
                            }
                        }
                    }
                    .onChange(of: viewModel.selectedIndex) {
                        if let entry = viewModel.selectedEntry {
                            proxy.scrollTo(entry.id, anchor: .center)
                        }
                    }
                }
            }

            Divider()

            StatusFooterView(
                totalCount: viewModel.totalCount,
                matchCount: viewModel.matchCount,
                daemonStatus: viewModel.daemonStatus,
                actionError: viewModel.actionError
            )
        }
        .frame(width: 380, height: 420)
    }
}
