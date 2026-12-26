import Foundation

/// Where each step sits on the map: one lane per track, in track order, and a column that
/// is always to the right of everything the step comes after. Lines run left to right.
public struct MapLayout: Sendable, Equatable {
    public struct Node: Sendable, Equatable {
        public let id: String
        public let lane: Int
        public let column: Int
    }

    public enum Route: String, Sendable {
        /// Same lane, next column: a straight line.
        case straight
        /// Same lane, further along: over the steps in between.
        case over
        /// From one lane to another.
        case across
    }

    public struct Line: Sendable, Equatable {
        public let from: String
        public let to: String
        public let route: Route
    }

    /// Track ids, top to bottom.
    public let lanes: [String]
    /// In file order.
    public let nodes: [Node]
    /// One per dependency, in file order of the step that has it.
    public let lines: [Line]
    public let columns: Int

    public func node(_ id: String) -> Node? { nodes.first { $0.id == id } }

    public init(plan: Plan) {
        let lanes = plan.tracks.map(\.id)
        let laneOf = Dictionary(uniqueKeysWithValues: lanes.enumerated().map { ($1, $0) })
        let steps = Dictionary(uniqueKeysWithValues: plan.steps.map { ($0.id, $0) })
        let fileOrder = Dictionary(uniqueKeysWithValues: plan.steps.enumerated().map { ($1.id, $0) })
        let hasDependents = Set(plan.steps.flatMap(\.deps))

        // Depth: the longest chain of dependencies behind a step. The plan has no cycle (Plan.parse).
        var depth: [String: Int] = [:]
        func depthOf(_ id: String) -> Int {
            if let known = depth[id] { return known }
            let value = (steps[id]?.deps.map { depthOf($0) + 1 }.max()) ?? 0
            depth[id] = value
            return value
        }
        // Shallow steps first; among equals, the ones nothing waits on, so a step sits near what follows it.
        let order = plan.steps.map(\.id).sorted { a, b in
            let ka = (depthOf(a), hasDependents.contains(a) ? 1 : 0, fileOrder[a] ?? 0)
            let kb = (depthOf(b), hasDependents.contains(b) ? 1 : 0, fileOrder[b] ?? 0)
            return ka < kb
        }

        var column: [String: Int] = [:]
        var nextFree = [Int](repeating: 0, count: lanes.count)
        for id in order {
            guard let step = steps[id], let lane = laneOf[step.track] else { continue }
            let afterDeps = (step.deps.compactMap { column[$0] }.max()).map { $0 + 1 } ?? 0
            let chosen = max(afterDeps, nextFree[lane])
            column[id] = chosen
            nextFree[lane] = chosen + 1
        }

        self.lanes = lanes
        self.nodes = plan.steps.compactMap { step in
            guard let lane = laneOf[step.track], let col = column[step.id] else { return nil }
            return Node(id: step.id, lane: lane, column: col)
        }
        self.columns = (column.values.max() ?? -1) + 1
        self.lines = plan.steps.flatMap { step in
            step.deps.map { dep -> Line in
                let route: Route
                if steps[dep]?.track != step.track {
                    route = .across
                } else if (column[step.id] ?? 0) - (column[dep] ?? 0) == 1 {
                    route = .straight
                } else {
                    route = .over
                }
                return Line(from: dep, to: step.id, route: route)
            }
        }
    }
}
