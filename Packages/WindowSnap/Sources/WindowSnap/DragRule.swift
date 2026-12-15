import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The drag rule as a small state machine: when do the zones show, and does a
/// drop snap. It knows nothing about events or windows; the watcher feeds it
/// what it read.
///
/// A drag is: the left mouse went down on a window of another app, and that
/// window's position then differed from the one at mouse-down. A text
/// selection or a drag inside a window never moves the window, so it is never
/// a drag, whatever keys are held. Zones show only while a drag is on and the
/// snap key is held; a drop snaps only when the zones are shown at that moment.
struct SnapDragRule: Equatable, Sendable {
    private enum Phase: Equatable {
        case idle
        /// Mouse down on a snappable window at this position; it has not moved yet.
        case pressed(start: Point)
        /// The window moved while the mouse was down.
        case dragging
    }

    /// A position as plain doubles, so `Equatable` behaves the same on Linux and macOS.
    private struct Point: Equatable {
        var x: Double
        var y: Double
    }

    private var phase = Phase.idle
    private var keyHeld = false

    /// True once the window moved during this mouse-down.
    var isDragging: Bool { phase == .dragging }

    /// True while the zones should be on screen.
    var showsZones: Bool { isDragging && keyHeld }

    /// True while the watcher still has to read the window's position to find
    /// out whether this is a drag. Once the drag is on, reading stops.
    var needsWindowPosition: Bool {
        if case .pressed = phase { return true }
        return false
    }

    /// The snap key went down or up (also called with the current state on
    /// every mouse event, so a missed modifier event cannot stick).
    mutating func keyChanged(held: Bool) {
        keyHeld = held
    }

    /// The left mouse went down. `windowPosition` is the `AXPosition` of the
    /// snappable window of another app under the pointer, or nil when there is
    /// none (or it must never be snapped): then nothing is tracked. Starts a
    /// new gesture and drops any one in progress.
    mutating func mouseDown(windowPosition: CGPoint?) {
        guard let position = Self.point(windowPosition) else {
            phase = .idle
            return
        }
        phase = .pressed(start: position)
    }

    /// The mouse moved with the button down. `windowPosition` is the tracked
    /// window's current `AXPosition`, nil when it could not be read.
    mutating func mouseDragged(windowPosition: CGPoint?) {
        guard case .pressed(let start) = phase, let position = Self.point(windowPosition) else { return }
        if position != start { phase = .dragging }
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
}
