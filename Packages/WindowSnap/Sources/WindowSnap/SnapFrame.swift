import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Where a snapped window goes. Rects are in the same top-left-origin
/// (y-down) space as the zones, which is what the Accessibility API uses.
public enum SnapFrame {
    /// Gap between a snapped window and its zone's edge: 4 pt, so two
    /// neighbouring windows are 8 pt apart.
    public static let inset: Double = 4

    /// The frame for a window dropped on `zone`: the zone inset by 4 pt on
    /// each side (less on a zone under 16 pt, so the frame stays inside it).
    ///
    /// `acceptedSize` is the size the app kept after being asked for that
    /// frame. An app that will not shrink that far ends up larger in that
    /// dimension; the window then keeps the accepted size and stays anchored
    /// at the inset zone's top-left corner. A missing or nonsensical size, or
    /// one that is not larger, changes nothing. Nil for an unusable zone.
    public static func frame(in zone: CGRect, acceptedSize: CGSize? = nil) -> CGRect? {
        guard let zone = Box(zone) else { return nil }
        let insetX = min(inset, zone.width / 4)
        let insetY = min(inset, zone.height / 4)
        var width = zone.width - 2 * insetX
        var height = zone.height - 2 * insetY
        if let accepted = acceptedSize {
            let acceptedWidth = Double(accepted.width), acceptedHeight = Double(accepted.height)
            if acceptedWidth.isFinite, acceptedHeight.isFinite, acceptedWidth > 0, acceptedHeight > 0 {
                width = max(width, acceptedWidth)
                height = max(height, acceptedHeight)
            }
        }
        return CGRect(x: zone.left + insetX, y: zone.top + insetY, width: width, height: height)
    }
}
