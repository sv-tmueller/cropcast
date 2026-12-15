import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Conversion between the two global coordinate spaces the watcher meets, and
/// picking a screen in them.
///
/// - AppKit (`NSScreen.frame`, `NSEvent.mouseLocation`): origin at the
///   bottom-left of the primary screen, y up.
/// - AX / CoreGraphics (`AXPosition`, `CGDisplayBounds`): origin at the
///   top-left of the primary screen, y down.
///
/// A screen left of the primary has negative x in both; a screen above it has
/// y above `primaryHeight` in AppKit and negative y in AX. The zones, the hit
/// tests and `SnapFrame` all work in the AX space.
enum GlobalSpace {
    /// The same point in the other space (the conversion is its own inverse).
    /// `primaryHeight` is the height of the primary screen, the one whose
    /// frame has origin (0, 0).
    static func flip(_ point: CGPoint, primaryHeight: Double) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - Double(point.y))
    }

    /// The same rect in the other space (its own inverse as well).
    static func flip(_ rect: CGRect, primaryHeight: Double) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryHeight - (Double(rect.origin.y) + Double(rect.size.height)),
            width: rect.size.width,
            height: rect.size.height
        )
    }

    /// The index of the screen under `point`. Half-open like `Zone.hit`, so a
    /// point on an edge shared by two screens belongs to one. All in one space.
    static func screenIndex(containing point: CGPoint, in frames: [CGRect]) -> Int? {
        let x = Double(point.x), y = Double(point.y)
        guard x.isFinite, y.isFinite else { return nil }
        return frames.firstIndex { frame in
            guard let box = Box(frame) else { return false }
            return x >= box.left && x < box.right && y >= box.top && y < box.bottom
        }
    }

    /// The index of the screen the window overlaps most; nil when it overlaps none.
    static func screenIndex(forWindow window: CGRect, in frames: [CGRect]) -> Int? {
        guard let windowBox = Box(window) else { return nil }
        var best: (index: Int, area: Double)?
        for (index, frame) in frames.enumerated() {
            guard let overlap = Box(frame)?.intersection(windowBox) else { continue }
            let area = overlap.width * overlap.height
            if area > (best?.area ?? 0) { best = (index, area) }
        }
        return best?.index
    }
}
