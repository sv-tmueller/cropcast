import CoreGraphics

/// A full-height slot on a display. Named `RegionPreset` (not `FramePreset`)
/// so it never clashes with other modules' types.
public enum RegionPreset: CaseIterable, Sendable {
    case left, center, right
}

/// Pure frame geometry in AppKit global coordinates (bottom-left origin).
///
/// Every entry point takes a `shape`, default 16:9. For the fixed shapes
/// "exactly 16:9" means `width = 16k` and `height = 9k` with `k` a whole number
/// of points, so `width * 9 == height * 16` is an exact check (4:3 is `4k x 3k`).
/// `.free` has whole-point sides, each at least 360 pt. The frame never
/// leaves the display it is on (`NSScreen.frame`, not `visibleFrame`, so a
/// 2560x1440 slot fits on a 1440 pt tall display under the menu bar).
enum FrameGeometry {
    /// Smallest allowed `k` of the 16:9 shape: 640x360.
    static let minK = 40

    /// Smallest side of a free frame, in points.
    static let freeMinSide = 360

    /// Largest `k` for which a `ratio.w * k` by `ratio.h * k` frame fits on `display`.
    static func maxK(in display: CGRect, ratio: FrameRatio = .sixteenNine) -> Int {
        max(1, wholeCount(min(display.width / CGFloat(ratio.w), display.height / CGFloat(ratio.h)).rounded(.down)))
    }

    /// Clamps any rect: snaps its size to the shape's steps (keeping the origin;
    /// `.free` rounds each side to whole points and lifts it to the floor), then
    /// shifts it inside `display`.
    static func clamp(_ rect: CGRect, to display: CGRect, shape: RegionShape = .sixteenNine) -> CGRect {
        let bounds = wholeBounds(of: display)
        let rect = sanitized(rect, in: bounds)
        let origin = CGPoint(x: rect.minX.rounded(), y: rect.minY.rounded())
        guard let ratio = shape.ratio else {
            let size = CGSize(
                width: CGFloat(limitedSide(wholeCount(rect.width.rounded()), upTo: wholeCount(bounds.width))),
                height: CGFloat(limitedSide(wholeCount(rect.height.rounded()), upTo: wholeCount(bounds.height)))
            )
            return fitted(origin: origin, size: size, in: bounds)
        }
        let k = limitedK(wholeCount((rect.width / CGFloat(ratio.w)).rounded()), upTo: maxK(in: bounds, ratio: ratio), minK: ratio.minK)
        return fitted(origin: origin, size: frameSize(of: ratio, k: k), in: bounds)
    }

    /// Moves `rect` by the rounded `delta`, then pushes it back inside `display`.
    static func move(_ rect: CGRect, by delta: CGVector, in display: CGRect, shape: RegionShape = .sixteenNine) -> CGRect {
        let rect = sanitized(rect, in: wholeBounds(of: display))
        return clamp(rect.offsetBy(dx: bounded(delta.dx, fallback: 0).rounded(), dy: bounded(delta.dy, fallback: 0).rounded()), to: display, shape: shape)
    }

    /// Switches `rect` to `shape`: keeps its centre and height, recomputes the
    /// width on the shape's steps, limited to the shape's floor and the display,
    /// and only then shifts the result inside the display. `.free` keeps the
    /// rect's sides, limited the same way, on the old centre. A rect that already
    /// has the shape comes back unchanged.
    static func refit(_ rect: CGRect, to shape: RegionShape, in display: CGRect) -> CGRect {
        let bounds = wholeBounds(of: display)
        let rect = sanitized(rect, in: bounds)
        let size: CGSize
        if let ratio = shape.ratio {
            let k = limitedK(wholeCount((rect.height / CGFloat(ratio.h)).rounded()), upTo: maxK(in: bounds, ratio: ratio), minK: ratio.minK)
            size = frameSize(of: ratio, k: k)
        } else {
            size = CGSize(
                width: CGFloat(limitedSide(wholeCount(rect.width.rounded()), upTo: wholeCount(bounds.width))),
                height: CGFloat(limitedSide(wholeCount(rect.height.rounded()), upTo: wholeCount(bounds.height)))
            )
        }
        let origin = CGPoint(
            x: (rect.midX - size.width / 2).rounded(.down),
            y: (rect.midY - size.height / 2).rounded(.down)
        )
        return fitted(origin: origin, size: size, in: bounds)
    }

    /// Resizes `rect` by dragging `handle` by the *total* `delta` since the drag began.
    ///
    /// Fixed shapes: corner handles keep the opposite corner fixed and the
    /// dominant drag axis decides the size. Edge handles keep the opposite edge
    /// fixed, only the drag along that axis counts, and the other dimension stays
    /// centred on the old centre (shifted, not shrunk, to stay inside the display).
    ///
    /// `.free`: corner handles change width and height independently and keep the
    /// opposite corner fixed; edge handles change one dimension and keep the
    /// opposite edge fixed; the other dimension and its position stay as they were.
    static func resize(_ rect: CGRect, handle: FrameHandle, by delta: CGVector, in display: CGRect, shape: RegionShape = .sixteenNine) -> CGRect {
        let bounds = wholeBounds(of: display)
        // Start from a clamped rect so the floor and whole origins hold
        // whatever the caller passes.
        let rect = clamp(rect, to: display, shape: shape)
        let delta = CGVector(dx: bounded(delta.dx, fallback: 0), dy: bounded(delta.dy, fallback: 0))
        let dir = direction(of: handle)

        // Room between the fixed side and the display edge on each axis. The
        // `min(..., bounds.width/height)` cap is a defensive bound and does not
        // change the result: `rect` is clamped above, and `limitedK` floors k
        // at 1, so even below one step the outcome is the same.
        let roomW = min(dir.x > 0 ? bounds.maxX - rect.minX : rect.maxX - bounds.minX, bounds.width)
        let roomH = min(dir.y > 0 ? bounds.maxY - rect.minY : rect.maxY - bounds.minY, bounds.height)

        guard let ratio = shape.ratio else {
            return resizeFree(rect, dir: dir, delta: delta, roomW: roomW, roomH: roomH, in: bounds)
        }

        let rw = CGFloat(ratio.w), rh = CGFloat(ratio.h)
        let rawK: Int
        let kMax: Int
        if dir.x != 0 && dir.y != 0 {
            let widthWins = abs(delta.dx) * rh >= abs(delta.dy) * rw
            rawK = widthWins
                ? wholeCount(((rect.width + dir.x * delta.dx) / rw).rounded())
                : wholeCount(((rect.height + dir.y * delta.dy) / rh).rounded())
            kMax = wholeCount(min(roomW / rw, roomH / rh).rounded(.down))
        } else if dir.x != 0 {
            rawK = wholeCount(((rect.width + dir.x * delta.dx) / rw).rounded())
            kMax = wholeCount(min(roomW / rw, bounds.height / rh).rounded(.down))
        } else {
            rawK = wholeCount(((rect.height + dir.y * delta.dy) / rh).rounded())
            kMax = wholeCount(min(roomH / rh, bounds.width / rw).rounded(.down))
        }
        let k = limitedK(rawK, upTo: kMax, minK: ratio.minK)
        let size = frameSize(of: ratio, k: k)

        let x: CGFloat
        if dir.x > 0 { x = rect.minX }
        else if dir.x < 0 { x = rect.maxX - size.width }
        else { x = (rect.midX - size.width / 2).rounded(.down) }

        let y: CGFloat
        if dir.y > 0 { y = rect.minY }
        else if dir.y < 0 { y = rect.maxY - size.height }
        else { y = (rect.midY - size.height / 2).rounded(.down) }

        return fitted(origin: CGPoint(x: x, y: y), size: size, in: bounds)
    }

    /// The free-shape resize: each dragged axis changes on its own, limited to
    /// the floor and the room up to the display edge; an axis with no handle
    /// component keeps its size and position.
    private static func resizeFree(_ rect: CGRect, dir: (x: CGFloat, y: CGFloat), delta: CGVector, roomW: CGFloat, roomH: CGFloat, in bounds: CGRect) -> CGRect {
        let width = dir.x == 0
            ? wholeCount(rect.width)
            : limitedSide(wholeCount((rect.width + dir.x * delta.dx).rounded()), upTo: wholeCount(roomW))
        let height = dir.y == 0
            ? wholeCount(rect.height)
            : limitedSide(wholeCount((rect.height + dir.y * delta.dy).rounded()), upTo: wholeCount(roomH))
        let size = CGSize(width: CGFloat(width), height: CGFloat(height))
        let x = dir.x < 0 ? rect.maxX - size.width : rect.minX
        let y = dir.y < 0 ? rect.maxY - size.height : rect.minY
        return fitted(origin: CGPoint(x: x, y: y), size: size, in: bounds)
    }

    /// The largest frame of `shape` that fits `display`, centred vertically
    /// (rounded down) and placed at the left, centre or right. For the fixed
    /// shapes that is the largest `k`. `.free` takes the full display height in
    /// the ratio of `current` (16:9 without a usable `current`); if that is wider
    /// than the display, both sides are scaled down to the display width.
    static func preset(_ preset: RegionPreset, in display: CGRect, shape: RegionShape = .sixteenNine, current: CGRect? = nil) -> CGRect {
        let bounds = wholeBounds(of: display)
        let size: CGSize
        if let ratio = shape.ratio {
            size = frameSize(of: ratio, k: maxK(in: bounds, ratio: ratio))
        } else {
            size = freePresetSize(like: current, in: bounds)
        }
        let x: CGFloat
        switch preset {
        case .left: x = bounds.minX
        case .center: x = bounds.minX + ((bounds.width - size.width) / 2).rounded(.down)
        case .right: x = bounds.maxX - size.width
        }
        let y = bounds.minY + ((bounds.height - size.height) / 2).rounded(.down)
        return fitted(origin: CGPoint(x: x, y: y), size: size, in: bounds)
    }

    /// Restores a rect stored relative to the display origin. Nothing stored,
    /// or an implausible stored rect (non-finite, empty, or not overlapping the
    /// display at all), gives the centre preset. A stored rect that is an exact
    /// frame of a *different* fixed shape is re-fitted like a shape switch
    /// (`refit`); any other stored rect is re-anchored at the display's current
    /// origin and clamped.
    static func restore(local: CGRect?, in display: CGRect, shape: RegionShape = .sixteenNine) -> CGRect {
        guard let local, isPlausible(local, onDisplayOfSize: display.size) else {
            return preset(.center, in: display, shape: shape)
        }
        let global = local.offsetBy(dx: display.minX, dy: display.minY)
        let ratios = RegionShape.allCases.compactMap(\.ratio)
        if let target = shape.ratio, !isExact(global, target), ratios.contains(where: { isExact(global, $0) }) {
            return refit(global, to: shape, in: display)
        }
        return clamp(global, to: display, shape: shape)
    }

    // MARK: - Helpers

    /// Largest magnitude any input coordinate or delta may have. Far above any
    /// real display, far below where `Int` conversion or arithmetic misbehaves.
    private static let limit: CGFloat = 1e9

    /// `value` limited to `-limit...limit`; NaN becomes `fallback`.
    private static func bounded(_ value: CGFloat, fallback: CGFloat) -> CGFloat {
        value.isNaN ? fallback : min(max(value, -limit), limit)
    }

    /// A whole number from an already-rounded value; never traps (NaN is 0,
    /// huge values saturate at `limit`).
    private static func wholeCount(_ value: CGFloat) -> Int {
        Int(bounded(value, fallback: 0))
    }

    /// `rect` with finite, bounded numbers: a NaN origin becomes the display's
    /// origin and a NaN size becomes zero (which the floor then lifts).
    private static func sanitized(_ rect: CGRect, in bounds: CGRect) -> CGRect {
        CGRect(
            x: bounded(rect.minX, fallback: bounds.minX),
            y: bounded(rect.minY, fallback: bounds.minY),
            width: bounded(rect.width, fallback: 0),
            height: bounded(rect.height, fallback: 0)
        )
    }

    /// A stored display-local rect is plausible when it is finite, has a
    /// positive size and overlaps the display. Huge but finite sizes are fine;
    /// `clamp` limits them.
    private static func isPlausible(_ local: CGRect, onDisplayOfSize size: CGSize) -> Bool {
        let values = [local.origin.x, local.origin.y, local.size.width, local.size.height]
        guard values.allSatisfy({ $0.isFinite }), local.size.width > 0, local.size.height > 0 else { return false }
        let overlap = local.intersection(CGRect(origin: .zero, size: size))
        return !overlap.isNull && overlap.width > 0 && overlap.height > 0
    }

    private static func direction(of handle: FrameHandle) -> (x: CGFloat, y: CGFloat) {
        switch handle {
        case .topLeft: (-1, 1)
        case .top: (0, 1)
        case .topRight: (1, 1)
        case .right: (1, 0)
        case .bottomRight: (1, -1)
        case .bottom: (0, -1)
        case .bottomLeft: (-1, -1)
        case .left: (-1, 0)
        }
    }

    /// `k` limited to `minK...kMax`; a display too small for `minK` wins over the floor.
    private static func limitedK(_ k: Int, upTo kMax: Int, minK: Int) -> Int {
        let hi = max(kMax, 1)
        let lo = min(minK, hi)
        return min(max(k, lo), hi)
    }

    /// A free side limited to `freeMinSide...maxValue`; a display too small for
    /// the floor wins over it.
    private static func limitedSide(_ value: Int, upTo maxValue: Int) -> Int {
        let hi = max(maxValue, 1)
        let lo = min(freeMinSide, hi)
        return min(max(value, lo), hi)
    }

    private static func frameSize(of ratio: FrameRatio, k: Int) -> CGSize {
        CGSize(width: CGFloat(ratio.w * k), height: CGFloat(ratio.h * k))
    }

    /// True when `rect` has exactly the ratio `ratio.w : ratio.h`.
    private static func isExact(_ rect: CGRect, _ ratio: FrameRatio) -> Bool {
        rect.width * CGFloat(ratio.h) == rect.height * CGFloat(ratio.w)
    }

    /// The size of a free preset: full display height in the ratio of `current`
    /// (16:9 when `current` is nil, empty or not finite), scaled down to the
    /// display width if it is wider, then limited to the floor and the display.
    private static func freePresetSize(like current: CGRect?, in bounds: CGRect) -> CGSize {
        var ratio = CGFloat(16) / CGFloat(9)
        if let current, current.width.isFinite, current.height.isFinite, current.width > 0, current.height > 0 {
            ratio = current.width / current.height
        }
        let maxWidth = wholeCount(bounds.width)
        let maxHeight = wholeCount(bounds.height)
        var width = wholeCount((CGFloat(maxHeight) * ratio).rounded())
        var height = maxHeight
        if width > maxWidth {
            width = maxWidth
            height = wholeCount((CGFloat(width) / ratio).rounded())
        }
        return CGSize(
            width: CGFloat(limitedSide(width, upTo: maxWidth)),
            height: CGFloat(limitedSide(height, upTo: maxHeight))
        )
    }

    /// The largest whole-number rect inside `display`.
    private static func wholeBounds(of display: CGRect) -> CGRect {
        let minX = display.minX.rounded(.up), minY = display.minY.rounded(.up)
        return CGRect(x: minX, y: minY, width: display.maxX.rounded(.down) - minX, height: display.maxY.rounded(.down) - minY)
    }

    /// A rect of `size` at `origin`, shifted to lie inside `bounds`.
    private static func fitted(origin: CGPoint, size: CGSize, in bounds: CGRect) -> CGRect {
        let x = max(bounds.minX, min(origin.x, bounds.maxX - size.width))
        let y = max(bounds.minY, min(origin.y, bounds.maxY - size.height))
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }
}
