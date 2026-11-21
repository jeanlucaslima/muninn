import Foundation
import MuninnCore
import MuninnUI

struct PanelScenario: Identifiable, Hashable {
    let id: String
    let title: String
    /// What the scenario shows.
    let summary: String
    /// What's missing or inconsistent in this state today; nil when it looks right.
    let gap: String?
    let config: SyntheticConfig
    var query: String? = nil

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    static let all: [PanelScenario] = [
        PanelScenario(
            id: "history", title: "History",
            summary: "A normal day: text, code, a screenshot, rich text, web content, files, pinned items, a long note, non-Latin text and a whitespace-only copy.",
            gap: "Images and PDFs show only their kind, not a thumbnail. A whitespace-only copy reads \"(empty)\". Pinned items aren't grouped or sorted first.",
            config: SyntheticConfig(items: SyntheticData.history)),
        PanelScenario(
            id: "search", title: "Search",
            summary: "Type-ahead search narrowed to \"example\". Try typing in either panel.",
            gap: "Matches aren't highlighted.",
            config: SyntheticConfig(items: SyntheticData.history), query: "example"),
        PanelScenario(
            id: "kinds", title: "Content types",
            summary: "One item of every kind, with and without a text preview.",
            gap: "Items with no preview fall back to a word (\"Image\", \"PDF\", \"File\") next to their icon; no thumbnail or file name.",
            config: SyntheticConfig(items: SyntheticData.everyKind)),
        PanelScenario(
            id: "no-results", title: "No results",
            summary: "A search with no matches.",
            gap: nil,
            config: SyntheticConfig(items: SyntheticData.history), query: "kubernetes"),
        PanelScenario(
            id: "empty", title: "Empty history",
            summary: "The first time the panel opens, before anything is copied.",
            gap: nil,
            config: SyntheticConfig(items: [])),
        PanelScenario(
            id: "paused", title: "Paused",
            summary: "Recording is paused (⇧⌘P).",
            gap: "The menu bar icon doesn't change yet, so pausing is invisible while the panel is closed (needs the raven state icons).",
            config: SyntheticConfig(items: SyntheticData.history, paused: true)),
        PanelScenario(
            id: "starting", title: "Helper starting",
            summary: "The helper hasn't answered yet (just after launch or a restart).",
            gap: nil,
            config: SyntheticConfig(items: SyntheticData.history, helper: .starting)),
        PanelScenario(
            id: "offline", title: "Helper disconnected",
            summary: "The helper isn't running or doesn't answer.",
            gap: nil,
            config: SyntheticConfig(items: SyntheticData.history, helper: .down)),
        PanelScenario(
            id: "permission", title: "Clipboard access denied",
            summary: "macOS clipboard access was denied (§4.16). Simulated as a running helper that captures nothing.",
            gap: "Not representable today: the helper doesn't check accessBehavior, so the panel says \"No clipboard history yet\" forever. This needs a real state from the helper before the UI can show it.",
            config: SyntheticConfig(items: [])),
        PanelScenario(
            id: "action-error", title: "Action fails",
            summary: "The helper rejects copy, pin, delete and pause. Try Return, ⌘P or ⇧⌘P.",
            gap: nil,
            config: SyntheticConfig(items: SyntheticData.history, actionsFail: true)),
    ]
}

struct SetupScenario: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let gap: String?
    let status: HelperStatus
    var preticked = false
    var cliFails = false
    var loginFails = false

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    static let all: [SetupScenario] = [
        SetupScenario(
            id: "setup-starting", title: "Starting up",
            summary: "The first-run panel while the helper starts. Done is disabled.",
            gap: "Plain text on an empty panel: no icon, app name or raven, and no progress indicator.",
            status: .starting),
        SetupScenario(
            id: "setup-ready", title: "Ready",
            summary: "The helper is running; both options unticked. Tick them and press Done.",
            gap: "Doesn't mention macOS's clipboard-access prompt yet: what it says, and under which name, is unknown until PROOF-001 runs.",
            status: .running),
        SetupScenario(
            id: "setup-ticked", title: "Options ticked",
            summary: "Both options ticked, about to press Done.",
            gap: nil,
            status: .running, preticked: true),
        SetupScenario(
            id: "setup-error", title: "An option failed",
            summary: "Done was pressed; installing the CLI and launch at login both failed. Press Done again to finish.",
            gap: "Errors are red captions under the options, far from the checkboxes they belong to; the CLI error doesn't say where it tried.",
            status: .running, preticked: true, cliFails: true, loginFails: true),
        SetupScenario(
            id: "setup-failed", title: "Helper failed",
            summary: "The helper couldn't start.",
            gap: "Doesn't say what went wrong; the app only logs it.",
            status: .failed),
    ]
}
