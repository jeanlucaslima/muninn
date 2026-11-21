import AppKit
import SwiftUI
import MuninnUI

enum Page: Hashable {
    case panel(PanelScenario)
    case setup(SetupScenario)
    case icons
}

struct GalleryRoot: View {
    @State private var page: Page? = .panel(PanelScenario.all[0])
    @StateObject private var registry = SnapshotRegistry()
    @StateObject private var live = LiveStatusItems()

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                Section("Panel") {
                    ForEach(PanelScenario.all) { s in
                        Label(s.title, systemImage: s.gap == nil ? "rectangle" : "exclamationmark.triangle")
                            .tag(Page.panel(s))
                    }
                }
                Section("First run") {
                    ForEach(SetupScenario.all) { s in
                        Label(s.title, systemImage: s.gap == nil ? "rectangle" : "exclamationmark.triangle")
                            .tag(Page.setup(s))
                    }
                }
                Section("Identity") {
                    Label("Scratched raven", systemImage: "bird").tag(Page.icons)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            switch page {
            case .panel(let s): PanelScenarioPage(scenario: s, registry: registry).id(s.id)
            case .setup(let s): SetupScenarioPage(scenario: s, registry: registry).id(s.id)
            case .icons: IconLabPage(live: live)
            case nil: Text("Pick a state")
            }
        }
        .frame(minWidth: 1080, minHeight: 760)
    }
}

/// Facts that hold for every page, in one line at the top.
struct SyntheticBanner: View {
    var body: some View {
        Label("Synthetic data. The helper isn't started; nothing reads or writes your clipboard or history.",
              systemImage: "flask")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

struct ScenarioHeader: View {
    let title: String
    let summary: String
    let gap: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SyntheticBanner()
            Text(title).font(.largeTitle.bold())
            Text(summary).foregroundStyle(.secondary).frame(maxWidth: 780, alignment: .leading)
            if let gap {
                Label {
                    Text(gap).frame(maxWidth: 740, alignment: .leading)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .padding(10)
                .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }
}

struct SaveBar: View {
    @ObservedObject var registry: SnapshotRegistry
    let keys: [String]
    let name: String
    let reset: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button("Reset", systemImage: "arrow.counterclockwise", action: reset)
            Button("Save PNGs", systemImage: "camera") { registry.save(keys: keys, name: name) }
                .keyboardShortcut("s")
            if let saved = registry.lastSaved {
                Text(saved).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
        }
    }
}

struct PanelScenarioPage: View {
    let scenario: PanelScenario
    @ObservedObject var registry: SnapshotRegistry
    @State private var generation = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScenarioHeader(title: scenario.title, summary: scenario.summary, gap: scenario.gap)
                PanelPair(scenario: scenario, registry: registry).id(generation)
                SaveBar(registry: registry, keys: Look.allCases.map { "\(scenario.id)-\($0.rawValue.lowercased())" },
                        name: "panel", reset: { generation += 1 })
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct PanelPair: View {
    let scenario: PanelScenario
    @ObservedObject var registry: SnapshotRegistry
    @StateObject private var light: PanelInstance
    @StateObject private var dark: PanelInstance

    init(scenario: PanelScenario, registry: SnapshotRegistry) {
        self.scenario = scenario
        self.registry = registry
        _light = StateObject(wrappedValue: PanelInstance(scenario))
        _dark = StateObject(wrappedValue: PanelInstance(scenario))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            column(.light, light)
            column(.dark, dark)
        }
    }

    private func column(_ look: Look, _ instance: PanelInstance) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(look.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
            AppearanceSurface(look: look, size: CGSize(width: 380, height: 420),
                              key: "\(scenario.id)-\(look.rawValue.lowercased())", registry: registry) {
                PanelContentView(viewModel: instance.model)
            }
            .frame(width: 380, height: 420)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            EventLine(instance: instance)
        }
    }
}

struct EventLine: View {
    @ObservedObject var instance: PanelInstance
    var body: some View {
        Text(instance.lastEvent ?? "Click a panel to type, use ↑↓, Return, Esc, ⌘P, ⌘⌫, ⇧⌘P.")
            .font(.caption).foregroundStyle(.secondary)
    }
}

struct SetupScenarioPage: View {
    let scenario: SetupScenario
    @ObservedObject var registry: SnapshotRegistry
    @State private var generation = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ScenarioHeader(title: scenario.title, summary: scenario.summary, gap: scenario.gap)
                SetupPair(scenario: scenario, registry: registry).id(generation)
                SaveBar(registry: registry, keys: Look.allCases.map { "\(scenario.id)-\($0.rawValue.lowercased())" },
                        name: "setup", reset: { generation += 1 })
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SetupPair: View {
    let scenario: SetupScenario
    @ObservedObject var registry: SnapshotRegistry
    @StateObject private var light: SetupInstance
    @StateObject private var dark: SetupInstance

    init(scenario: SetupScenario, registry: SnapshotRegistry) {
        self.scenario = scenario
        self.registry = registry
        _light = StateObject(wrappedValue: SetupInstance(scenario))
        _dark = StateObject(wrappedValue: SetupInstance(scenario))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            column(.light, light)
            column(.dark, dark)
        }
    }

    private func column(_ look: Look, _ instance: SetupInstance) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(look.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
            AppearanceSurface(look: look, size: CGSize(width: 380, height: 420),
                              key: "\(scenario.id)-\(look.rawValue.lowercased())", registry: registry) {
                SetupView(viewModel: instance.model)
            }
            .frame(width: 380, height: 420)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            SetupEventLine(instance: instance)
        }
    }
}

struct SetupEventLine: View {
    @ObservedObject var instance: SetupInstance
    var body: some View {
        Text(instance.lastEvent ?? "Nothing is installed or registered: the options call fakes.")
            .font(.caption).foregroundStyle(.secondary)
    }
}
