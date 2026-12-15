import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// A rect as four plain edges. Used instead of `CGRect.minX` and friends so
/// NaN, infinity and negative sizes behave the same on Linux and macOS: a
/// `Box` only exists for a finite rect with a positive width and height.
struct Box: Equatable {
    var left: Double
    var top: Double
    var right: Double
    var bottom: Double

    var width: Double { right - left }
    var height: Double { bottom - top }

    init?(_ rect: CGRect) {
        let x = Double(rect.origin.x), y = Double(rect.origin.y)
        let w = Double(rect.size.width), h = Double(rect.size.height)
        guard x.isFinite, y.isFinite, w.isFinite, h.isFinite, w > 0, h > 0 else { return nil }
        left = x
        top = y
        right = x + w
        bottom = y + h
    }

    fileprivate init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }

    var rect: CGRect {
        CGRect(x: left, y: top, width: width, height: height)
    }

    /// The extent along `axis`: the height for a horizontal line, the width
    /// for a vertical one.
    func extent(along axis: SplitAxis) -> Double {
        axis == .across ? height : width
    }

    /// The two children of a split of this box. The edge they share is
    /// computed once, so there is never a gap or an overlap between them.
    func children(of split: Split) -> (first: Box, second: Box) {
        switch split.axis {
        case .down:
            let edge = left + width * split.fraction
            return (Box(left: left, top: top, right: edge, bottom: bottom),
                    Box(left: edge, top: top, right: right, bottom: bottom))
        case .across:
            let edge = top + height * split.fraction
            return (Box(left: left, top: top, right: right, bottom: edge),
                    Box(left: left, top: edge, right: right, bottom: bottom))
        }
    }
}

extension Box {
    /// The overlap of two boxes; nil when it has no area (boxes that only
    /// touch do not overlap).
    func intersection(_ other: Box) -> Box? {
        let left = max(self.left, other.left)
        let top = max(self.top, other.top)
        let right = min(self.right, other.right)
        let bottom = min(self.bottom, other.bottom)
        guard left < right, top < bottom else { return nil }
        return Box(left: left, top: top, right: right, bottom: bottom)
    }
}
