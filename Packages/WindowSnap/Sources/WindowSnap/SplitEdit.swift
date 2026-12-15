import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The size rules the editor enforces.
public enum SnapLimits {
    /// No zone gets smaller than this on either side, in points.
    public static let minZoneSide: Double = 200
}

extension SplitTree {
    /// Splits the zone at `path` in half along `axis`.
    ///
    /// `bounds` is the rect the whole tree fills (the screen's frame). Returns
    /// nil, leaving the choice of feedback to the caller, when `path` is not a
    /// zone, `bounds` is unusable, or a half would be below the 200 pt floor.
    public func splitting(at path: NodePath, axis: SplitAxis, in bounds: CGRect) -> SplitTree? {
        guard let bounds = Box(bounds),
              case .zone? = node(at: path),
              let zone = box(at: path, in: bounds),
              zone.extent(along: axis) >= 2 * SnapLimits.minZoneSide
        else { return nil }
        let halves = SplitTree.split(Split(axis: axis, fraction: 0.5, first: .zone, second: .zone))
        return replacing(at: path, with: halves)
    }

    /// Removes the parent split of the node at `path`, so the node and its
    /// sibling (whatever it contains) become one zone. Returns nil for the
    /// root, which has no parent, and for a path outside the tree.
    public func merging(at path: NodePath) -> SplitTree? {
        guard node(at: path) != nil, let parent = path.parent else { return nil }
        return replacing(at: parent, with: .zone)
    }
}
