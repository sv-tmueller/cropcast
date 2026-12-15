import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// One line of a layout as the editor draws it: the visible part of one
/// split's cut.
public struct SplitLine: Equatable, Sendable {
    /// The path of the split this line belongs to (what `movingLine` takes).
    public let path: NodePath
    public let axis: SplitAxis
    /// The top or left end of the segment.
    public let start: CGPoint
    /// The bottom or right end of the segment.
    public let end: CGPoint

    public init(path: NodePath, axis: SplitAxis, start: CGPoint, end: CGPoint) {
        self.path = path
        self.axis = axis
        self.start = start
        self.end = end
    }

    /// The middle of the segment, where the editor puts the handle.
    public var midpoint: CGPoint {
        CGPoint(x: (Double(start.x) + Double(end.x)) / 2, y: (Double(start.y) + Double(end.y)) / 2)
    }
}

extension SplitTree {
    /// The lines to draw, one per split, in pre-order, consistent with
    /// `zones(frame:visibleFrame:)`: the same frame and visible frame give
    /// the same cuts.
    ///
    /// A line only spans its own split (so it stops at the line it meets) and
    /// is cut to `visibleFrame`. A line with no visible length, or one that
    /// lies on or outside the edge of the visible frame (so no visible zone
    /// is on one of its sides), is left out. Empty when either frame is
    /// unusable.
    public func lines(frame: CGRect, visibleFrame: CGRect) -> [SplitLine] {
        guard let box = Box(frame), let visible = Box(visibleFrame) else { return [] }
        var result: [SplitLine] = []
        collectLines(at: .root, in: box, visible: visible, into: &result)
        return result
    }

    private func collectLines(at path: NodePath, in box: Box, visible: Box, into result: inout [SplitLine]) {
        guard case .split(let split) = self else { return }
        let children = box.children(of: split)
        switch split.axis {
        case .down:
            let x = children.first.right
            let top = max(box.top, visible.top), bottom = min(box.bottom, visible.bottom)
            if visible.left < x, x < visible.right, top < bottom {
                result.append(SplitLine(path: path, axis: .down, start: CGPoint(x: x, y: top), end: CGPoint(x: x, y: bottom)))
            }
        case .across:
            let y = children.first.bottom
            let left = max(box.left, visible.left), right = min(box.right, visible.right)
            if visible.top < y, y < visible.bottom, left < right {
                result.append(SplitLine(path: path, axis: .across, start: CGPoint(x: left, y: y), end: CGPoint(x: right, y: y)))
            }
        }
        split.first.collectLines(at: path.appending(.first), in: children.first, visible: visible, into: &result)
        split.second.collectLines(at: path.appending(.second), in: children.second, visible: visible, into: &result)
    }
}
