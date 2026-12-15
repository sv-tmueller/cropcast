import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The drag rule as a small state machine: when do the zones show, and does a
/// drop snap. It knows nothing about events or windows; the watcher feeds it
/// what it read.
///
/// A drag is: the left mouse went down on a window of another app, and that
/// window's position then differed from the one at mouse-down while its size
/// stayed the same. A text selection or a drag inside a window never moves the
/// window, so it is never a drag, whatever keys are held. A resize from the
/// left or top edge moves the position too, but changes the size, so it is
/// not a drag either; a size change after a drag began ends it as a non-drag
/// (no zones, no snap). Zones show only while a drag is on and the snap key is
/// held; a drop snaps only when the zones are shown at that moment.
struct SnapDragRule: Equatable, Sendable {
    private enum Phase: Equatable {
        case idle
        /// Mouse down on a snappable window at this position and size; it has not moved yet.
        case pressed(start: Point, size: Point)
        /// The window moved, at its original size, while the mouse was down.
        case dragging(size: Point)
        /// The window was resized (or resized during a drag): never a drag until the mouse goes up.
        case resizing
    }

    /// A position or size as plain doubles, so `Equatable` behaves the same on Linux and macOS.
    private struct Point: Equatable {
        var x: Double
        var y: Double
    }

    private var phase = Phase.idle
    private var keyHeld = false

    /// True once the window moved during this mouse-down.
    var isDragging: Bool {
        if case .dragging = phase { return true }
        return false
    }

    /// True while the zones should be on screen.
    var showsZones: Bool { isDragging && keyHeld }

    /// True while the watcher still has to read the window's position to find
    /// out whether this is a drag. Once the drag is on, reading stops.
    var needsWindowPosition: Bool {
        if case .pressed = phase { return true }
        return false
    }

    /// True while the watcher has to read the window's size: until the drag
    /// is decided and during it, so a resize can end it.
    var needsWindowSize: Bool {
        switch phase {
        case .pressed, .dragging: return true
        case .idle, .resizing: return false
        }
    }

    /// The snap key went down or up (also called with the current state on
    /// every mouse event, so a missed modifier event cannot stick).
    mutating func keyChanged(held: Bool) {
        keyHeld = held
    }

    /// The left mouse went down. `windowPosition` and `windowSize` are the
    /// `AXPosition` and `AXSize` of the snappable window of another app under
    /// the pointer; nil for either (or no such window, or one that must never
    /// be snapped) means nothing is tracked. Starts a new gesture and drops
    /// any one in progress.
    mutating func mouseDown(windowPosition: CGPoint?, windowSize: CGSize?) {
        guard let position = Self.point(windowPosition), let size = Self.size(windowSize) else {
            phase = .idle
            return
        }
        phase = .pressed(start: position, size: size)
    }

    /// The mouse moved with the button down. The arguments are the tracked
    /// window's current `AXPosition` and `AXSize`, nil when one could not be
    /// read (the rule then waits for a reading).
    mutating func mouseDragged(windowPosition: CGPoint?, windowSize: CGSize?) {
        let current = Self.size(windowSize)
        switch phase {
        case .idle, .resizing:
            return
        case .pressed(let start, let startSize):
            guard let current else { return }
            if current != startSize {
                phase = .resizing
            } else if let position = Self.point(windowPosition), position != start {
                phase = .dragging(size: startSize)
            }
        case .dragging(let startSize):
            if let current, current != startSize { phase = .resizing }
        }
    }

    /// The left mouse went up. Returns true when the window is to be snapped:
    /// the zones were shown at this moment. Ends the gesture either way.
    mutating func mouseUp() -> Bool {
        let snap = showsZones
        phase = .idle
        return snap
    }

    private static func point(_ point: CGPoint?) -> Point? {
        guard let point else { return nil }
        let x = Double(point.x), y = Double(point.y)
        guard x.isFinite, y.isFinite else { return nil }
        return Point(x: x, y: y)
    }

    private static func size(_ size: CGSize?) -> Point? {
        guard let size else { return nil }
        let width = Double(size.width), height = Double(size.height)
        guard width.isFinite, height.isFinite else { return nil }
        return Point(x: width, y: height)
    }
}
