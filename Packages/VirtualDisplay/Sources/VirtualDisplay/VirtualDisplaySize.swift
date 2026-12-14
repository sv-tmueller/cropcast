/// Pure validation of a virtual display's pixel size, and the physical
/// (millimeter) size derived from it.
public enum VirtualDisplaySize {
    /// Today's size, used when `start()` is called without arguments.
    public static let defaultWidth = 2560
    public static let defaultHeight = 1440
    /// Smallest accepted side, in pixels.
    public static let minimumSide = 360
    /// Largest accepted side, in pixels. A sanity bound, well above any
    /// display macOS drives.
    public static let maximumSide = 16384

    /// Returns `nil` if `width` x `height` is acceptable: both sides even and
    /// between `minimumSide` and `maximumSide`. Otherwise returns
    /// `.invalidSize`, so callers can reject a size before creating anything.
    public static func validate(width: Int, height: Int) -> VirtualDisplayError? {
        func isValid(_ side: Int) -> Bool {
            side >= minimumSide && side <= maximumSide && side.isMultiple(of: 2)
        }
        return isValid(width) && isValid(height) ? nil : .invalidSize(width: width, height: height)
    }

    /// Physical size in whole millimeters for a pixel size, at the density of
    /// a 27 inch 16:9 panel (597 mm wide at 2560 px, about 109 ppi) on both
    /// axes, so macOS sees square pixels at any size. The default size gives
    /// exactly 597x336.
    static func millimeters(width: Int, height: Int) -> (width: Double, height: Double) {
        let mmPerPixel = 597.0 / Double(defaultWidth)
        return ((Double(width) * mmPerPixel).rounded(), (Double(height) * mmPerPixel).rounded())
    }
}
