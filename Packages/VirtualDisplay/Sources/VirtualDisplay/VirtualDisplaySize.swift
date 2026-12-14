/// Pure validation of a virtual display's pixel size.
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
}
