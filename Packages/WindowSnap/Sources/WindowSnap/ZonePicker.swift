import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// One screen as the picker sees it, in AX space (see `GlobalSpace`).
struct SnapScreen: Equatable, Sendable {
    /// The `CGDirectDisplayID`.
    var id: UInt32
    var frame: CGRect
    var visibleFrame: CGRect
    /// The screen's layout; nil means no layout and so no zones.
    var layout: SplitTree?
    /// The display CropCast created for sharing: never snapped to.
    var isVirtual: Bool
}

/// What to show and snap to for one pointer position.
struct SnapTarget: Equatable {
    /// Index into the `screens` that were passed in.
    var screenIndex: Int
    /// The zones of that screen, in AX space.
    var zones: [Zone]
    /// The zone under the pointer; nil over the menu bar or the Dock.
    var hovered: Zone?
}

enum ZonePicker {
    /// The zones appear on the screen under the pointer only, and the drop
    /// snaps to the zone under it. Nil (nothing to show, nothing to snap to)
    /// when the pointer is on no screen, on the virtual display, or on a
    /// screen without a layout.
    static func target(at pointer: CGPoint, screens: [SnapScreen]) -> SnapTarget? {
        guard let index = GlobalSpace.screenIndex(containing: pointer, in: screens.map(\.frame)) else { return nil }
        let screen = screens[index]
        guard !screen.isVirtual, let layout = screen.layout?.layout else { return nil }
        let zones = layout.zones(frame: screen.frame, visibleFrame: screen.visibleFrame)
        guard !zones.isEmpty else { return nil }
        return SnapTarget(screenIndex: index, zones: zones, hovered: Zone.hit(at: pointer, in: zones))
    }
}
