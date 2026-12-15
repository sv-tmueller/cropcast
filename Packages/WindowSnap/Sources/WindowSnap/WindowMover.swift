import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// What the mover needs from a window of another app. The glue implements it
/// with the Accessibility API; tests implement it with a fake. Positions and
/// sizes are in AX space.
protocol SnapWindow {
    func setPosition(_ point: CGPoint)
    func setSize(_ size: CGSize)
    /// The size the app actually has now, nil when it cannot be read.
    func readSize() -> CGSize?
}

enum WindowMover {
    /// Snaps `window` into `zone` (AX space): position, size, position again
    /// (some apps clamp the size against the old position), then reads the
    /// size back. An app that would not shrink that far keeps the size it
    /// accepted and is re-anchored at the inset zone's top-left corner, since
    /// growing may have shifted it. Returns the frame the window now has
    /// (as far as known), or nil when the zone is unusable and nothing was touched.
    @discardableResult
    static func snap(_ window: some SnapWindow, to zone: CGRect) -> CGRect? {
        guard let target = SnapFrame.frame(in: zone) else { return nil }
        window.setPosition(target.origin)
        window.setSize(target.size)
        window.setPosition(target.origin)
        guard let accepted = window.readSize(),
              let final = SnapFrame.frame(in: zone, acceptedSize: accepted) else { return target }
        if final.size != target.size { window.setPosition(final.origin) }
        return final
    }
}
