import Foundation

/// One zone of a layout on a particular screen.
public struct Zone: Equatable, Sendable {
    /// Where the zone sits in the tree.
    public let path: NodePath
    public let rect: CGRect

    public init(path: NodePath, rect: CGRect) {
        self.path = path
        self.rect = rect
    }

    /// The zone under `point`, or nil when the point is outside every zone.
    ///
    /// Zones are half-open: a point on a line belongs to the zone after it
    /// (right or below), and the right and bottom edges of the screen are
    /// outside. A point exactly on the shared edge therefore never hits two
    /// zones or none.
    public static func hit(at point: CGPoint, in zones: [Zone]) -> Zone? {
        let x = Double(point.x), y = Double(point.y)
        guard x.isFinite, y.isFinite else { return nil }
        return zones.first { zone in
            guard let box = Box(zone.rect) else { return false }
            return x >= box.left && x < box.right && y >= box.top && y < box.bottom
        }
    }
}

extension SplitTree {
    /// Every zone of the tree filling `frame` (the editor's view: nothing is
    /// cut off), first child before second, depth first. Empty when `frame`
    /// is unusable (not finite, or no area).
    public func zones(in frame: CGRect) -> [Zone] {
        guard let box = Box(frame) else { return [] }
        return boxes(at: .root, in: box).map { Zone(path: $0.path, rect: $0.box.rect) }
    }

    /// The zones to show and snap to: the zones of the tree filling `frame`,
    /// each cut to `visibleFrame` so none reaches under the menu bar or the
    /// Dock. A zone with no visible area is left out. Empty when either frame
    /// is unusable.
    public func zones(frame: CGRect, visibleFrame: CGRect) -> [Zone] {
        guard let box = Box(frame), let visible = Box(visibleFrame) else { return [] }
        return boxes(at: .root, in: box).compactMap { entry in
            entry.box.intersection(visible).map { Zone(path: entry.path, rect: $0.rect) }
        }
    }

    private func boxes(at path: NodePath, in box: Box) -> [(path: NodePath, box: Box)] {
        switch self {
        case .zone:
            return [(path, box)]
        case .split(let split):
            let children = box.children(of: split)
            return split.first.boxes(at: path.appending(.first), in: children.first)
                + split.second.boxes(at: path.appending(.second), in: children.second)
        }
    }
}
