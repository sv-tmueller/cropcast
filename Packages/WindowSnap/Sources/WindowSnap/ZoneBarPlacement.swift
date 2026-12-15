import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Where the editor puts the zone bar of the selected zone. All rects share
/// one space with y growing downward (the editor canvas).
enum ZoneBarPlacement {
    /// How far in from the zone's left edge and down from its top edge the
    /// bar sits (the mockup).
    static let inset = CGPoint(x: 24, y: 38)

    /// Space between the toolbar's bottom edge and a bar moved under it.
    static let toolbarGap: CGFloat = 8

    /// The bar's top-left corner.
    ///
    /// By default the bar sits inside `zone` at its top-left (`inset`), kept
    /// inside a small zone. The toolbar is drawn over the bar, so when the bar
    /// would meet `toolbar` (a rect that only touches does not count) it goes
    /// just below the toolbar instead, with the same x. It then ends inside
    /// the zone when it fits; when the zone is too short for that, it still
    /// goes below the toolbar, because a bar under the toolbar cannot be used.
    static func origin(zone: CGRect, barSize: CGSize, toolbar: CGRect?) -> CGPoint {
        let zoneLeft = Double(zone.origin.x), zoneTop = Double(zone.origin.y)
        let zoneRight = zoneLeft + Double(zone.size.width), zoneBottom = zoneTop + Double(zone.size.height)
        let width = Double(barSize.width), height = Double(barSize.height)

        let x = max(zoneLeft, min(zoneLeft + Double(inset.x), zoneRight - width))
        let y = max(zoneTop, min(zoneTop + Double(inset.y), zoneBottom - height))

        if let toolbar {
            let toolbarLeft = Double(toolbar.origin.x), toolbarTop = Double(toolbar.origin.y)
            let toolbarRight = toolbarLeft + Double(toolbar.size.width)
            let toolbarBottom = toolbarTop + Double(toolbar.size.height)
            let meets = x < toolbarRight && x + width > toolbarLeft
                && y < toolbarBottom && y + height > toolbarTop
            if meets {
                return CGPoint(x: x, y: toolbarBottom + Double(toolbarGap))
            }
        }
        return CGPoint(x: x, y: y)
    }
}
