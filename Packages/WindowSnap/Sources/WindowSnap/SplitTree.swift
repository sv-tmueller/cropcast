import Foundation

/// Which way a split cuts its rect.
public enum SplitAxis: String, Codable, Sendable {
    /// A horizontal line: the first child is on top, the second below.
    case across
    /// A vertical line: the first child is on the left, the second on the right.
    case down
}

/// A split of a zone into two children by one line.
public struct Split: Equatable, Sendable {
    public let axis: SplitAxis
    /// The first child's share of the split's extent, always within 0...1.
    public let fraction: Double
    public let first: SplitTree
    public let second: SplitTree

    /// Clamps `fraction` to 0...1; a non-finite fraction becomes 0.5.
    public init(axis: SplitAxis, fraction: Double, first: SplitTree, second: SplitTree) {
        self.axis = axis
        self.fraction = fraction.isFinite ? min(max(fraction, 0), 1) : 0.5
        self.first = first
        self.second = second
    }
}

/// A screen's layout: a zone, or a split whose children are layouts again.
/// Lines may stop at another line, which is what the nesting expresses.
public indirect enum SplitTree: Equatable, Sendable {
    case zone
    case split(Split)

    /// The tree to store for a screen: nil for a single zone, which means
    /// "no layout".
    public var layout: SplitTree? {
        if case .zone = self { return nil }
        return self
    }
}

extension SplitTree: Codable {
    private enum CodingKeys: String, CodingKey {
        case type, axis, fraction, first, second
    }

    private enum NodeType: String, Codable {
        case zone, split
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(NodeType.self, forKey: .type) {
        case .zone:
            self = .zone
        case .split:
            self = .split(Split(
                axis: try container.decode(SplitAxis.self, forKey: .axis),
                fraction: try container.decode(Double.self, forKey: .fraction),
                first: try container.decode(SplitTree.self, forKey: .first),
                second: try container.decode(SplitTree.self, forKey: .second)
            ))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .zone:
            try container.encode(NodeType.zone, forKey: .type)
        case .split(let split):
            try container.encode(NodeType.split, forKey: .type)
            try container.encode(split.axis, forKey: .axis)
            try container.encode(split.fraction, forKey: .fraction)
            try container.encode(split.first, forKey: .first)
            try container.encode(split.second, forKey: .second)
        }
    }
}
