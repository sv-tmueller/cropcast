import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The two lines of text the editor shows in the centre of a zone.
struct ZoneSizeText: Equatable {
    /// The zone's share of the visible frame, width × height: "33.3 % × 100 %".
    let share: String
    /// The size in points of a window snapped to the zone: "845 × 1407".
    let size: String

    /// The text for `zone`, a rect that `zones(frame:visibleFrame:)` gave for
    /// the same `visibleFrame`. Nil when either rect is unusable.
    static func lines(zone: CGRect, visibleFrame: CGRect) -> ZoneSizeText? {
        guard let box = Box(zone), let visible = Box(visibleFrame),
              let window = SnapFrame.frame(in: zone),
              let shareX = percent(box.width / visible.width),
              let shareY = percent(box.height / visible.height),
              let width = Int(exactly: Double(window.size.width).rounded()),
              let height = Int(exactly: Double(window.size.height).rounded())
        else { return nil }
        return ZoneSizeText(share: "\(shareX) × \(shareY)", size: "\(width) × \(height)")
    }

    /// `share` (0...1) in percent with one decimal place, or none when it
    /// rounds to a whole number. Built from whole tenths, not with a number
    /// formatter, so the decimal mark is a point on every system.
    private static func percent(_ share: Double) -> String? {
        guard let tenths = Int(exactly: (share * 1000).rounded()) else { return nil }
        let (whole, tenth) = tenths.quotientAndRemainder(dividingBy: 10)
        return tenth == 0 ? "\(whole) %" : "\(whole).\(tenth) %"
    }
}
