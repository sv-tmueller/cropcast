import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

extension SplitTree {
    /// Within this many points of ½, ⅓ or ⅔ of a split's extent a line
    /// clicks onto it.
    static let detentRange: Double = 8
    /// Slack for floating point, so a pointer exactly 8 pt away snaps however
    /// the fraction rounds.
    static let detentTolerance: Double = 1e-9
    static let detents: [Double] = [1.0 / 3.0, 1.0 / 2.0, 2.0 / 3.0]

    /// Moves the line of the split at `path` towards `fraction` (the first
    /// child's share of the split's extent).
    ///
    /// The line clicks onto ½, ⅓ or ⅔ within 8 pt, then stops where a zone
    /// below it would get smaller than 200 pt. `bounds` is the rect the whole
    /// tree fills. Returns nil when `path` is not a split, the inputs are
    /// unusable, or the split is too small to hold its zones at all.
    public func movingLine(at path: NodePath, to fraction: Double, in bounds: CGRect) -> SplitTree? {
        guard fraction.isFinite,
              let bounds = Box(bounds),
              case .split(let split)? = node(at: path),
              let box = self.box(at: path, in: bounds)
        else { return nil }

        let extent = box.extent(along: split.axis)
        let lowest = split.first.requiredExtent(along: split.axis) / extent
        let highest = 1 - split.second.requiredExtent(along: split.axis) / extent
        guard lowest <= highest else { return nil }

        var target = fraction
        let nearest = Self.detents.min { abs($0 - target) < abs($1 - target) }
        if let nearest, abs(nearest - target) * extent <= Self.detentRange + Self.detentTolerance {
            target = nearest
        }
        target = min(max(target, lowest), highest)

        return replacing(at: path, with: .split(Split(
            axis: split.axis, fraction: target, first: split.first, second: split.second
        )))
    }

    /// The smallest extent along `axis` in which every zone of this node is
    /// still at least 200 pt, given the fractions it has now. Infinite when a
    /// zero fraction makes that impossible.
    func requiredExtent(along axis: SplitAxis) -> Double {
        guard case .split(let split) = self else { return SnapLimits.minZoneSide }
        let first = split.first.requiredExtent(along: axis)
        let second = split.second.requiredExtent(along: axis)
        guard split.axis == axis else { return max(first, second) }
        return max(first / split.fraction, second / (1 - split.fraction))
    }
}
