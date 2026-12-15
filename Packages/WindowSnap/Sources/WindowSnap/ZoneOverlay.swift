#if canImport(AppKit)
import AppKit

/// One zone as drawn: a rect in the overlay view's own (top-left origin) space.
struct ZoneShape: Equatable {
    var rect: CGRect
    var isHovered: Bool
}

/// The zone overlay of one screen: a borderless, non-activating panel that
/// ignores the mouse, so the drag underneath is never disturbed.
final class ZonePanel: NSPanel {
    let zoneView = ZoneView()

    init() {
        // `defer: false` gives a valid windowNumber right away.
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        contentView = zoneView
        // Set before `level`: changing `isFloatingPanel` resets the level to .floating.
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        isMovable = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// The panel covers a whole screen including the menu bar; never let AppKit move it.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// Draws the zones as in the mockup: translucent white with a white border,
/// the one under the pointer in the system accent colour.
final class ZoneView: NSView {
    var shapes: [ZoneShape] = [] {
        didSet { if shapes != oldValue { needsDisplay = true } }
    }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        for shape in shapes {
            let path = NSBezierPath(roundedRect: shape.rect, xRadius: 8, yRadius: 8)
            let tint = shape.isHovered ? NSColor.controlAccentColor : NSColor.white
            tint.withAlphaComponent(shape.isHovered ? 0.45 : 0.22).setFill()
            path.fill()
            tint.withAlphaComponent(shape.isHovered ? 0.95 : 0.8).setStroke()
            path.lineWidth = 2
            path.stroke()
        }
    }
}

/// The overlay panels, one per screen, created ahead of time and only ever
/// hidden, never closed, for as long as this object lives. A capture filter
/// built from `windowNumbers` at share start therefore keeps covering them.
@MainActor
final class ZoneOverlays {
    private var panels: [UInt32: ZonePanel] = [:]
    /// Creation order, so `windowNumbers` is stable.
    private var order: [UInt32] = []

    var windowNumbers: [Int] { order.compactMap { panels[$0]?.windowNumber } }

    /// Creates the panel of every screen that has none yet. Panels of screens
    /// that went away stay, hidden.
    func prepare(displayIDs: [UInt32]) {
        for id in displayIDs where panels[id] == nil {
            panels[id] = ZonePanel()
            order.append(id)
        }
    }

    /// Shows the zones on the screen with `displayID` and hides every other
    /// overlay. `axFrame` is the screen in AX space (the space of the zones),
    /// `appKitFrame` the same screen in AppKit space (where the panel goes).
    func show(target: SnapTarget, displayID: UInt32, axFrame: CGRect, appKitFrame: CGRect) {
        // Normally a no-op (the panel exists since the screen connected); a
        // safety net for a screen whose notification was missed.
        prepare(displayIDs: [displayID])
        for (id, panel) in panels where id != displayID && panel.isVisible { panel.orderOut(nil) }
        guard let panel = panels[displayID] else { return }
        if panel.frame != appKitFrame { panel.setFrame(appKitFrame, display: false) }
        panel.zoneView.shapes = target.zones.map { zone in
            let drawn = SnapFrame.frame(in: zone.rect) ?? zone.rect
            return ZoneShape(
                rect: drawn.offsetBy(dx: -axFrame.origin.x, dy: -axFrame.origin.y),
                isHovered: zone.path == target.hovered?.path
            )
        }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hideAll() {
        for panel in panels.values where panel.isVisible { panel.orderOut(nil) }
    }
}
#endif
