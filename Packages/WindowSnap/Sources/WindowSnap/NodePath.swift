import Foundation

/// Which child to step into.
public enum Branch: Sendable {
    case first
    case second
}

/// The address of a node in a `SplitTree`: the steps from the root. The
/// editor holds one as the selected zone.
public struct NodePath: Hashable, Sendable {
    public static let root = NodePath([])

    public let steps: [Branch]

    public init(_ steps: [Branch]) {
        self.steps = steps
    }

    public var isRoot: Bool { steps.isEmpty }

    /// The path of the parent split; nil for the root.
    public var parent: NodePath? {
        isRoot ? nil : NodePath(Array(steps.dropLast()))
    }

    public func appending(_ branch: Branch) -> NodePath {
        NodePath(steps + [branch])
    }
}

extension SplitTree {
    /// The node at `path`, or nil when the path leaves the tree.
    public func node(at path: NodePath) -> SplitTree? {
        var current = self
        for step in path.steps {
            guard case .split(let split) = current else { return nil }
            current = step == .first ? split.first : split.second
        }
        return current
    }

    /// The tree with the node at `path` replaced; nil when the path leaves
    /// the tree.
    func replacing(at path: NodePath, with replacement: SplitTree) -> SplitTree? {
        replacing(steps: path.steps[...], with: replacement)
    }

    private func replacing(steps: ArraySlice<Branch>, with replacement: SplitTree) -> SplitTree? {
        guard let step = steps.first else { return replacement }
        guard case .split(let split) = self else { return nil }
        let rest = steps.dropFirst()
        switch step {
        case .first:
            guard let first = split.first.replacing(steps: rest, with: replacement) else { return nil }
            return .split(Split(axis: split.axis, fraction: split.fraction, first: first, second: split.second))
        case .second:
            guard let second = split.second.replacing(steps: rest, with: replacement) else { return nil }
            return .split(Split(axis: split.axis, fraction: split.fraction, first: split.first, second: second))
        }
    }

    /// The box of the node at `path` when the root fills `bounds`.
    func box(at path: NodePath, in bounds: Box) -> Box? {
        var current = self
        var box = bounds
        for step in path.steps {
            guard case .split(let split) = current else { return nil }
            let children = box.children(of: split)
            switch step {
            case .first:
                current = split.first
                box = children.first
            case .second:
                current = split.second
                box = children.second
            }
        }
        return box
    }
}
