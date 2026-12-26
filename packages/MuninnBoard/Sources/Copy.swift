import Foundation

/// What the page's copy buttons put on the clipboard for one step.
/// When a goal or prompt hasn't been written, the line asks for it instead.
public struct CopyLines: Sendable, Equatable {
    public let id: String
    /// The line that starts the step in a new session, or the request.
    public let start: String
    /// "/goal" and the goal's text, or the request.
    public let goal: String
    /// The prompt's text, or the request.
    public let prompt: String
    public let evidence: String?
    public let startIsRequest: Bool
    public let goalIsRequest: Bool
    public let promptIsRequest: Bool

    public init(_ view: StepView) {
        let step = view.step
        id = step.id
        evidence = step.evidence

        var goalPath: String?
        var goalText: String?
        if case .present(let path, let text) = view.goal {
            goalPath = path
            goalText = text
        }
        var promptPath: String?
        var promptText: String?
        if case .present(let path, let text) = view.prompt {
            promptPath = path
            promptText = text
        }

        goalIsRequest = goalText == nil
        promptIsRequest = promptText == nil
        startIsRequest = promptText == nil
        let request = CopyLines.request(view, goal: goalText == nil, prompt: promptText == nil)

        goal = goalText.map { "/goal " + $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? request
        prompt = promptText ?? request
        if let promptPath {
            start = goalPath.map { "Read \(promptPath) and do it; the goal is \($0)." } ?? "Read \(promptPath) and do it."
        } else {
            start = request
        }
    }

    /// A line for the coding agent, asking for the missing files to be written. Never starts the step.
    static func request(_ view: StepView, goal: Bool, prompt: Bool) -> String {
        func path(_ doc: Doc, _ suffix: String) -> String {
            if case .missing(let named) = doc { return named }
            return "docs/plan/steps/\(view.step.id)-\(suffix)"
        }
        let step = "\(view.step.id) (\(view.step.title))"
        let how = "the way docs/plan/README.md describes"
        let stop = "Don't start the step."
        switch (goal, prompt) {
        case (true, true):
            return "Write the goal and the prompt for \(step), as \(path(view.goal, "goal.txt")) and \(path(view.prompt, "prompt.md")), \(how), and add both paths to docs/plan/steps.json. \(stop)"
        case (true, false):
            return "Write the goal for \(step), as \(path(view.goal, "goal.txt")), \(how), and add its path to docs/plan/steps.json. \(stop)"
        default:
            return "Write the prompt for \(step), as \(path(view.prompt, "prompt.md")), \(how), and add its path to docs/plan/steps.json. \(stop)"
        }
    }
}
