import SwiftUI
import MuninnCore

public struct PanelContentView: View {
    @ObservedObject var viewModel: PanelViewModel

    public init(viewModel: PanelViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            SearchField(text: $viewModel.searchText, keyDelegate: viewModel)
                .frame(height: 32)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)

            Divider()

            if viewModel.entries.isEmpty {
                EmptyStateView(
                    daemonStatus: viewModel.daemonStatus,
                    searchText: viewModel.searchText,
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
